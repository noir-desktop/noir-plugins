"""Request validation and response shaping for the tasks plugin.

``invoke(action, request)`` validates one data request and returns the
full snapshot; ``run`` prints it. The QML only previews the ``#list``
token while typing; this module is the authority that parses it.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from store import Store  # noqa: E402

ACTIONS = {
    "refresh",
    "add",
    "toggle",
    "delete",
    "clear_done",
    "add_list",
    "delete_list",
}

TAG_PATTERN = re.compile(r"^#[A-Za-z0-9_-]{1,32}$")
NAME_PATTERN = re.compile(r"^[A-Za-z0-9_-]{1,32}$")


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
