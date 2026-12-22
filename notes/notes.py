"""Request validation and response shaping for the notes plugin.

``invoke(action, request)`` validates one data request and returns the
response; ``run`` prints it. Search escaping lives here so the QML and
any fork backend share the rule through ``Store``.
"""

import importlib.util
import os
import re
import sqlite3
import subprocess
import sys


def _load_store():
    # Loaded by path (not `from store import`) so the tasks and notes
    # adapters never share a `store` module in one process.
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "store.py")
    spec = importlib.util.spec_from_file_location("notes_store_module", path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module.Store


Store = _load_store()

ACTIONS = {
    "refresh",
    "get",
    "add",
    "update",
    "delete",
    "add_notebook",
    "delete_notebook",
}

NAME_PATTERN = re.compile(r"^[A-Za-z0-9_-]{1,32}$")
MAX_QUERY = 100
MAX_TITLE = 200
MAX_BODY = 20000


def _note_id(request):
    note_id = request.get("id")
    if type(note_id) is not int:
        raise ValueError("Invalid id")
    return note_id


def invoke(action, request=None, data_dir=None):
    """Run one data action and return the response (raises on failure)."""
    request = request if isinstance(request, dict) else {}
    path = None
    if data_dir:
        path = os.path.join(data_dir, "notes.sqlite3")
    db = Store(path)
    if action == "refresh":
        query = request.get("query", None)
        if query is None:
            query = None
        elif not isinstance(query, str) or len(query) > MAX_QUERY:
            raise ValueError("Invalid query")
        notebook_id = request.get("notebookId", None)
        if notebook_id is not None and type(notebook_id) is not int:
            raise ValueError("Invalid notebook")
        return db.refresh(query or None, notebook_id)
    if action == "get":
        return db.get(_note_id(request))
    if action == "add":
        notebook_id = request.get("notebookId", None)
        if notebook_id is not None and type(notebook_id) is not int:
            raise ValueError("Invalid notebook")
        return db.add(notebook_id)
    if action == "update":
        note_id = _note_id(request)
        title = request.get("title")
        body = request.get("body")
        if not isinstance(title, str) or len(title) > MAX_TITLE:
            raise ValueError("Invalid title")
        if not isinstance(body, str) or len(body) > MAX_BODY:
            raise ValueError("Invalid body")
        return db.update(note_id, title, body)
    if action == "delete":
        return db.delete(_note_id(request))
    if action == "add_notebook":
        name = request.get("name")
        if not isinstance(name, str) or not NAME_PATTERN.match(name):
            raise ValueError("Invalid name")
        return db.add_notebook(name)
    if action == "delete_notebook":
        notebook_id = request.get("id")
        if type(notebook_id) is not int:
            raise ValueError("Invalid id")
        return db.delete_notebook(notebook_id)
    raise ValueError("Unknown action")


COMMAND_PATTERN = re.compile(r"^[a-z0-9-]{1,20}$")
TAG_PATTERN = re.compile(r"^#[A-Za-z0-9_-]{1,32}$")
FAILURE = {"ok": False, "message": "Could not save"}
MISSING_COPY = {"ok": False, "message": "wl-copy is not installed"}
FAILED_COPY = {"ok": False, "message": "Could not copy"}


def command_name(request, default):
    """Launcher slash command from settings, else the default."""
    settings = request.get("settings") if isinstance(request, dict) else None
    name = settings.get("command") if isinstance(settings, dict) else None
    if isinstance(name, str) and COMMAND_PATTERN.match(name):
        return name
    return default


def split_command(query, command):
    """Rest after `/command`, or None when the query is not for us."""
    if not isinstance(query, str) or not query.startswith("/"):
        return None
    if query[1:1 + len(command)].lower() != command:
        return None
    tail = query[1 + len(command):]
    if tail != "" and not tail.startswith(" "):
        return None
    return tail.strip()


def clean_output(text):
    """Printable text only for launcher rows (host limit)."""
    return "".join(char for char in text if ord(char) >= 32 and ord(char) != 127)


def parse_notebook_token(text):
    """Split raw text into (body, notebook name or None); same rule as tasks."""
    cleaned = clean_output(text).strip() if isinstance(text, str) else ""
    parts = cleaned.split()
    if parts and TAG_PATTERN.match(parts[-1]):
        return " ".join(parts[:-1]).strip(), parts[-1][1:]
    return cleaned, None


def _note_row(note):
    return {
        "id": f"note-{note['id']}",
        "title": clean_output(note["title"])[:120],
        "subtitle": clean_output(note["preview"])[:160],
        "icon": "file-text",
        "actions": [
            {"id": "copy", "label": "Copy text", "primary": True},
            {"id": "delete", "label": "Delete", "destructive": True},
        ],
    }


def launcher_query(request, data_dir=None):
    """Answer a launcher query; anything off-command returns no rows."""
    query = request.get("query") if isinstance(request, dict) else ""
    limit = request.get("limit") if isinstance(request, dict) else 0
    if type(limit) is not int or not 1 <= limit <= 50:
        limit = 50
    rest = split_command(query, command_name(request, "note"))
    if rest is None:
        return {"items": []}
    cleaned = clean_output(rest).strip()
    body_part, notebook_name = parse_notebook_token(cleaned)
    path = os.path.join(data_dir, "notes.sqlite3") if data_dir else None
    db = Store(path)
    wanted_notebook = None
    if notebook_name is not None:
        for item in db.refresh()["notebooks"]:
            if item["name"].lower() == notebook_name.lower():
                wanted_notebook = item["id"]
                break
    items = []
    if cleaned and body_part:
        row = {"id": "create", "title": f"New note: {cleaned}"[:120],
               "icon": "file-text",
               "actions": [{"id": "create", "label": "Create", "primary": True}]}
        if notebook_name is not None:
            row["subtitle"] = notebook_name
        items.append(row)
    if wanted_notebook is not None or notebook_name is None:
        snapshot = db.refresh(
            query=body_part or None, notebook_id=wanted_notebook)
        items += [_note_row(note) for note in snapshot["notes"]]
    if not cleaned:
        return {"items": items[: min(limit, 10)]}
    return {"items": items[:limit]}


def launcher_activate(request, data_dir=None):
    """Run one launcher action; failures use the fixed messages."""
    query = request.get("query") if isinstance(request, dict) else ""
    item_id = request.get("itemId") if isinstance(request, dict) else None
    action_id = request.get("actionId") if isinstance(request, dict) else None
    try:
        rest = split_command(query, command_name(request, "note"))
        if rest is None:
            raise ValueError("Invalid query")
        path = os.path.join(data_dir, "notes.sqlite3") if data_dir else None
        db = Store(path)
        if action_id == "create" and item_id == "create":
            body, notebook_name = parse_notebook_token(clean_output(rest).strip())
            if not body:
                raise ValueError("Invalid body")
            notebook_id = 1
            if notebook_name is not None:
                found = None
                for item in db.refresh()["notebooks"]:
                    if item["name"].lower() == notebook_name.lower():
                        found = item["id"]
                        break
                notebook_id = found if found is not None else db.add_notebook(
                    notebook_name)["notebooks"][-1]["id"]
            new_id = db.add(notebook_id)["newId"]
            db.update(new_id, "", body)
            return {"ok": True}
        if isinstance(item_id, str) and item_id.startswith("note-"):
            note_id = int(item_id[len("note-"):])
            if action_id == "copy":
                body = db.get(note_id)["note"]["body"]
                try:
                    proc = subprocess.run(
                        ["wl-copy"], input=body, text=True, timeout=2,
                        capture_output=True)
                except FileNotFoundError:
                    return dict(MISSING_COPY)
                except subprocess.TimeoutExpired:
                    return dict(FAILED_COPY)
                return {"ok": True} if proc.returncode == 0 else dict(FAILED_COPY)
            if action_id == "delete":
                db.delete(note_id)
                return {"ok": True, "close": False}
        raise ValueError("Unknown action")
    except (ValueError, TypeError, OSError, sqlite3.Error):
        return dict(FAILURE)
