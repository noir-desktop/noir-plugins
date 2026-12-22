"""Request validation and response shaping for the tasks plugin.

``invoke(action, request)`` validates one data request and returns the
full snapshot; ``run`` prints it. The QML only previews the ``#list``
token while typing; this module is the authority that parses it.
"""

import importlib.util
import os
import re
import sys


def _load_store():
    # Loaded by path (not `from store import`) so the tasks and notes
    # adapters never share a `store` module in one process.
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "store.py")
    spec = importlib.util.spec_from_file_location("tasks_store_module", path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module.Store


Store = _load_store()

ACTIONS = {
    "refresh",
    "add",
    "update",
    "toggle",
    "delete",
    "clear_done",
    "add_list",
    "delete_list",
}

TAG_PATTERN = re.compile(r"^#[A-Za-z0-9_-]{1,32}$")
NAME_PATTERN = re.compile(r"^[A-Za-z0-9_-]{1,32}$")
COMMAND_PATTERN = re.compile(r"^[a-z0-9-]{1,20}$")
FAILURE = {"ok": False, "message": "Could not save"}


def clean_text(value):
    """Strip control characters and trim; anything else stays verbatim."""
    return "".join(char for char in value if ord(char) >= 32 and ord(char) != 127).strip()


def parse_add_text(text):
    """Split raw add text into (title, list_name or None).

    The last whitespace-separated token naming a list (``#name``) is
    removed from the title; a longer tag stays in the title. The adapter
    validates lengths; this only previews.
    """
    cleaned = clean_text(text) if isinstance(text, str) else ""
    parts = cleaned.split()
    if parts and TAG_PATTERN.match(parts[-1]):
        return " ".join(parts[:-1]).strip(), parts[-1][1:]
    return cleaned, None


def invoke(action, request=None, data_dir=None):
    """Run one data action and return the snapshot (raises on failure)."""
    request = request if isinstance(request, dict) else {}
    path = None
    if data_dir:
        path = os.path.join(data_dir, "tasks.sqlite3")
    db = Store(path)
    if action == "refresh":
        return db.refresh()
    if action == "add":
        title, list_name = parse_add_text(request.get("text", ""))
        if not title:
            raise ValueError("Invalid title")
        if len(title) > 200:
            raise ValueError("Invalid title")
        return db.add(title, list_name)
    if action == "update":
        task_id = request.get("id")
        if type(task_id) is not int:
            raise ValueError("Invalid id")
        title = clean_text(request.get("title", "")) if isinstance(request.get("title"), str) else ""
        if not title or len(title) > 200:
            raise ValueError("Invalid title")
        return db.update(task_id, title)
    if action in ("toggle", "delete"):
        task_id = request.get("id")
        if type(task_id) is not int:
            raise ValueError("Invalid id")
        return db.toggle(task_id) if action == "toggle" else db.delete(task_id)
    if action == "clear_done":
        return db.clear_done()
    if action == "add_list":
        name = request.get("name")
        if not isinstance(name, str) or not NAME_PATTERN.match(name):
            raise ValueError("Invalid name")
        return db.add_list(name)
    if action == "delete_list":
        list_id = request.get("id")
        if type(list_id) is not int:
            raise ValueError("Invalid id")
        return db.delete_list(list_id)
    raise ValueError("Unknown action")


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


def _task_row(task, list_names):
    return {
        "id": f"task-{task['id']}",
        "title": clean_output(task["title"])[:120],
        "subtitle": clean_output(list_names.get(task["listId"], ""))[:160],
        "icon": "check",
        "actions": [
            {"id": "complete", "label": "Complete", "primary": True},
            {"id": "delete", "label": "Delete", "destructive": True},
        ],
    }


def launcher_query(request, data_dir=None):
    """Answer a launcher query; anything off-command returns no rows."""
    query = request.get("query") if isinstance(request, dict) else ""
    limit = request.get("limit") if isinstance(request, dict) else 0
    if type(limit) is not int or not 1 <= limit <= 50:
        limit = 50
    rest = split_command(query, command_name(request, "task"))
    if rest is None:
        return {"items": []}
    cleaned = clean_output(rest).strip()
    title_part, list_name = parse_add_text(cleaned)
    path = os.path.join(data_dir, "tasks.sqlite3") if data_dir else None
    snapshot = Store(path).refresh()
    list_names = {item["id"]: item["name"] for item in snapshot["lists"]}
    wanted_list = None
    if list_name is not None:
        for item in snapshot["lists"]:
            if item["name"].lower() == list_name.lower():
                wanted_list = item["id"]
                break
    needle = title_part.lower()
    items = []
    if cleaned and title_part:
        row = {"id": "add", "title": f"Add task: {cleaned}"[:120],
               "icon": "check",
               "actions": [{"id": "add", "label": "Add", "primary": True}]}
        if list_name is not None:
            row["subtitle"] = list_name
        items.append(row)
    if wanted_list is not None or list_name is None:
        for task in snapshot["tasks"]:
            if task["done"]:
                continue
            if needle not in task["title"].lower():
                continue
            if wanted_list is not None and task["listId"] != wanted_list:
                continue
            items.append(_task_row(task, list_names))
            if len(items) >= limit:
                break
    return {"items": items[:limit]}


def launcher_activate(request, data_dir=None):
    """Run one launcher action; failures use the fixed message."""
    query = request.get("query") if isinstance(request, dict) else ""
    item_id = request.get("itemId") if isinstance(request, dict) else None
    action_id = request.get("actionId") if isinstance(request, dict) else None
    try:
        rest = split_command(query, command_name(request, "task"))
        if rest is None:
            raise ValueError("Invalid query")
        path = os.path.join(data_dir, "tasks.sqlite3") if data_dir else None
        db = Store(path)
        if action_id == "add" and item_id == "add":
            title, list_name = parse_add_text(clean_output(rest).strip())
            if not title:
                raise ValueError("Invalid title")
            db.add(title, list_name)
            return {"ok": True}
        if isinstance(item_id, str) and item_id.startswith("task-"):
            task_id = int(item_id[len("task-"):])
            if action_id == "complete":
                db.toggle(task_id)
                return {"ok": True, "close": False}
            if action_id == "delete":
                db.delete(task_id)
                return {"ok": True, "close": False}
        raise ValueError("Unknown action")
    except (ValueError, TypeError, OSError):
        return dict(FAILURE)
