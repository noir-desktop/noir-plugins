pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    required property string pluginVersion
    required property var theme
    required property string configDir
    required property var settings

    property var snapshot: null
    property double nowMs: Date.now()
    property double lastRefresh: 0
    property string error: ""
    property string requestText: ""
    property bool processStarted: false
    readonly property bool busy: worker.running
    readonly property string mode: snapshot?.mode ?? "focus"
    readonly property bool modeLocked: snapshot?.modeLocked ?? true
    readonly property bool running: (snapshot?.deadlineMs ?? 0) > 0
    readonly property real total: snapshot?.durationMs ?? 0
    readonly property real remaining: Math.max(0, running ? snapshot.deadlineMs - nowMs : snapshot?.remainingMs ?? 0)
    readonly property real progress: total > 0 ? Math.min(1, remaining / total) : 0
    readonly property string countdown: {
        const seconds = Math.ceil(remaining / 1000);
        return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
    }
    readonly property string barText: total > 0 ? countdown : ""
    readonly property color barColor: running ? theme.primary : theme.mutedForeground
    readonly property real barProgress: total > 0 ? progress : -1
    readonly property string barDescription: snapshot ? snapshot.title + " · " + snapshot.detail : qsTr("Pomodoro")
    readonly property int panelWidth: 348
    property Component panelComponent: PomodoroPanel {
        service: root
        theme: root.theme
    }

    readonly property int widgetWidth: 272
    readonly property int widgetHeight: 260
    readonly property bool widgetInteractive: true
    property Component widgetComponent: Item {
        id: widgetRoot

        readonly property int controlsHeight: controls.implicitHeight
        readonly property int availableFace: Math.max(96, Math.min(width, height - controlsHeight - 12))

        CountdownFace {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(0, (widgetRoot.height - widgetRoot.controlsHeight - 12 - diameter) / 2)
            diameter: widgetRoot.availableFace
            service: root
            theme: root.theme
        }

        PomodoroControls {
            id: controls
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            service: root
            theme: root.theme
        }
    }

    function cycle(step: int): void {
        invoke("toggle");
    }

    function invoke(action: string, text = ""): void {
        if (busy)
            return;
        error = "";
        requestText = JSON.stringify({
            apiVersion: 1,
            action: action,
            settings: settings,
            text: text
        });
        lastRefresh = Date.now();
        processStarted = false;
        worker.running = true;
    }

    function tick(): void {
        nowMs = Date.now();
        if (!busy && (nowMs - lastRefresh >= 30000 || (running && remaining === 0 && nowMs - lastRefresh >= 1000))) {
            invoke("refresh");
        }
    }

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: root.tick()
    }

    Timer {
        id: timeout
        interval: 5000
        onTriggered: worker.signal(9)
    }

    Process {
        id: worker
        command: [decodeURIComponent(Qt.resolvedUrl("run").toString().replace(/^file:\/\//, ""))]
        stdinEnabled: true
        stdout: StdioCollector {
            id: output
        }
        onStarted: {
            root.processStarted = true;
            timeout.restart();
            write(root.requestText + "\n");
            stdinEnabled = false;
        }
        onRunningChanged: {
            if (!running) {
                stdinEnabled = true;
                if (!root.processStarted)
                    root.error = qsTr("Unable to start the timer service.");
            }
        }
        onExited: code => {
            timeout.stop();
            if (code !== 0) {
                root.error = qsTr("Unable to update timer. Check the duration and try again.");
                return;
            }
            try {
                const response = JSON.parse(output.text);
                if (typeof response.mode !== "string")
                    throw new Error("Invalid response");
                root.snapshot = response;
                root.nowMs = Date.now();
            } catch (_) {
                root.error = qsTr("Unable to read the timer.");
            }
        }
    }

    Component.onCompleted: invoke("refresh")
}
