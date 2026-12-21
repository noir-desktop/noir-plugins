pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/usage.js" as UsageLogic
import "noir-ui/qml" as NoirUi

RowLayout {
  id: root
  required property var theme

  required property var providers
  required property string current
  // Compact mode squeezes the tabs into a narrow widget card: smaller type
  // and icon, same 36 px height. The panel keeps the default false.
  property bool compact: false
  signal picked(string provider)

  spacing: 4
  uniformCellSizes: true
  Accessible.role: Accessible.PageTabList
  Accessible.name: qsTr("AI usage providers")

  function moveFocus(step: int): void {
    let focused = current;
    for (let i = 0; i < buttons.count; i++) {
      if (buttons.itemAt(i)?.activeFocus) {
        focused = providers[i];
        break;
      }
    }
    const next = UsageLogic.nextProvider(providers, focused, step);
    buttons.itemAt(providers.indexOf(next))?.forceActiveFocus(Qt.TabFocusReason);
  }

  Repeater {
    id: buttons

    model: root.providers

    Controls.AbstractButton {
      id: tab

      required property string modelData
      readonly property bool selected: modelData === root.current
      readonly property color tint: selected ? root.theme.background : root.theme.mutedForeground

      Layout.fillWidth: true
      Layout.minimumWidth: 24
      implicitHeight: 36
      hoverEnabled: true
      focusPolicy: Qt.StrongFocus
      text: UsageLogic.providerShort(modelData)
      Accessible.role: Accessible.PageTab
      Accessible.name: text
      Accessible.selected: selected

      onClicked: root.picked(modelData)
      Keys.onReturnPressed: clicked()
      Keys.onEnterPressed: clicked()

      HoverHandler {
        cursorShape: Qt.PointingHandCursor
      }

      contentItem: Item {
        implicitWidth: labelRow.implicitWidth

        RowLayout {
          id: labelRow

          anchors.centerIn: parent
          spacing: root.compact ? 6 : 8

          NoirUi.Icon {
            Layout.preferredWidth: root.compact ? 14 : 16
            Layout.preferredHeight: root.compact ? 14 : 16
            name: UsageLogic.providerIcon(tab.modelData)
            tint: tab.tint
          }

          Text {
            text: tab.text
            color: tab.tint
            font.family: "Inter"
            font.pixelSize: root.compact ? 12 : 13
            font.weight: Font.Medium
          }
        }
      }

      background: Rectangle {
        radius: 8
        color: tab.selected ? root.theme.primary : tab.hovered ? root.theme.elevated : "transparent"
        border.width: tab.visualFocus ? 2 : 0
        border.color: tab.selected ? root.theme.foreground : root.theme.primary
      }
    }
  }
}
