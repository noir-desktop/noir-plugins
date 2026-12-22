"""Adapter tests for the tasks plugin (stdlib only, temporary data dir)."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "tasks"


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, PLUGIN / filename)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


store = load("tasks_store", "store.py")
tasks = load("tasks_adapter", "tasks.py")


def fresh_store(test):
    tmp = tempfile.TemporaryDirectory()
    test.addCleanup(tmp.cleanup)
    return store.Store(str(Path(tmp.name) / "tasks.sqlite3"))


class TasksStoreTest(unittest.TestCase):
    def test_refresh_creates_inbox(self):
        db = fresh_store(self)
        snapshot = db.refresh()
        self.assertEqual(snapshot["lists"], [{"id": 1, "name": "Inbox", "open": 0, "done": 0}])
        self.assertEqual(snapshot["tasks"], [])
        self.assertEqual(snapshot["open"], 0)
        self.assertEqual(snapshot["done"], 0)
        self.assertTrue(Path(db.path).exists())

    def test_add_with_list_token(self):
        db = fresh_store(self)
        snapshot = db.add("Buy milk", "errands")
        self.assertEqual(len(snapshot["lists"]), 2)
        self.assertEqual(snapshot["lists"][1]["name"], "errands")
        self.assertEqual(snapshot["tasks"][0]["title"], "Buy milk")
        self.assertEqual(snapshot["tasks"][0]["listId"], snapshot["lists"][1]["id"])
        self.assertEqual(snapshot["open"], 1)

    def test_add_reuses_list_case_insensitively(self):
        db = fresh_store(self)
        first = db.add("Buy milk", "errands")
        second = db.add("Buy eggs", "Errands")
        names = lambda snapshot: [(item["id"], item["name"]) for item in snapshot["lists"]]
        self.assertEqual(names(first), names(second))
        self.assertEqual(len(second["lists"]), 2)

    def test_add_rejects_empty_title(self):
        db = fresh_store(self)
        with self.assertRaises(ValueError):
            db.add("", None)
        with self.assertRaises(ValueError):
            db.add("   ", "errands")
        self.assertEqual(db.refresh()["open"], 0)

    def test_add_rejects_long_title(self):
        db = fresh_store(self)
        with self.assertRaises(ValueError):
            db.add("x" * 201, None)
        self.assertEqual(db.refresh()["open"], 0)

    def test_list_limit_counts_inbox(self):
        db = fresh_store(self)
        for index in range(19):
            db.add_list(f"list-{index}")
        with self.assertRaises(ValueError):
            db.add("one more", "extra")
        self.assertEqual(len(db.refresh()["lists"]), 20)

    def test_add_list_is_case_insensitive_noop(self):
        db = fresh_store(self)
        db.add_list("Errands")
        snapshot = db.add_list("errands")
        self.assertEqual(len(snapshot["lists"]), 2)

    def test_add_list_rejects_bad_names(self):
        db = fresh_store(self)
        for name in ("", "has space", "way-too-long-" + "x" * 30, "semi;colon"):
            with self.assertRaises(ValueError):
                db.add_list(name)

    def test_delete_list_moves_tasks_to_inbox(self):
        db = fresh_store(self)
        db.add("Buy milk", "errands")
        list_id = db.refresh()["lists"][1]["id"]
        snapshot = db.delete_list(list_id)
        self.assertEqual(len(snapshot["lists"]), 1)
        self.assertEqual(snapshot["tasks"][0]["listId"], 1)

    def test_delete_inbox_fails(self):
        db = fresh_store(self)
        with self.assertRaises(ValueError):
            db.delete_list(1)
        with self.assertRaises(ValueError):
            db.delete_list(999)

    def test_toggle_and_delete(self):
        db = fresh_store(self)
        task_id = db.add("Buy milk", None)["tasks"][0]["id"]
        toggled = db.toggle(task_id)
        self.assertEqual(toggled["open"], 0)
        self.assertEqual(toggled["done"], 1)
        self.assertTrue(toggled["tasks"][0]["done"])
        back = db.toggle(task_id)
        self.assertEqual(back["open"], 1)
        removed = db.delete(task_id)
        self.assertEqual(removed["open"], 0)
        with self.assertRaises(ValueError):
            db.toggle(task_id)

    def test_update_title(self):
        db = fresh_store(self)
        task_id = db.add("Buy milk", None)["tasks"][0]["id"]
        updated = db.update(task_id, "Buy oat milk")
        self.assertEqual(updated["tasks"][0]["title"], "Buy oat milk")
        with self.assertRaises(ValueError):
            db.update(task_id, "")
        with self.assertRaises(ValueError):
            db.update(task_id, "x" * 201)
        with self.assertRaises(ValueError):
            db.update(999, "Valid")

    def test_clear_done(self):
        db = fresh_store(self)
        db.add("done one", None)
        db.add("open one", None)
        task_id = db.refresh()["tasks"][0]["id"]
        db.toggle(task_id)
        snapshot = db.clear_done()
        self.assertEqual(snapshot["done"], 0)
        self.assertEqual(snapshot["open"], 1)

    def test_special_characters_stored_verbatim(self):
        db = fresh_store(self)
        title = "100%_off 'quoted' \"done\"; drop table"
        snapshot = db.add(title, None)
        self.assertEqual(snapshot["tasks"][0]["title"], title)

    def test_higher_schema_version_refused(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        import sqlite3

        path = str(Path(tmp.name) / "tasks.sqlite3")
        with sqlite3.connect(path) as connection:
            connection.execute("PRAGMA user_version = 99")
        with self.assertRaises(ValueError):
            store.Store(path).refresh()

    def test_response_cap_trims_done_first(self):
        db = fresh_store(self)
        ids = [db.add(f"task {index}", None)["tasks"][-1]["id"] for index in range(10)]
        for task_id in ids[:6]:
            db.toggle(task_id)
        snapshot = store.Store(db.path, response_limit=3).refresh()
        self.assertEqual(len(snapshot["tasks"]), 3)
        self.assertEqual(snapshot["open"], 4)
        self.assertEqual(snapshot["done"], 6)
        self.assertTrue(all(not item["done"] for item in snapshot["tasks"]))
        self.assertEqual(
            [item["title"] for item in snapshot["tasks"]],
            ["task 6", "task 7", "task 8"],
        )

    def test_storage_limit(self):
        db = fresh_store(self)
        limited = store.Store(db.path, storage_limit=3)
        limited.add("one", None)
        limited.add("two", None)
        limited.add("three", None)
        with self.assertRaises(ValueError):
            limited.add("four", None)

    def test_sorting(self):
        db = fresh_store(self)
        db.add("first", None)
        db.add("second", None)
        titles = [item["title"] for item in db.refresh()["tasks"]]
        self.assertEqual(titles, ["first", "second"])


class ParseAddTextTest(unittest.TestCase):
    def test_last_token_names_list(self):
        self.assertEqual(tasks.parse_add_text("Buy milk #errands"), ("Buy milk", "errands"))
        self.assertEqual(tasks.parse_add_text("#errands"), ("", "errands"))
        self.assertEqual(tasks.parse_add_text("Buy #milk #errands"), ("Buy #milk", "errands"))

    def test_long_tag_stays_in_title(self):
        text = "note #" + "x" * 33
        self.assertEqual(tasks.parse_add_text(text), (text, None))

    def test_invoke_rejects_bad_input(self):
        db = fresh_store(self)
        for action, request in [
            ("add", {"text": ""}),
            ("add", {"text": "#errands"}),
            ("add", {"text": "x" * 201}),
            ("toggle", {"id": "1"}),
            ("toggle", {"id": True}),
            ("delete", {"id": 999}),
            ("delete_list", {"id": 1}),
            ("add_list", {"name": "bad name"}),
        ]:
            with self.subTest(action=action, request=request):
                with self.assertRaises((ValueError, TypeError)):
                    tasks.invoke(action, request, data_dir=db.dir)


class TasksRunTest(unittest.TestCase):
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
            self.assertEqual(body["lists"][0]["name"], "Inbox")
            add = self.run_plugin({"apiVersion": 1, "action": "add", "text": "Buy milk #errands"}, env)
            self.assertEqual(add.returncode, 0, add.stderr)
            task_id = json.loads(add.stdout)["tasks"][0]["id"]
            self.assertEqual(json.loads(add.stdout)["tasks"][0]["title"], "Buy milk")
            upd = self.run_plugin({"apiVersion": 1, "action": "update", "id": task_id, "title": "Buy oat milk"}, env)
            self.assertEqual(upd.returncode, 0, upd.stderr)
            self.assertEqual(json.loads(upd.stdout)["tasks"][0]["title"], "Buy oat milk")

    def test_run_rejects_bad_requests(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            for payload in (
                {"apiVersion": 2, "action": "refresh"},
                {"apiVersion": 1, "action": "nope"},
                {"apiVersion": 1, "action": "add", "text": ""},
                {"apiVersion": 1, "action": "toggle", "id": "x"},
            ):
                with self.subTest(payload=payload):
                    proc = self.run_plugin(payload, env)
                    self.assertNotEqual(proc.returncode, 0)
                    self.assertEqual(proc.stdout, "")
                    self.assertTrue(proc.stderr.strip())
                    self.assertNotIn("Buy milk", proc.stderr)

    def test_run_never_echoes_user_text_in_errors(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            marker = "secret-marker-text"
            proc = self.run_plugin({"apiVersion": 1, "action": "add", "text": marker * 30}, env)
            self.assertNotEqual(proc.returncode, 0)
            self.assertNotIn(marker, proc.stderr)
            self.assertNotIn(marker, proc.stdout)


if __name__ == "__main__":
    unittest.main()
