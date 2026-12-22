"""SQLite store behind the tasks plugin adapter.

The QML and the JSON adapter only call the plain methods of ``Store``;
a fork that points tasks at another backend replaces this module and
keeps ``tasks.py``, ``run`` and the QML unchanged.
"""

import os
import sqlite3
import time
from contextlib import closing
from pathlib import Path

SCHEMA_VERSION = 1
DEFAULT_LIST_NAME = "Inbox"
DEFAULT_LIST_ID = 1
MAX_LISTS = 20
MAX_TASKS_STORED = 1000
MAX_TASKS_RESPONSE = 500


def data_dir():
    """User data dir (content, not disposable runtime state)."""
    base = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local" / "share")
    return os.path.join(base, "noir-shell", "tasks")


def default_path():
    return os.path.join(data_dir(), "tasks.sqlite3")


class Store:
    """All SQL for tasks. Every method returns the full snapshot."""

    def __init__(self, path=None, response_limit=MAX_TASKS_RESPONSE,
                 storage_limit=MAX_TASKS_STORED):
        self.path = path or default_path()
        self.dir = os.path.dirname(self.path)
        self.response_limit = response_limit
        self.storage_limit = storage_limit
        if self.dir:
            os.makedirs(self.dir, mode=0o700, exist_ok=True)

    def _connect(self):
        connection = sqlite3.connect(self.path, timeout=2)
        with closing(connection.cursor()) as cursor:
            cursor.execute("PRAGMA journal_mode=WAL")
            cursor.execute("PRAGMA busy_timeout=2000")
            row = cursor.execute("PRAGMA user_version").fetchone()
            version = row[0] if row else 0
            if version > SCHEMA_VERSION:
                raise ValueError("Unsupported tasks database")
            if version < SCHEMA_VERSION:
                cursor.execute(
                    "CREATE TABLE IF NOT EXISTS lists"
                    " (id INTEGER PRIMARY KEY, name TEXT NOT NULL)"
                )
                cursor.execute(
                    "CREATE TABLE IF NOT EXISTS tasks"
                    " (id INTEGER PRIMARY KEY, title TEXT NOT NULL,"
                    " list_id INTEGER NOT NULL DEFAULT 1,"
                    " done INTEGER NOT NULL DEFAULT 0,"
                    " created_ms INTEGER NOT NULL,"
                    " done_ms INTEGER NOT NULL DEFAULT 0)"
                )
                cursor.execute(
                    "INSERT OR IGNORE INTO lists (id, name) VALUES (?, ?)",
                    (DEFAULT_LIST_ID, DEFAULT_LIST_NAME),
                )
                cursor.execute(f"PRAGMA user_version={SCHEMA_VERSION}")
        connection.commit()
        return connection

    def _snapshot(self, db):
        lists = [
            {"id": row[0], "name": row[1], "open": row[2], "done": row[3]}
            for row in db.execute(
                "SELECT l.id, l.name,"
                " COALESCE(SUM(CASE WHEN t.done = 0 THEN 1 ELSE 0 END), 0),"
                " COALESCE(SUM(CASE WHEN t.done != 0 THEN 1 ELSE 0 END), 0)"
                " FROM lists l LEFT JOIN tasks t ON t.list_id = l.id"
                " GROUP BY l.id ORDER BY l.id"
            ).fetchall()
        ]
        rows = db.execute(
            "SELECT id, title, list_id, done, created_ms FROM tasks"
            " WHERE done = 0 ORDER BY created_ms ASC, id ASC"
        ).fetchall()
        rows += db.execute(
            "SELECT id, title, list_id, done, created_ms FROM tasks"
            " WHERE done != 0 ORDER BY done_ms DESC, id DESC"
        ).fetchall()
        capped = rows[: self.response_limit]
        open_count = sum(1 for row in rows if not row[3])
        return {
            "lists": lists,
            "tasks": [
                {"id": row[0], "title": row[1], "listId": row[2],
                 "done": bool(row[3]), "createdMs": row[4]}
                for row in capped
            ],
            "open": open_count,
            "done": len(rows) - open_count,
        }

    def refresh(self):
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            return self._snapshot(db)

    def _find_list(self, db, name):
        row = db.execute(
            "SELECT id, name FROM lists WHERE name = ? COLLATE NOCASE",
            (name,),
        ).fetchone()
        return row

    def add(self, title, list_name):
        if not isinstance(title, str) or not title.strip():
            raise ValueError("Invalid title")
        if len(title) > 200:
            raise ValueError("Invalid title")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            count = db.execute("SELECT COUNT(*) FROM tasks").fetchone()[0]
            if count >= self.storage_limit:
                raise ValueError("Too many tasks")
            if list_name is None:
                list_id = DEFAULT_LIST_ID
            else:
                found = self._find_list(db, list_name)
                if found is None:
                    total = db.execute("SELECT COUNT(*) FROM lists").fetchone()[0]
                    if total >= MAX_LISTS:
                        raise ValueError("Too many lists")
                    cursor = db.execute(
                        "INSERT INTO lists (name) VALUES (?)", (list_name,))
                    list_id = cursor.lastrowid
                else:
                    list_id = found[0]
            now_ms = time.time_ns() // 1_000_000
            db.execute(
                "INSERT INTO tasks (title, list_id, done, created_ms, done_ms)"
                " VALUES (?, ?, 0, ?, 0)",
                (title, list_id, now_ms),
            )
            return self._snapshot(db)

    def toggle(self, task_id):
        self._require_int(task_id)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT done FROM tasks WHERE id = ?", (task_id,)).fetchone()
            if row is None:
                raise ValueError("Unknown task")
            now_ms = time.time_ns() // 1_000_000
            if row[0]:
                db.execute(
                    "UPDATE tasks SET done = 0, done_ms = 0 WHERE id = ?",
                    (task_id,),
                )
            else:
                db.execute(
                    "UPDATE tasks SET done = 1, done_ms = ? WHERE id = ?",
                    (now_ms, task_id),
                )
            return self._snapshot(db)

    def update(self, task_id, title):
        self._require_int(task_id)
        if not isinstance(title, str) or not title.strip() or len(title) > 200:
            raise ValueError("Invalid title")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            cursor = db.execute(
                "UPDATE tasks SET title = ? WHERE id = ?",
                (title.strip(), task_id),
            )
            if cursor.rowcount == 0:
                raise ValueError("Unknown task")
            return self._snapshot(db)

    def delete(self, task_id):
        self._require_int(task_id)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            cursor = db.execute("DELETE FROM tasks WHERE id = ?", (task_id,))
            if cursor.rowcount == 0:
                raise ValueError("Unknown task")
            return self._snapshot(db)

    def clear_done(self):
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            db.execute("DELETE FROM tasks WHERE done != 0")
            return self._snapshot(db)

    def add_list(self, name):
        self._require_name(name)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if self._find_list(db, name) is None:
                total = db.execute("SELECT COUNT(*) FROM lists").fetchone()[0]
                if total >= MAX_LISTS:
                    raise ValueError("Too many lists")
                db.execute("INSERT INTO lists (name) VALUES (?)", (name,))
            return self._snapshot(db)

    def delete_list(self, list_id):
        self._require_int(list_id)
        if list_id == DEFAULT_LIST_ID:
            raise ValueError("Cannot delete the default list")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT id FROM lists WHERE id = ?", (list_id,)).fetchone()
            if row is None:
                raise ValueError("Unknown list")
            db.execute(
                "UPDATE tasks SET list_id = ? WHERE list_id = ?",
                (DEFAULT_LIST_ID, list_id),
            )
            db.execute("DELETE FROM lists WHERE id = ?", (list_id,))
            return self._snapshot(db)

    @staticmethod
    def _require_int(value):
        if type(value) is not int:
            raise ValueError("Invalid id")

    @staticmethod
    def _require_name(name):
        import re

        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,32}", name):
            raise ValueError("Invalid name")
