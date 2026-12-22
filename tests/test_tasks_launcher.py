"""Launcher provider tests for the tasks plugin."""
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
    sys.modules[spec.name + "_launcher"] = module
    spec.loader.exec_module(module)
    return module


store = load("tasks_store", "store.py")
tasks = load("tasks_adapter", "tasks.py")


def fresh_dir(test):
    tmp = tempfile.TemporaryDirectory()
    test.addCleanup(tmp.cleanup)
    return tmp.name


class TasksLauncherTest(unittest.TestCase):
    def seed(self, data_dir):
        tasks.invoke("add", {"text": "Buy milk #errands"}, data_dir=data_dir)
        tasks.invoke("add", {"text": "Call mum"}, data_dir=data_dir)

    def query(self, data_dir, query, limit=8, settings=None):
        request = {"query": query, "limit": limit}
        if settings is not None:
            request["settings"] = settings
        return tasks.launcher_query(request, data_dir=data_dir)

    def test_empty_rest_lists_open_tasks(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = self.query(data_dir, "/task")
        self.assertEqual(len(result["items"]), 2)
        first = result["items"][0]
        self.assertTrue(first["id"].startswith("task-"))
        self.assertIn(first["subtitle"], ("errands", "Inbox"))
        self.assertEqual(
            [action["id"] for action in first["actions"]], ["complete", "delete"])
        self.assertTrue(first["actions"][0]["primary"])
        self.assertTrue(first["actions"][1]["destructive"])

    def test_non_command_query_stays_empty(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        for query in ("task", "/tasks", "/taskx", "buy", "/note buy"):
            self.assertEqual(
                self.query(data_dir, query)["items"], [], query)

    def test_command_matches_case_insensitively(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        self.assertEqual(
            len(self.query(data_dir, "/Task")["items"]), 2)

    def test_creation_row_first(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = self.query(data_dir, "/task buy milk #errands")
        self.assertEqual(result["items"][0]["id"], "add")
        self.assertTrue(result["items"][0]["title"].startswith("Add task:"))
        self.assertEqual(result["items"][0]["subtitle"], "errands")
        self.assertEqual(result["items"][0]["actions"][0]["id"], "add")

    def test_bare_list_token_shows_no_creation_row(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        result = self.query(data_dir, "/task #errands")
        ids = [item["id"] for item in result["items"]]
        self.assertNotIn("add", ids)
        self.assertTrue(all(item["subtitle"] == "errands" for item in result["items"]))

    def test_limit_caps_rows(self):
        data_dir = fresh_dir(self)
        for index in range(10):
            tasks.invoke("add", {"text": f"task {index}"}, data_dir=data_dir)
        result = self.query(data_dir, "/task", limit=3)
        self.assertEqual(len(result["items"]), 3)

    def test_custom_command_setting(self):
        data_dir = fresh_dir(self)
        self.seed(data_dir)
        settings = {"command": "todo"}
        self.assertEqual(len(self.query(data_dir, "/todo", settings=settings)["items"]), 2)
        self.assertEqual(self.query(data_dir, "/task", settings=settings)["items"], [])
        for bad in ("Todo", "has space", "x" * 21, 7):
            self.assertEqual(
                len(self.query(data_dir, "/task", settings={"command": bad})["items"]), 2)

    def test_rows_obey_host_limits(self):
        data_dir = fresh_dir(self)
        tasks.invoke("add", {"text": "x" * 200}, data_dir=data_dir)
        result = self.query(data_dir, "/task")
        for item in result["items"]:
            self.assertTrue(1 <= len(item["title"]) <= 120)
            self.assertTrue(len(item["subtitle"]) <= 160)
            self.assertTrue(item["id"].isprintable())
            self.assertLessEqual(len(item["actions"]), 4)
            self.assertNotIn("\n", item["title"])

    def test_activate_add_complete_delete(self):
        data_dir = fresh_dir(self)
        added = tasks.launcher_activate(
            {"itemId": "add", "actionId": "add",
             "query": "/task buy milk #errands"}, data_dir=data_dir)
        self.assertEqual(added, {"ok": True})
        snapshot = tasks.invoke("refresh", {}, data_dir=data_dir)
        self.assertEqual(snapshot["tasks"][0]["title"], "buy milk")
        task_id = snapshot["tasks"][0]["id"]
        done = tasks.launcher_activate(
            {"itemId": f"task-{task_id}", "actionId": "complete",
             "query": "/task"}, data_dir=data_dir)
        self.assertEqual(done, {"ok": True, "close": False})
        self.assertEqual(tasks.invoke("refresh", {}, data_dir=data_dir)["open"], 0)
        gone = tasks.launcher_activate(
            {"itemId": f"task-{task_id}", "actionId": "delete",
             "query": "/task"}, data_dir=data_dir)
        self.assertEqual(gone, {"ok": True, "close": False})
        self.assertEqual(tasks.invoke("refresh", {}, data_dir=data_dir)["done"], 0)

    def test_activate_failures_use_fixed_message(self):
        data_dir = fresh_dir(self)
        for request in (
            {"itemId": "task-999", "actionId": "complete", "query": "/task"},
            {"itemId": "add", "actionId": "add", "query": "/task"},
            {"itemId": "nope", "actionId": "complete", "query": "/task"},
            {"itemId": "add", "actionId": "nope", "query": "/task buy"},
        ):
            with self.subTest(request=request):
                result = tasks.launcher_activate(request, data_dir=data_dir)
                self.assertEqual(
                    result, {"ok": False, "message": "Could not save"})


class TasksLauncherRunTest(unittest.TestCase):
    def test_run_serves_launcher_actions(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_DATA_HOME=tmp)
            query = subprocess.run(
                [str(PLUGIN / "run")],
                input=json.dumps({"apiVersion": 1, "action": "launcher.query",
                                  "query": "/task", "limit": 8}),
                text=True, capture_output=True, env=env, check=False)
            self.assertEqual(query.returncode, 0, query.stderr)
            self.assertIn("items", json.loads(query.stdout))
            missing = subprocess.run(
                [str(PLUGIN / "run")],
                input=json.dumps({"apiVersion": 1, "action": "launcher.query"}),
                text=True, capture_output=True, env=env, check=False)
            self.assertEqual(missing.returncode, 0, missing.stderr)
            self.assertEqual(json.loads(missing.stdout), {"items": []})


if __name__ == "__main__":
    unittest.main()
