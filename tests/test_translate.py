import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

PLUGIN = Path(__file__).resolve().parents[1] / 'translate'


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

    def test_translate_and_copy(self):
        self.fake("curl", """import json
print(json.dumps([[["hello", "olá"]]]))
""")
        self.fake("wl-copy", """import os, sys
from pathlib import Path
Path(os.environ["TEST_ROOT"], "copy").write_text(sys.stdin.read())
""")
        rows = self.call("launcher.query", query="pt:en olá", limit=8)["items"]
        self.assertEqual(rows[0]["title"], "hello")
        self.assertTrue(self.call("launcher.activate", query="pt:en olá", itemId=rows[0]["id"], actionId="copy")["ok"])
        self.assertEqual((self.root / "copy").read_text(), "hello")
