"""tasks install-layout guard (same contract as ai-usage packaging)."""
import re
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "tasks"
SHELL_ICONS = (Path(__file__).resolve().parents[2] / "noir-shell" / "vendor"
               / "noir-ui" / "icons")


def is_shell_noir_ui(target):
    parts = [part for part in target.split("/") if part not in ("", ".")]
    return parts[:1] == ["noir-ui"]
IMPORT_RE = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
ICON_NAME_RE = re.compile(r'iconName:\s*"([^"]+)"|name:\s*"([^"]+)"')


class TasksPackagingTest(unittest.TestCase):
    def test_no_qml_import_escapes_plugin_dir(self):
        offenders = []
        for path in sorted(PLUGIN.glob("*.qml")):
            for target in IMPORT_RE.findall(path.read_text()):
                if is_shell_noir_ui(target):
                    continue
                if target.startswith(".") and not (
                    path.parent / target
                ).resolve().is_relative_to(PLUGIN):
                    offenders.append(f"{path.name}: {target}")
        self.assertEqual(offenders, [])

    def test_every_used_icon_resolves(self):
        used = set()
        for path in sorted(PLUGIN.glob("*.qml")):
            for icon_name, name in ICON_NAME_RE.findall(path.read_text()):
                used.add(icon_name or name)
        if not SHELL_ICONS.is_dir():
            self.skipTest("no sibling noir-shell checkout with noir-ui icons")
        shell = {path.stem for path in SHELL_ICONS.glob("*.svg")}
        missing = sorted(
            name for name in used
            if not list(PLUGIN.rglob(f"{name}.svg")) and name not in shell
        )
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
