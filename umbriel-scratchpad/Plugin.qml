pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "./noir-ui/qml" as NoirUi
import "./lib/scratchpad.js" as Scratchpad

Scope {
  id: root

  required property string pluginVersion
  required property var theme
  required property string configDir
  property var settings: ({})

  property var windows: []
  property var scratchpads: []
  property bool available: false
  property bool streamStarted: false
  property bool outageLogged: false
  property bool processRequested: false

  readonly property bool expandInBar: Scratchpad.shouldExpandBar(root.settings)

  Component {
    id: expandedBarComponent

    ScratchpadBar {
      service: root
      theme: root.theme
    }
  }
  readonly property Component barComponent: root.expandInBar ? expandedBarComponent : null

  readonly property string barText: root.available
    ? Scratchpad.barText(root.scratchpads)
    : ""
  readonly property color barColor: root.scratchpads.some(entry => entry.visible)
    ? theme.primary
    : theme.mutedForeground
  readonly property real barOpacity: root.available && root.scratchpads.length > 0 ? 1 : 0.6
  readonly property string barDescription: Scratchpad.describe(root.scratchpads, root.available)
  readonly property var tooltipRows: Scratchpad.tooltipRows(root.scratchpads)
  readonly property int panelWidth: 320
  property Component panelComponent: ScratchpadPanel {
    service: root
    theme: root.theme
  }

  function toggleScratchpad(name: string): void {
    if (!Scratchpad.isValidName(name)) {
      return;
    }
    Quickshell.execDetached(["umbriel", "msg", "scratchpad-toggle", name]);
  }

  function activateScratchpad(entry: var): bool {
    const action = Scratchpad.activateCommand(entry);
    if (!action) {
      return false;
    }
    Quickshell.execDetached(action.command);
    return action.shouldClose;
  }

  function startStream(): void {
    if (streamProcess.running) {
      return;
    }
    root.available = false;
    root.scratchpads = [];
    root.processRequested = true;
    streamProcess.running = true;
  }

  function handleOutage(): void {
    root.processRequested = false;
    root.available = false;
    root.windows = [];
    root.scratchpads = [];
    if (!root.outageLogged) {
      console.log("umbriel-scratchpad: stream ended");
      root.outageLogged = true;
    }
    root.retryTimer.restart();
  }

  Process {
    id: streamProcess

    command: ["umbriel", "subscribe", "windows"]
    running: false

    stdout: SplitParser {
      onRead: line => {
        const parsed = Scratchpad.parseSnapshot(line);
        if (parsed === null) {
          return;
        }
        root.windows = parsed;
        root.scratchpads = Scratchpad.listScratchpads(parsed);
        root.available = true;
        root.streamStarted = true;
        root.outageLogged = false;
      }
    }

    onStarted: {
      root.processRequested = true;
      console.log("umbriel-scratchpad: stream start");
      root.streamStarted = true;
    }

    onRunningChanged: {
      if (!running && root.processRequested) {
        root.handleOutage();
      }
    }
  }

  Timer {
    id: retryTimer

    interval: 5000
    repeat: false
    onTriggered: root.startStream()
  }

  Component.onCompleted: startStream()
  Component.onDestruction: streamProcess.running = false
}
