import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

PLUGIN = Path(__file__).resolve().parents[1] / 'obsidian-note'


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

    def test_search_open_and_create(self):
        vault = self.root / "Vault"
        vault.mkdir()
        (vault / "Example.md").write_text("note")
        self.env["OBSIDIAN_VAULT"] = str(vault)
        self.fake("xdg-open", """import os, sys
from pathlib import Path
Path(os.environ["TEST_ROOT"], "uri").write_text(sys.argv[1])
""")
        rows = self.call("launcher.query", query="Example", limit=8)["items"]
        note = next(row for row in rows if row["id"] != "create")
        self.assertTrue(self.call("launcher.activate", itemId=note["id"], actionId="open", query="Example")["ok"])
        self.assert_uri("obsidian://open?vault=Vault&file=Example")
        self.assertTrue(self.call("launcher.activate", itemId="create", actionId="create", query="New note")["ok"])
        self.assert_uri("obsidian://new?vault=Vault&name=New%20note")

    def assert_uri(self, expected):
        target = self.root / "uri"
        deadline = time.monotonic() + 2
        while time.monotonic() < deadline:
            if target.exists() and target.read_text() == expected:
                return
            time.sleep(0.01)
        self.fail("URI handler did not receive the expected URI")
