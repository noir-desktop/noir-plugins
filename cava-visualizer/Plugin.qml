import QtQuick
import QtQuick.Shapes
import Quickshell

// Cava spectrum as a desktop widget card. The shell owns the single Cava
// process and feeds its 24-band frame through `spectrum`; this plugin
// never spawns capture itself. Bars and the line both come from Theme
// tokens only. Without a frame the card idles: flat low bars or a flat
// line with a "Nothing playing" caption.
Scope {
  id: root

  required property string pluginVersion
  required property var theme
  required property string configDir
  required property var settings

  readonly property bool wantsSpectrum: true
  readonly property int widgetWidth: 336
  readonly property int widgetHeight: 154

  property var spectrum: []

  readonly property bool live: root.spectrum !== null
    && root.spectrum !== undefined && root.spectrum.length === 24
  readonly property string shape: root.settings && root.settings.shape === "line" ? "line" : "bars"
  readonly property string colorName: root.settings
    && (root.settings.color === "secondary" || root.settings.color === "foreground")
    ? root.settings.color : "accent"
  readonly property color barColor: root.colorName === "secondary" ? theme.secondary
    : root.colorName === "foreground" ? theme.foreground : theme.primary

  function bandAt(index: int): real {
    if (!root.live) {
      return 0;
    }
    const value = root.spectrum[index];
    return typeof value === "number" && isFinite(value) ? value : 0;
  }

  function linePath(): string {
    var points = "";
    for (let i = 0; i < 24; i++) {
      const x = (i * 304 / 23).toFixed(1);
      const y = root.live ? (70 - bandAt(i) * 66).toFixed(1) : "68";
      points += (i === 0 ? "M" : "L") + x + "," + y;
    }
    return points;
  }

  property Component widgetComponent: Item {
    width: 304

    Column {
      width: parent.width
      spacing: 5

      Item {
        width: parent.width
        height: 72

        Row {
          visible: root.shape === "bars"
          anchors.bottom: parent.bottom
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: 4

          Repeater {
            model: 24

            Rectangle {
              required property int index

              readonly property real band: bandAt(index)
              width: 8
              height: root.live ? Math.max(4, Math.round(band * 72)) : 4
              radius: 2
              color: root.barColor
              opacity: root.live ? 1 : 0.4
            }
          }
        }

        Shape {
          visible: root.shape === "line"
          width: parent.width
          height: parent.height

          ShapePath {
            strokeColor: root.barColor
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
              path: linePath()
            }
          }
        }
      }

      Text {
        width: parent.width
        color: theme.mutedForeground
        font.family: "Inter"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Nothing playing")
        visible: !root.live
      }
    }
  }
}
