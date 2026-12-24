"""umbriel-scratchpad install-layout guard.

The noir-ui import resolves through the link the shell keeps at
<plugin>/noir-ui, and NoirUi icons resolve through the shell's copy.
"""

import re
import unittest
from pathlib import Path


PLUGIN = Path(__file__).resolve().parents[1] / "umbriel-scratchpad"
SHELL_ICONS = (Path(__file__).resolve().parents[2] / "noir-shell" / "vendor"
               / "noir-ui" / "icons")


def is_shell_noir_ui(target):
    """The host-kept noir-ui link; every other import must stay inside."""
    parts = [part for part in target.split("/") if part not in ("", ".")]
    return parts[:1] == ["noir-ui"]
IMPORT_RE = re.compile(r'^\s*import\s+"([^"]+)"', re.MULTILINE)
ICON_NAME_RE = re.compile(r'name:\s*"([^"]+)"')


class UmbrielScratchpadPackagingTest(unittest.TestCase):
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

    def test_plugin_icons_resolve(self):
        used = set()
        for path in (
            PLUGIN / "Plugin.qml",
            PLUGIN / "ScratchpadPanel.qml",
            PLUGIN / "ScratchpadBar.qml",
            PLUGIN / "ScratchpadAppIcon.qml",
        ):
            used |= set(ICON_NAME_RE.findall(path.read_text()))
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
