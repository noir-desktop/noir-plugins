import QtQuick
import QtQuick.Layouts

// One usage window card: title, percent, progress track with a pace marker
// and the caption. Every text comes from lib/usage.js through properties.
Rectangle {
  id: root
  required property var theme

  property string cardTitle: ""
  property real percent: 0
  property string status: "ok"
  property real elapsed: -1
  property string caption: ""
  property bool showMarker: true
  property bool captionMono: false
  property int order: 0

  readonly property color statusColor: root.status === "critical"
    ? root.theme.destructive
    : root.status === "ahead" ? root.theme.warning : root.theme.primary
  readonly property real clamped: Math.min(100, Math.max(0, root.percent))
  Layout.fillWidth: true
  implicitHeight: cardColumn.implicitHeight + 28
  radius: 12
  color: root.theme.elevated
  border.width: 1
  border.color: root.theme.border

  Accessible.role: Accessible.StaticText

  ColumnLayout {
    id: cardColumn

    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.leftMargin: 16
    anchors.rightMargin: 16
    anchors.topMargin: 14
    anchors.bottomMargin: 14
    spacing: 8

    RowLayout {
      Layout.fillWidth: true
      spacing: 8

      Text {
        Layout.fillWidth: true
        color: root.theme.foreground
        font.family: "Inter"
        font.pixelSize: 13
        font.weight: Font.Medium
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: root.cardTitle
      }

      Text {
        id: percentText

        color: root.statusColor
        font.family: "JetBrains Mono"
        font.pixelSize: 14
        font.weight: Font.DemiBold
        text: Math.round(root.percent) + "%"
      }
    }

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: 6
      radius: 3
      color: root.theme.border

      Rectangle {
        width: root.clamped / 100 * parent.width
        height: 6
        radius: 3
        color: root.statusColor

      }
    }

    Rectangle {
      visible: root.showMarker && root.elapsed >= 0
      Layout.fillWidth: true
      implicitHeight: 3
      radius: 1.5
      color: "transparent"

      Rectangle {
        width: Math.min(100, Math.max(0, root.elapsed)) / 100 * parent.width
        height: 3
        radius: 1.5
        color: Qt.alpha(root.theme.mutedForeground, 0.6)

      }
    }

    Text {
      visible: root.caption !== ""
      Layout.fillWidth: true
      color: root.theme.mutedForeground
      font.family: root.captionMono ? "JetBrains Mono" : "Inter"
      font.pixelSize: 12
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: root.caption
    }
  }
}
