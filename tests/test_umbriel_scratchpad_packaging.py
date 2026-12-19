"""umbriel-scratchpad install-layout guard."""

import re
import unittest
from pathlib import Path


PLUGIN = Path(__file__).resolve().parents[1] / "umbriel-scratchpad"
IMPORT_RE = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
ICON_NAME_RE = re.compile(r'name:\s*"([^"]+)"')


class UmbrielScratchpadPackagingTest(unittest.TestCase):
    def test_no_qml_import_escapes_plugin_dir(self):
        offenders = []
        for path in sorted(PLUGIN.rglob("*.qml")):
            for target in IMPORT_RE.findall(path.read_text()):
                if target.startswith(".") and not (
                    path.parent / target
                ).resolve().is_relative_to(PLUGIN):
                    offenders.append(f"{path.name}: {target}")
        self.assertEqual(offenders, [])

    def test_plugin_icons_ship_inside_plugin(self):
        used = set()
        for path in (PLUGIN / "Plugin.qml", PLUGIN / "ScratchpadPanel.qml"):
            used |= set(ICON_NAME_RE.findall(path.read_text()))
        missing = sorted(
            name
            for name in used
            if not list(PLUGIN.rglob(f"{name}.svg"))
        )
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
