pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import "./noir-ui/qml" as NoirUi
import "./lib/scratchpad.js" as Scratchpad

ColumnLayout {
  id: root

  required property var service
  required property var theme
  property bool panelOpen: true
  signal closeRequested()
  spacing: 12

  Text {
    Layout.fillWidth: true
    visible: !root.service.available && root.service.streamStarted === false
    text: qsTr("Reading scratchpads...")
    textFormat: Text.PlainText
    color: root.theme.mutedForeground
  }

  Text {
    Layout.fillWidth: true
    visible: !root.service.available && root.service.streamStarted
    text: qsTr("Umbriel is not running")
    textFormat: Text.PlainText
    color: root.theme.destructive
  }

  Text {
    Layout.fillWidth: true
    visible: root.service.available && root.service.scratchpads.length === 0
    text: qsTr("No scratchpad windows")
    textFormat: Text.PlainText
    color: root.theme.mutedForeground
  }

  Repeater {
    id: rows
    model: root.service.available ? root.service.scratchpads : []

    Controls.AbstractButton {
      id: row

      required property var modelData
      readonly property var appId: modelData.windows.length > 0
        ? modelData.windows[0].appId
        : ""
      readonly property var entry: appId !== ""
        ? DesktopEntries.heuristicLookup(appId)
        : null
      readonly property var iconCandidates: {
        const list = Scratchpad.appIconCandidates(
          appId,
          modelData.title,
          modelData.name,
          Quickshell.env("HOME")
        );
        if (entry && typeof entry.icon === "string" && entry.icon !== "" &&
            list.indexOf(entry.icon) === -1) {
          list.push(entry.icon);
        }
        return list;
      }
      property int iconCandidateIndex: 0
      onIconCandidatesChanged: iconCandidateIndex = 0
      readonly property string iconSource: {
        if (iconCandidateIndex >= iconCandidates.length) return "";
        const candidate = iconCandidates[iconCandidateIndex];
        if (candidate.indexOf("/") !== -1) {
          return candidate.indexOf("file://") === 0 ? candidate : "file://" + candidate;
        }
        return Quickshell.iconPath(candidate, true);
      }

      Layout.fillWidth: true
      implicitHeight: 52
      focusPolicy: Qt.StrongFocus
      Accessible.name: modelData.name + ", " + (modelData.visible ? qsTr("Visible") : qsTr("Hidden"))
      Accessible.role: Accessible.Button
      Keys.onReturnPressed: row.clicked()
      Keys.onEnterPressed: row.clicked()
      Keys.onEscapePressed: {
        root.panelOpen = false;
        root.closeRequested();
      }
      Keys.onUpPressed: rows.itemAt(Math.max(0, index - 1))?.forceActiveFocus(Qt.TabFocusReason)
      Keys.onDownPressed: rows.itemAt(Math.min(rows.count - 1, index + 1))?.forceActiveFocus(Qt.TabFocusReason)

      onClicked: {
        if (root.service.activateScratchpad(modelData)) {
          root.panelOpen = false;
          root.closeRequested();
        }
      }

      HoverHandler { cursorShape: Qt.PointingHandCursor }

      contentItem: RowLayout {
        spacing: 10

        Image {
          visible: row.iconSource !== ""
          Layout.preferredWidth: 24
          Layout.preferredHeight: 24
          source: row.iconSource
          sourceSize.width: 24
          sourceSize.height: 24
          asynchronous: true
          onStatusChanged: {
            if (status === Image.Error &&
                row.iconCandidateIndex < row.iconCandidates.length) {
              row.iconCandidateIndex++;
            }
          }
        }

        NoirUi.Icon {
          visible: row.iconSource === ""
          Layout.preferredWidth: 24
          Layout.preferredHeight: 24
          name: "app-window"
          tint: root.theme.mutedForeground
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 1

          Text {
            Layout.fillWidth: true
            text: row.modelData.name
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 14
            font.weight: Font.DemiBold
          }

          Text {
            Layout.fillWidth: true
            text: Scratchpad.rowSubtitle(row.modelData)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: root.theme.mutedForeground
            font.family: "Inter"
            font.pixelSize: 12
          }
        }

        Rectangle {
          visible: row.modelData.visible
          Layout.preferredWidth: 8
          Layout.preferredHeight: 8
          radius: 4
          color: root.theme.primary
          Accessible.name: qsTr("Visible")
        }

        NoirUi.Icon {
          visible: !row.modelData.visible
          Layout.preferredWidth: 16
          Layout.preferredHeight: 16
          name: "eye-off"
          tint: root.theme.mutedForeground
        }
      }

      background: Rectangle {
        radius: 8
        color: row.hovered ? root.theme.elevated : "transparent"
        border.width: row.visualFocus ? 2 : 0
        border.color: root.theme.primary
      }
    }
  }
}
