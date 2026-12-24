pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "./noir-ui/qml" as NoirUi
import "./lib/scratchpad.js" as Scratchpad

// One scratchpad app icon, shared by the bar row and documented for the
// panel rows: the desktop-entry icon first, then PWA and id fallbacks.
Item {
  id: root

  required property string appId
  required property string title
  required property string entryName
  required property color fallbackTint

  property int iconSize: 18

  readonly property var entry: root.appId !== ""
    ? DesktopEntries.heuristicLookup(root.appId)
    : null
  readonly property var iconCandidates: {
    const list = Scratchpad.appIconCandidates(
      root.appId,
      root.title,
      root.entryName,
      Quickshell.env("HOME")
    );
    if (root.entry && typeof root.entry.icon === "string" && root.entry.icon !== "" &&
        list.indexOf(root.entry.icon) === -1) {
      list.push(root.entry.icon);
    }
    return list;
  }
  property int iconCandidateIndex: 0
  onIconCandidatesChanged: iconCandidateIndex = 0
  readonly property string iconSource: {
    if (iconCandidateIndex >= iconCandidates.length) {
      return "";
    }
    const candidate = iconCandidates[iconCandidateIndex];
    if (candidate.indexOf("/") !== -1) {
      return candidate.indexOf("file://") === 0 ? candidate : "file://" + candidate;
    }
    return Quickshell.iconPath(candidate, true);
  }

  width: root.iconSize
  height: root.iconSize

  Image {
    visible: root.iconSource !== ""
    anchors.fill: parent
    source: root.iconSource
    sourceSize.width: root.iconSize
    sourceSize.height: root.iconSize
    asynchronous: true
    onStatusChanged: {
      if (status === Image.Error &&
          root.iconCandidateIndex < root.iconCandidates.length) {
        root.iconCandidateIndex++;
      }
    }
  }

  NoirUi.Icon {
    visible: root.iconSource === ""
    anchors.fill: parent
    name: "app-window"
    tint: root.fallbackTint
  }
}
