"""Request validation and response shaping for the notes plugin.

``invoke(action, request)`` validates one data request and returns the
response; ``run`` prints it. Search escaping lives here so the QML and
any fork backend share the rule through ``Store``.
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from store import Store  # noqa: E402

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
