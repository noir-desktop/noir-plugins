"""Packaging checks for the cava-visualizer widget plugin.

The plugin draws the shell Cava frame; it must stay free of its own
audio capture and of hard-coded colors, so this test reads the manifest
and the QML source without importing them.
"""

import json
import re
import unittest
from pathlib import Path

PLUGIN = Path(__file__).resolve().parents[1] / "cava-visualizer"


def read_manifest():
    with open(PLUGIN / "manifest.json", encoding="utf-8") as handle:
        return json.load(handle)


def read_qml():
    with open(PLUGIN / "Plugin.qml", encoding="utf-8") as handle:
        return handle.read()


class CavaVisualizerTest(unittest.TestCase):
    def test_manifest_required_keys(self):
        manifest = read_manifest()
        self.assertEqual(manifest["apiVersion"], 1)
        self.assertEqual(manifest["id"], "cava-visualizer")
        self.assertEqual(manifest["name"], "Visualizer")
        self.assertEqual(manifest["version"], "0.1.0")
        self.assertEqual(manifest["icon"], "audio-waveform")
        self.assertEqual(manifest["kind"], "qml")

    def test_manifest_widget_surface_only(self):
        manifest = read_manifest()
        self.assertEqual(manifest["surfaces"], ["widgets"])

    def test_manifest_settings_defaults(self):
        manifest = read_manifest()
        fields = {field["key"]: field for field in manifest["settings"]}
        self.assertEqual(set(fields), {"shape", "color"})
        shape, color = fields["shape"], fields["color"]
        self.assertEqual(shape["type"], "enum")
        self.assertEqual(shape["default"], "bars")
        self.assertEqual(
            [option["value"] for option in shape["options"]], ["bars", "line"]
        )
        self.assertEqual(color["type"], "enum")
        self.assertEqual(color["default"], "accent")
        self.assertEqual(
            [option["value"] for option in color["options"]],
            ["accent", "secondary", "foreground"],
        )

    def test_plugin_declares_widget_contract(self):
        qml = read_qml()
        self.assertIn("wantsSpectrum: true", qml)
        self.assertIn("property var spectrum", qml)
        self.assertIn("widgetComponent", qml)
        self.assertIn("widgetWidth", qml)
        self.assertIn("widgetHeight", qml)
        self.assertRegex(qml, r"MODEL_BANDS|BANDS\s*[:=]\s*24|24")

    def test_plugin_has_no_capture_or_hardcoded_color(self):
        qml = read_qml()
        self.assertNotIn("Process", qml)
        self.assertNotRegex(qml, r"#[0-9a-fA-F]{3,8}\b")


if __name__ == "__main__":
    unittest.main()
