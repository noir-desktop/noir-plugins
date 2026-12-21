"""ai-usage install-layout guard.

The plugin installs as a single symlinked folder
(~/.config/noir-shell/plugins/ai-usage), so every QML import and every
icon file it needs must resolve inside that folder. A relative import
such as "../vendor/..." works in this checkout but breaks once installed.
The noir-ui import resolves through the link the shell keeps at
<plugin>/noir-ui, and NoirUi icons resolve through the shell's copy.
"""

import re
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "ai-usage"
SHELL_ICONS = (Path(__file__).resolve().parents[2] / "noir-shell" / "vendor"
               / "noir-ui" / "icons")


def is_shell_noir_ui(target):
    """The host-kept noir-ui link; every other import must stay inside."""
    parts = [part for part in target.split("/") if part not in ("", ".")]
    return parts[:1] == ["noir-ui"]
IMPORT_RE = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
ICON_NAME_RE = re.compile(r'iconName:\s*"([^"]+)"')
PROVIDER_ICON_RE = re.compile(r'icon:\s*"([^"]+)"')


class AiUsagePackagingTest(unittest.TestCase):
    def test_no_qml_import_escapes_plugin_dir(self):
        offenders = []
        for path in sorted(PLUGIN.rglob("*.qml")):
            for target in IMPORT_RE.findall(path.read_text()):
                if is_shell_noir_ui(target):
                    continue
                if target.startswith(".") and not (
                    path.parent / target
                ).resolve().is_relative_to(PLUGIN):
                    offenders.append(f"{path.name}: {target}")
        self.assertEqual(offenders, [])

    def test_every_used_icon_resolves(self):
        used = set(ICON_NAME_RE.findall((PLUGIN / "UsagePanel.qml").read_text()))
        used |= set(ICON_NAME_RE.findall((PLUGIN / "ProviderTabs.qml").read_text()))
        used |= set(PROVIDER_ICON_RE.findall((PLUGIN / "lib" / "usage.js").read_text()))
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
