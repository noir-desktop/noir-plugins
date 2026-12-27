import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

PLUGIN = Path(__file__).resolve().parents[1] / 'clipboard'


class PluginTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.env = dict(os.environ, PATH=str(self.root) + ":" + os.environ["PATH"], TEST_ROOT=str(self.root))

    def fake(self, name, body):
        path = self.root / name
        path.write_text("#!/usr/bin/env python3\n" + body)
        path.chmod(0o755)

    def call(self, action, **args):
        request = {"apiVersion": 1, "action": action, **args}
        result = subprocess.run([str(PLUGIN / "run")], input=json.dumps(request),
                                capture_output=True, text=True, env=self.env, timeout=5)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_query_delete_paste_and_clear(self):
        self.fake("cliphist", r"""import os, sys
from pathlib import Path
root = Path(os.environ["TEST_ROOT"])
if sys.argv[1] == "list": print("1\thello world\n2\t[[ binary data png ]]")
elif sys.argv[1] == "decode": print("hello world", end="")
else: (root / "action").write_text(sys.argv[1] + ":" + sys.stdin.read())
""")
        self.fake("wl-copy", """import os, sys
from pathlib import Path
Path(os.environ["TEST_ROOT"], "copy").write_text(sys.stdin.read())
""")
        rows = self.call("launcher.query", query="hello", limit=8)["items"]
        self.assertEqual(rows[0]["title"], "hello world")
        self.assertTrue(rows[0]["actions"][1]["destructive"])
        result = self.call("launcher.activate", query="", itemId=rows[0]["id"], actionId="delete")
        self.assertFalse(result["close"])
        self.assertEqual((self.root / "action").read_text(), "delete:1\thello world")
        self.assertTrue(self.call("launcher.activate", query="", itemId=rows[0]["id"], actionId="paste")["ok"])
        self.assertEqual((self.root / "copy").read_text(), "hello world")
        self.assertTrue(self.call("launcher.activate", query="", itemId="clear", actionId="clear")["ok"])
        self.assertEqual((self.root / "action").read_text(), "wipe:")

    def test_paste_returns_while_wl_copy_keeps_serving_in_the_background(self):
        self.fake("cliphist", """import sys
if sys.argv[1] == "list": print("1\\thello world")
else: print("hello world", end="")
""")
        self.fake("wl-copy", """import os, subprocess, sys
sys.stdin.read()
subprocess.Popen(["sleep", "8"], stdout=sys.stdout, stderr=sys.stderr, start_new_session=True)
""")
        started = time.monotonic()
        result = subprocess.run([str(PLUGIN / "run")], capture_output=True, text=True, env=self.env, timeout=7,
                                input=json.dumps({"apiVersion": 1, "action": "launcher.activate", "query": "",
                                                  "itemId": "1", "actionId": "paste"}))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(json.loads(result.stdout)["ok"])
        self.assertLess(time.monotonic() - started, 2)
