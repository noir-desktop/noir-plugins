"""Adapter tests for the notes plugin (stdlib only, temporary data dir)."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "notes"


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, PLUGIN / filename)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


store = load("notes_store", "store.py")
notes = load("notes_adapter", "notes.py")


def fresh_store(test):
    tmp = tempfile.TemporaryDirectory()
    test.addCleanup(tmp.cleanup)
    return store.Store(str(Path(tmp.name) / "notes.sqlite3"))


class NotesStoreTest(unittest.TestCase):
    def test_refresh_creates_default_notebook(self):
        db = fresh_store(self)
        snapshot = db.refresh()
        self.assertEqual(
            snapshot["notebooks"], [{"id": 1, "name": "Notes", "count": 0}])
        self.assertEqual(snapshot["notes"], [])
        self.assertEqual(snapshot["count"], 0)
        self.assertTrue(Path(db.path).exists())

    def test_add_update_and_get(self):
        db = fresh_store(self)
        created = db.add(None)
        self.assertEqual(created["newId"], 1)
        note = db.get(1)
        self.assertEqual(note["note"]["title"], "Untitled")
        snapshot = db.update(1, "Shopping", "milk\nand eggs")
        self.assertEqual(snapshot["notes"][0]["title"], "Shopping")
        self.assertEqual(snapshot["notes"][0]["preview"], "milk and eggs")
        full = db.get(1)
        self.assertEqual(full["note"]["body"], "milk\nand eggs")

    def test_empty_title_derives_from_body(self):
        db = fresh_store(self)
        db.add(None)
        db.update(1, "", "\n\nCall mum about dinner\nsecond line")
        self.assertEqual(db.get(1)["note"]["title"], "Call mum about dinner")
        db.update(1, "", "   \n  ")
        self.assertEqual(db.get(1)["note"]["title"], "Untitled")
        db.update(1, "", "x" * 80)
        self.assertEqual(db.get(1)["note"]["title"], "x" * 60)

    def test_preview_cuts_and_flattens(self):
        db = fresh_store(self)
        db.add(None)
        db.update(1, "t", "one\ntwo\n" + "x" * 200)
        preview = db.refresh()["notes"][0]["preview"]
        self.assertEqual(len(preview), 120)
        self.assertNotIn("\n", preview)
        self.assertTrue(preview.startswith("one two "))

    def test_rejects_bad_input(self):
        db = fresh_store(self)
        with self.assertRaises(ValueError):
            db.update(1, "t", "b")
        with self.assertRaises(ValueError):
            db.get(999)
        with self.assertRaises(ValueError):
            db.delete(999)
        db.add(None)
        with self.assertRaises(ValueError):
            db.update(1, "x" * 201, "b")
        with self.assertRaises(ValueError):
            db.update(1, "t", "x" * 20001)

    def test_query_matches_literally(self):
        db = fresh_store(self)
        db.add(None)
        db.update(1, "Sale", "50%_off today")
        db.add(None)
        db.update(2, "Regular", "500 off tomorrow")
        found = db.refresh(query="50%_off")
        self.assertEqual([item["id"] for item in found["notes"]], [1])
        self.assertEqual(found["count"], 1)
        upper = db.refresh(query="SALE")
        self.assertEqual([item["id"] for item in upper["notes"]], [1])

    def test_query_combines_with_notebook_filter(self):
        db = fresh_store(self)
        db.add(None)
        db.update(1, "Call mum", "dinner")
        db.add_notebook("home")
        db.add(2)
        db.update(2, "Call dad", "dinner")
        both = db.refresh(query="call")
        self.assertEqual(both["count"], 2)
        notebook_id = db.refresh()["notebooks"][1]["id"]
        filtered = db.refresh(query="call", notebook_id=notebook_id)
        self.assertEqual([item["id"] for item in filtered["notes"]], [2])
        self.assertEqual(filtered["count"], 1)
        counts = db.refresh()["notebooks"]
        self.assertEqual([item["count"] for item in counts], [1, 1])

    def test_response_cap_and_sort(self):
        db = fresh_store(self)
        limited = store.Store(db.path, response_limit=2)
        limited.add(None)
        limited.add(None)
        limited.add(None)
        notes_rows = limited.refresh()["notes"]
        self.assertEqual(len(notes_rows), 2)
        self.assertEqual(limited.refresh()["count"], 3)
        updated = [item["updatedMs"] for item in notes_rows]
        self.assertTrue(updated[0] >= updated[1])

    def test_notebook_limits_and_noops(self):
        db = fresh_store(self)
        for index in range(19):
            db.add_notebook(f"book-{index}")
        with self.assertRaises(ValueError):
            db.add_notebook("extra")
        self.assertEqual(len(db.refresh()["notebooks"]), 20)
        same = db.add_notebook("BOOK-0")
        self.assertEqual(len(same["notebooks"]), 20)
        with self.assertRaises(ValueError):
            db.add_notebook("bad name")
        with self.assertRaises(ValueError):
            db.delete_notebook(1)
        with self.assertRaises(ValueError):
            db.delete_notebook(999)

    def test_delete_notebook_moves_notes(self):
        db = fresh_store(self)
        db.add_notebook("home")
        notebook_id = db.refresh()["notebooks"][1]["id"]
        db.add(notebook_id)
        snapshot = db.delete_notebook(notebook_id)
        self.assertEqual(len(snapshot["notebooks"]), 1)
        self.assertEqual(snapshot["notes"][0]["notebookId"], 1)

    def test_storage_limit(self):
        db = fresh_store(self)
        limited = store.Store(db.path, storage_limit=1)
        limited.add(None)
        with self.assertRaises(ValueError):
            limited.add(None)

    def test_higher_schema_version_refused(self):
        import sqlite3

        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        path = str(Path(tmp.name) / "notes.sqlite3")
        with sqlite3.connect(path) as connection:
            connection.execute("PRAGMA user_version = 99")
        with self.assertRaises(ValueError):
            store.Store(path).refresh()


class InvokeTest(unittest.TestCase):
    def test_invoke_validates(self):
        db = fresh_store(self)
        with self.assertRaises(ValueError):
            notes.invoke("refresh", {"query": "x" * 101}, data_dir=db.dir)
        with self.assertRaises(ValueError):
            notes.invoke("add", {"notebookId": "1"}, data_dir=db.dir)
        with self.assertRaises(ValueError):
            notes.invoke("update", {"id": 1}, data_dir=db.dir)
        with self.assertRaises((ValueError, TypeError)):
            notes.invoke("delete", {"id": "1"}, data_dir=db.dir)
        with self.assertRaises(ValueError):
            notes.invoke("nope", {}, data_dir=db.dir)
        created = notes.invoke("add", {}, data_dir=db.dir)
        self.assertEqual(created["newId"], 1)
        fetched = notes.invoke("get", {"id": 1}, data_dir=db.dir)
        self.assertEqual(fetched["note"]["title"], "Untitled")


class NotesRunTest(unittest.TestCase):
    def run_plugin(self, payload, env):
        return subprocess.run(
            [str(PLUGIN / "run")],
            input=json.dumps(payload),
            text=True,
            capture_output=True,
            env=env,
            check=False,
        )

    def test_run_round_trip(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            refresh = self.run_plugin({"apiVersion": 1, "action": "refresh"}, env)
            self.assertEqual(refresh.returncode, 0, refresh.stderr)
            body = json.loads(refresh.stdout)
            self.assertEqual(body["apiVersion"], 1)
            self.assertEqual(body["notebooks"][0]["name"], "Notes")
            add = self.run_plugin(
                {"apiVersion": 1, "action": "add", "notebookId": 1}, env)
            self.assertEqual(add.returncode, 0, add.stderr)
            self.assertEqual(json.loads(add.stdout)["newId"], 1)

    def test_run_rejects_bad_requests(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            for payload in (
                {"apiVersion": 2, "action": "refresh"},
                {"apiVersion": 1, "action": "nope"},
                {"apiVersion": 1, "action": "get", "id": "x"},
            ):
                with self.subTest(payload=payload):
                    proc = self.run_plugin(payload, env)
                    self.assertNotEqual(proc.returncode, 0)
                    self.assertEqual(proc.stdout, "")

    def test_run_never_echoes_user_text_in_errors(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            marker = "secret-marker-text"
            proc = self.run_plugin(
                {"apiVersion": 1, "action": "update", "id": 1,
                 "title": marker, "body": "x"}, env)
            self.assertNotEqual(proc.returncode, 0)
            self.assertNotIn(marker, proc.stderr)
            self.assertNotIn(marker, proc.stdout)


if __name__ == "__main__":
    unittest.main()
