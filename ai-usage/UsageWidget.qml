pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "lib/usage.js" as UsageLogic

// Compact AI usage card: provider tabs plus the selected provider's
// windows. A tab click selects the provider for the card, the bar item
// and the panel at once through service.selectProvider.
ColumnLayout {
  id: root

  required property var service
  required property var theme

  spacing: 8

  readonly property var model: UsageLogic.widgetModel({
    providers: service.providers,
    enabledIds: service.enabledProviders,
    current: service.barProvider
  }, service.nowMs)

  ProviderTabs {
    Layout.fillWidth: true
    compact: true
    theme: root.theme
    providers: service.enabledProviders
    current: service.barProvider
    onPicked: id => service.selectProvider(id)
  }

  // Every row owns a fixed 40 px slot so the card height always matches its
  // content: tabs 36 + gap 8 + 40 per row inside 16 px card padding.
  Text {
    visible: root.model.text !== ""
    Layout.fillWidth: true
    Layout.preferredHeight: 40
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    color: root.theme.mutedForeground
    opacity: 0.6
    font.family: "Inter"
    font.pixelSize: 13
    text: root.model.text
  }

  Repeater {
    model: root.model.rows

    Item {
      required property var modelData

      Layout.fillWidth: true
      Layout.preferredHeight: 40
      opacity: modelData.dim ? 0.6 : 1

      readonly property color rowColor: modelData.dim ? root.theme.mutedForeground
        : modelData.status === "critical" ? root.theme.destructive
        : modelData.status === "ahead" ? root.theme.warning : root.theme.primary

      ColumnLayout {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: 8

        RowLayout {
          Layout.fillWidth: true
          spacing: 8

          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            color: modelData.dim ? root.theme.mutedForeground : root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 13
            elide: Text.ElideRight
            text: modelData.title
          }

          Text {
            textFormat: Text.PlainText
            color: rowColor
            font.family: "JetBrains Mono"
            font.pixelSize: 13
            font.weight: Font.DemiBold
            text: modelData.percentText
          }
        }

        Rectangle {
          Layout.fillWidth: true
          implicitHeight: 4
          radius: 2
          color: root.theme.border

          Rectangle {
            width: Math.min(100, Math.max(0, modelData.percent)) / 100 * parent.width
            height: 4
            radius: 2
            color: rowColor
          }
        }
      }
    }
  }
}
