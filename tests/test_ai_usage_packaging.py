"""ai-usage install-layout guard.

The plugin installs as a single symlinked folder
(~/.config/noir-shell/plugins/ai-usage), so every QML import and every
icon file it needs must resolve inside that folder. A relative import
such as "../vendor/..." works in this checkout but breaks once installed.
"""

import re
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "ai-usage"
IMPORT_RE = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
ICON_NAME_RE = re.compile(r'iconName:\s*"([^"]+)"')
PROVIDER_ICON_RE = re.compile(r'icon:\s*"([^"]+)"')


class AiUsagePackagingTest(unittest.TestCase):
    def test_no_qml_import_escapes_plugin_dir(self):
        offenders = []
        for path in sorted(PLUGIN.rglob("*.qml")):
            for target in IMPORT_RE.findall(path.read_text()):
                if target.startswith(".") and not (
                    path.parent / target
                ).resolve().is_relative_to(PLUGIN):
                    offenders.append(f"{path.name}: {target}")
        self.assertEqual(offenders, [])

    def test_every_used_icon_ships_inside_plugin(self):
        used = set(ICON_NAME_RE.findall((PLUGIN / "UsagePanel.qml").read_text()))
        used |= set(ICON_NAME_RE.findall((PLUGIN / "ProviderTabs.qml").read_text()))
        used |= set(PROVIDER_ICON_RE.findall((PLUGIN / "lib" / "usage.js").read_text()))
        missing = [
            name for name in sorted(used) if not list(PLUGIN.rglob(f"{name}.svg"))
        ]
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
