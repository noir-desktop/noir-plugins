pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls

// Per-app bar icons, mirroring the system tray: every scratchpad that
// holds windows sits in the bar, a click shows it and another click
// hides it. Right-click opens the panel with names and titles.
Item {
  id: root

  required property var service
  required property var theme
  property bool vertical: false
  property bool suppressTooltips: false
  // The icon under the pointer; the host shows its tooltip for it.
  property Item hoveredCell: null
  signal requestPanel()

  readonly property bool expanded: root.service.available
    && root.service.scratchpads.length > 0

  implicitWidth: root.expanded && !root.vertical ? barRow.implicitWidth : 28
  implicitHeight: root.expanded && root.vertical ? barRow.implicitHeight : 28

  // One row on a horizontal bar, one column on a vertical bar (like the tray).
  Grid {
    id: barRow

    visible: root.expanded
    anchors.centerIn: parent
    spacing: 2
    flow: root.vertical ? Grid.TopToBottom : Grid.LeftToRight
    rows: root.vertical ? Math.max(1, cells.count) : 1
    columns: root.vertical ? 1 : Math.max(1, cells.count)

    Repeater {
      id: cells

      model: root.service.available ? root.service.scratchpads : []

      Controls.AbstractButton {
        id: cell

        required property var modelData
        required property int index

        readonly property string appId: modelData.windows.length > 0
          ? modelData.windows[0].appId
          : ""

        // Tooltip rows for this icon only; the host reads them on hover.
        readonly property var tooltipRows: [{
          label: modelData.name,
          value: modelData.visible ? qsTr("Visible") : qsTr("Hidden")
        }]

        width: 28
        height: 28
        focusPolicy: Qt.StrongFocus
                Accessible.name: modelData.name + ", " + (modelData.visible ? qsTr("Visible") : qsTr("Hidden"))
        Accessible.role: Accessible.Button
        Accessible.description: qsTr("Toggle scratchpad")
        Keys.onReturnPressed: cell.clicked()
        Keys.onEnterPressed: cell.clicked()
        Keys.onMenuPressed: root.requestPanel()
        Keys.onLeftPressed: cells.itemAt(Math.max(0, index - 1))?.forceActiveFocus(Qt.TabFocusReason)
        Keys.onRightPressed: cells.itemAt(Math.min(cells.count - 1, index + 1))?.forceActiveFocus(Qt.TabFocusReason)

        onHoveredChanged: {
          if (cell.hovered) {
            root.hoveredCell = cell;
          } else if (root.hoveredCell === cell) {
            root.hoveredCell = null;
          }
        }

        onClicked: {
          root.hoveredCell = null;
          root.service.activateScratchpad(modelData);
        }

        TapHandler {
          acceptedButtons: Qt.RightButton
          onTapped: root.requestPanel()
        }

        HoverHandler {
          cursorShape: Qt.PointingHandCursor
        }

        contentItem: Item {
          ScratchpadAppIcon {
            anchors.centerIn: parent
            appId: cell.appId
            title: cell.modelData.title
            entryName: cell.modelData.name
            fallbackTint: root.theme.mutedForeground
          }

          Rectangle {
            visible: cell.modelData.visible
            width: 6
            height: 6
            radius: 3
            color: root.theme.primary
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
          }
        }

        background: Rectangle {
          radius: 14
          color: cell.hovered ? root.theme.border : "transparent"
          border.width: cell.visualFocus ? 2 : 0
          border.color: root.theme.primary
        }
      }
    }
  }

  // Single dimmed button while the stream is down or the list is empty: it opens the panel instead of toggling.
  Controls.AbstractButton {
    id: fallback

    visible: !root.expanded
    anchors.centerIn: parent
    width: 28
    height: 28
    focusPolicy: Qt.StrongFocus
    Accessible.name: root.service.barDescription
    Accessible.role: Accessible.Button
    Accessible.description: qsTr("Open scratchpads panel")
    Keys.onReturnPressed: fallback.clicked()
    Keys.onEnterPressed: fallback.clicked()

    onHoveredChanged: {
      if (fallback.hovered) {
        root.hoveredCell = fallback;
      } else if (root.hoveredCell === fallback) {
        root.hoveredCell = null;
      }
    }

    onClicked: {
      root.hoveredCell = null;
      root.requestPanel();
    }

    HoverHandler {
      cursorShape: Qt.PointingHandCursor
    }

    contentItem: Item {
      ScratchpadAppIcon {
        anchors.centerIn: parent
        appId: ""
        title: ""
        entryName: ""
        fallbackTint: root.theme.mutedForeground
      }
    }

    background: Rectangle {
      radius: 14
      color: fallback.hovered ? root.theme.border : "transparent"
      border.width: fallback.visualFocus ? 2 : 0
      border.color: root.theme.primary
    }
  }
}
