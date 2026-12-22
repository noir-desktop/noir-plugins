"""Launcher provider tests for the notes plugin."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

PLUGIN = Path(__file__).resolve().parents[1] / "notes"


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, PLUGIN / filename)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name + "_launcher"] = module
    spec.loader.exec_module(module)
    return module


store = load("notes_store", "store.py")
notes = load("notes_adapter", "notes.py")


def fresh_dir(test):
    tmp = tempfile.TemporaryDirectory()
    test.addCleanup(tmp.cleanup)
    return tmp.name


class NotesLauncherTest(unittest.TestCase):
    def seed(self, data_dir):
        first = notes.invoke("add", {}, data_dir=data_dir)["newId"]
        notes.invoke("update", {"id": first, "title": "Call mum",
                                "body": "dinner at eight"}, data_dir=data_dir)
        second = notes.invoke("add", {}, data_dir=data_dir)["newId"]
        notes.invoke("update", {"id": second, "title": "Ideas",
                                "body": "sail around the island"}, data_dir=data_dir)

    def query(self, data_dir, query, limit=8, settings=None):
        request = {"query": query, "limit": limit}
        if settings is not None:
            request["settings"] = settings
        return notes.launcher_query(request, data_dir=data_dir)

    def test_empty_rest_lists_recent_notes(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = self.query(data_dir, "/note")
        self.assertEqual(len(result["items"]), 2)
        first = result["items"][0]
        self.assertTrue(first["id"].startswith("note-"))
        self.assertEqual(
            [action["id"] for action in first["actions"]], ["copy", "delete"])
        self.assertTrue(first["actions"][0]["primary"])
        self.assertTrue(first["actions"][1]["destructive"])

    def test_empty_rest_caps_at_ten(self):
        data_dir = fresh_dir(self)
        for _ in range(12):
            notes.invoke("add", {}, data_dir=data_dir)
        result = self.query(data_dir, "/note", limit=50)
        self.assertEqual(len(result["items"]), 10)

    def test_non_command_query_stays_empty(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        for query in ("note", "/notes", "/notex", "call"):
            self.assertEqual(self.query(data_dir, query)["items"], [], query)

    def test_quick_note_row_first(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        notes.invoke("add_notebook", {"name": "home"}, data_dir=data_dir)
        third = notes.invoke("add", {"notebookId": 2}, data_dir=data_dir)["newId"]
        notes.invoke("update", {"id": third, "title": "Evening",
                                "body": "call mum about dinner tomorrow"},
                     data_dir=data_dir)
        result = self.query(data_dir, "/note call mum about dinner #home")
        self.assertEqual(result["items"][0]["id"], "create")
        self.assertTrue(result["items"][0]["title"].startswith("New note:"))
        self.assertEqual(result["items"][0]["subtitle"], "home")
        self.assertEqual(result["items"][0]["actions"][0]["id"], "create")
        self.assertEqual(
            [item["id"] for item in result["items"][1:]], [f"note-{third}"])

    def test_bare_notebook_token_shows_no_creation_row(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = self.query(data_dir, "/note #home")
        self.assertNotIn("create", [item["id"] for item in result["items"]])

    def test_custom_command_setting(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        settings = {"command": "memo"}
        self.assertEqual(len(self.query(data_dir, "/memo", settings=settings)["items"]), 2)
        self.assertEqual(self.query(data_dir, "/note", settings=settings)["items"], [])

    def test_rows_obey_host_limits(self):
        data_dir = fresh_dir(self)
        new_id = notes.invoke("add", {}, data_dir=data_dir)["newId"]
        notes.invoke("update", {"id": new_id, "title": "t" * 200,
                                "body": "b" * 500}, data_dir=data_dir)
        result = self.query(data_dir, "/note")
        for item in result["items"]:
            self.assertTrue(1 <= len(item["title"]) <= 120)
            self.assertTrue(len(item.get("subtitle", "")) <= 160)
            self.assertTrue(item["id"].isprintable())

    def test_activate_create(self):
        data_dir = fresh_dir(self)
        result = notes.launcher_activate(
            {"itemId": "create", "actionId": "create",
             "query": "/note call mum about dinner #home"}, data_dir=data_dir)
        self.assertEqual(result, {"ok": True})
        snapshot = notes.invoke("refresh", {}, data_dir=data_dir)
        self.assertEqual(len(snapshot["notebooks"]), 2)
        self.assertEqual(snapshot["notes"][0]["title"], "call mum about dinner")

    def test_activate_create_failure(self):
        data_dir = fresh_dir(self)
        result = notes.launcher_activate(
            {"itemId": "create", "actionId": "create", "query": "/note"},
            data_dir=data_dir)
        self.assertEqual(result, {"ok": False, "message": "Could not save"})

    def test_activate_copy(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        with patch.object(notes.subprocess, "run") as run:
            run.return_value.returncode = 0
            result = notes.launcher_activate(
                {"itemId": "note-1", "actionId": "copy", "query": "/note"},
                data_dir=data_dir)
        self.assertEqual(result, {"ok": True})
        args, kwargs = run.call_args
        self.assertEqual(args[0], ["wl-copy"])
        self.assertEqual(kwargs["input"], "dinner at eight")

    def test_activate_copy_missing_binary(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        with patch.object(notes.subprocess, "run",
                           side_effect=FileNotFoundError("no wl-copy")):
            result = notes.launcher_activate(
                {"itemId": "note-1", "actionId": "copy", "query": "/note"},
                data_dir=data_dir)
        self.assertEqual(
            result, {"ok": False, "message": "wl-copy is not installed"})

    def test_activate_delete_keeps_launcher_open(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = notes.launcher_activate(
            {"itemId": "note-1", "actionId": "delete", "query": "/note"},
            data_dir=data_dir)
        self.assertEqual(result, {"ok": True, "close": False})
        self.assertEqual(notes.invoke("refresh", {}, data_dir=data_dir)["count"], 1)

    def test_activate_unknown(self):
        data_dir = fresh_dir(self)
        self.assertEqual(
            notes.launcher_activate(
                {"itemId": "note-999", "actionId": "delete", "query": "/note"},
                data_dir=data_dir),
            {"ok": False, "message": "Could not save"})


class NotesLauncherRunTest(unittest.TestCase):
    def test_run_serves_launcher_actions(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            query = subprocess.run(
                [str(PLUGIN / "run")],
                input=json.dumps({"apiVersion": 1, "action": "launcher.query",
                                  "query": "/note", "limit": 8}),
                text=True, capture_output=True, env=env, check=False)
            self.assertEqual(query.returncode, 0, query.stderr)
            self.assertIn("items", json.loads(query.stdout))


if __name__ == "__main__":
    unittest.main()
