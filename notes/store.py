"""SQLite store behind the notes plugin adapter.

The QML and the JSON adapter only call the plain methods of ``Store``;
a fork that points notes at another backend replaces this module and
keeps ``notes.py``, ``run`` and the QML unchanged.
"""

import os
import sqlite3
import time
from contextlib import closing
from pathlib import Path

SCHEMA_VERSION = 1
DEFAULT_NOTEBOOK_NAME = "Notes"
DEFAULT_NOTEBOOK_ID = 1
MAX_NOTEBOOKS = 20
MAX_NOTES_STORED = 1000
MAX_NOTES_RESPONSE = 200
PREVIEW_LENGTH = 120


def data_dir():
    """User data dir (content, not disposable runtime state)."""
    base = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local" / "share")
    return os.path.join(base, "noir-shell", "notes")


def default_path():
    return os.path.join(data_dir(), "notes.sqlite3")


def preview_of(body):
    return body.replace("\r", " ").replace("\n", " ")[:PREVIEW_LENGTH]


def _escape_like(text):
    return text.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")


class Store:
    """All SQL for notes. Data readers return the list snapshot."""

    def __init__(self, path=None, response_limit=MAX_NOTES_RESPONSE,
                 storage_limit=MAX_NOTES_STORED):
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
                raise ValueError("Unsupported notes database")
            if version < SCHEMA_VERSION:
                cursor.execute(
                    "CREATE TABLE IF NOT EXISTS notebooks"
                    " (id INTEGER PRIMARY KEY, name TEXT NOT NULL)"
                )
                cursor.execute(
                    "CREATE TABLE IF NOT EXISTS notes"
                    " (id INTEGER PRIMARY KEY, title TEXT NOT NULL,"
                    " body TEXT NOT NULL DEFAULT '',"
                    " notebook_id INTEGER NOT NULL DEFAULT 1,"
                    " created_ms INTEGER NOT NULL,"
                    " updated_ms INTEGER NOT NULL)"
                )
                cursor.execute(
                    "INSERT OR IGNORE INTO notebooks (id, name) VALUES (?, ?)",
                    (DEFAULT_NOTEBOOK_ID, DEFAULT_NOTEBOOK_NAME),
                )
                cursor.execute(f"PRAGMA user_version={SCHEMA_VERSION}")
        connection.commit()
        return connection

    def _snapshot(self, db, rows, count):
        notebooks = [
            {"id": row[0], "name": row[1], "count": row[2]}
            for row in db.execute(
                "SELECT n.id, n.name, COUNT(t.id)"
                " FROM notebooks n LEFT JOIN notes t ON t.notebook_id = n.id"
                " GROUP BY n.id ORDER BY n.id"
            ).fetchall()
        ]
        capped = rows[: self.response_limit]
        return {
            "notebooks": notebooks,
            "notes": [
                {"id": row[0], "title": row[1], "notebookId": row[2],
                 "preview": preview_of(row[3]),
                 "createdMs": row[4], "updatedMs": row[5]}
                for row in capped
            ],
            "count": count,
        }

    def _filtered(self, db, query, notebook_id):
        clauses = []
        params: list = []
        if notebook_id is not None:
            clauses.append("notebook_id = ?")
            params.append(notebook_id)
        if query:
            clauses.append(
                "(title LIKE ? ESCAPE '\\' COLLATE NOCASE"
                " OR body LIKE ? ESCAPE '\\' COLLATE NOCASE)"
            )
            pattern = "%" + _escape_like(query) + "%"
            params += [pattern, pattern]
        where = (" WHERE " + " AND ".join(clauses)) if clauses else ""
        rows = db.execute(
            "SELECT id, title, notebook_id, body, created_ms, updated_ms"
            f" FROM notes{where} ORDER BY updated_ms DESC, id DESC",
            params,
        ).fetchall()
        return rows, len(rows)

    def refresh(self, query=None, notebook_id=None):
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            rows, count = self._filtered(db, query, notebook_id)
            return self._snapshot(db, rows, count)

    def get(self, note_id):
        self._require_int(note_id)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            row = db.execute(
                "SELECT id, title, body, notebook_id, created_ms, updated_ms"
                " FROM notes WHERE id = ?",
                (note_id,),
            ).fetchone()
            if row is None:
                raise ValueError("Unknown note")
            return {
                "note": {
                    "id": row[0], "title": row[1], "body": row[2],
                    "notebookId": row[3], "createdMs": row[4],
                    "updatedMs": row[5],
                }
            }

    def _derive_title(self, title, body):
        if title:
            return title
        for line in body.splitlines():
            stripped = line.strip()
            if stripped:
                return stripped[:60]
        return "Untitled"

    def add(self, notebook_id=None):
        if notebook_id is None:
            notebook_id = DEFAULT_NOTEBOOK_ID
        self._require_int(notebook_id)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if db.execute(
                "SELECT id FROM notebooks WHERE id = ?",
                (notebook_id,),
            ).fetchone() is None:
                raise ValueError("Unknown notebook")
            count = db.execute("SELECT COUNT(*) FROM notes").fetchone()[0]
            if count >= self.storage_limit:
                raise ValueError("Too many notes")
            now_ms = time.time_ns() // 1_000_000
            cursor = db.execute(
                "INSERT INTO notes (title, body, notebook_id, created_ms, updated_ms)"
                " VALUES ('Untitled', '', ?, ?, ?)",
                (notebook_id, now_ms, now_ms),
            )
            new_id = cursor.lastrowid
            rows, total = self._filtered(db, None, None)
            snapshot = self._snapshot(db, rows, total)
            snapshot["newId"] = new_id
            return snapshot

    def update(self, note_id, title, body):
        self._require_int(note_id)
        if not isinstance(title, str) or len(title) > 200:
            raise ValueError("Invalid title")
        if not isinstance(body, str) or len(body) > 20000:
            raise ValueError("Invalid body")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if db.execute(
                "SELECT id FROM notes WHERE id = ?", (note_id,)
            ).fetchone() is None:
                raise ValueError("Unknown note")
            now_ms = time.time_ns() // 1_000_000
            db.execute(
                "UPDATE notes SET title = ?, body = ?, updated_ms = ? WHERE id = ?",
                (self._derive_title(title.strip(), body), body, now_ms, note_id),
            )
            rows, count = self._filtered(db, None, None)
            return self._snapshot(db, rows, count)

    def delete(self, note_id):
        self._require_int(note_id)
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            cursor = db.execute("DELETE FROM notes WHERE id = ?", (note_id,))
            if cursor.rowcount == 0:
                raise ValueError("Unknown note")
            rows, count = self._filtered(db, None, None)
            return self._snapshot(db, rows, count)

    def add_notebook(self, name):
        import re

        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,32}", name):
            raise ValueError("Invalid name")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if db.execute(
                "SELECT id FROM notebooks WHERE name = ? COLLATE NOCASE",
                (name,),
            ).fetchone() is None:
                total = db.execute("SELECT COUNT(*) FROM notebooks").fetchone()[0]
                if total >= MAX_NOTEBOOKS:
                    raise ValueError("Too many notebooks")
                db.execute("INSERT INTO notebooks (name) VALUES (?)", (name,))
            rows, count = self._filtered(db, None, None)
            return self._snapshot(db, rows, count)

    def delete_notebook(self, notebook_id):
        self._require_int(notebook_id)
        if notebook_id == DEFAULT_NOTEBOOK_ID:
            raise ValueError("Cannot delete the default notebook")
        with closing(self._connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            if db.execute(
                "SELECT id FROM notebooks WHERE id = ?", (notebook_id,)
            ).fetchone() is None:
                raise ValueError("Unknown notebook")
            db.execute(
                "UPDATE notes SET notebook_id = ? WHERE notebook_id = ?",
                (DEFAULT_NOTEBOOK_ID, notebook_id),
            )
            db.execute("DELETE FROM notebooks WHERE id = ?", (notebook_id,))
            rows, count = self._filtered(db, None, None)
            return self._snapshot(db, rows, count)

    @staticmethod
    def _require_int(value):
        if type(value) is not int:
            raise ValueError("Invalid id")
