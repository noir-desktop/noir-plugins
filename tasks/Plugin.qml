pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Tasks service: owns the snapshot, one worker Process at a time and a
// small serial queue. A request while busy waits; only the latest
// refresh is kept. Action responses already carry the full snapshot,
// so the view is fresh after every action without a follow-up refresh.
Scope {
    id: root

    required property string pluginVersion
    required property var theme
    required property string configDir
    required property var settings

    property var snapshot: null
    property string error: ""
    property string requestText: ""
    property bool processStarted: false
    property var pending: []
    property bool refreshPending: false
    // Set by the card or panel body while a text field has focus; the
    // host raises the card window to the Top layer then (see README).
    property bool widgetTyping: false
    readonly property bool busy: worker.running
    readonly property int openCount: snapshot?.open ?? 0
    readonly property int doneCount: snapshot?.done ?? 0
    readonly property var lists: snapshot?.lists ?? []
    readonly property string barIcon: "check"
    readonly property string barText: root.openCount > 0 ? String(root.openCount) : ""
    readonly property string barDescription: qsTr("Tasks: %1 open").arg(root.openCount)
    readonly property int panelWidth: 344
    readonly property bool panelShowsHeader: true
    property Component panelComponent: TasksBody {
        service: root
        theme: root.theme
    }

    readonly property int widgetWidth: 344
    readonly property int widgetHeight: 420
    readonly property bool widgetInteractive: true
    readonly property bool widgetKeyboard: true
    property Component widgetComponent: TasksBody {
        service: root
        theme: root.theme
        onVisibleChanged: {
            if (visible && !panelOpen) {
                root.refresh();
            }
        }
    }

    function invoke(action: string, fields = {}): void {
        if (busy) {
            if (action === "refresh") {
                refreshPending = true;
                return;
            }
            pending.push({ action: action, fields: fields });
            return;
        }
        const request = {
            apiVersion: 1,
            action: action,
            settings: settings
        };
        for (const key in fields) {
            request[key] = fields[key];
        }
        error = "";
        requestText = JSON.stringify(request);
        processStarted = false;
        worker.running = true;
    }

    function refresh(): void {
        invoke("refresh");
    }

    function nextQueued(): void {
        if (pending.length > 0) {
            const queued = pending.shift();
            invoke(queued.action, queued.fields);
        } else if (refreshPending) {
            refreshPending = false;
            invoke("refresh");
        }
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
                if (!root.processStarted) {
                    root.error = qsTr("Could not reach the store.");
                    root.nextQueued();
                }
            }
        }
        onExited: code => {
            timeout.stop();
            if (code !== 0) {
                root.error = qsTr("Could not reach the store.");
                root.nextQueued();
                return;
            }
            try {
                const response = JSON.parse(output.text);
                if (!Array.isArray(response.lists) || !Array.isArray(response.tasks)) {
                    throw new Error("Invalid response");
                }
                root.snapshot = response;
            } catch (_) {
                root.error = qsTr("Could not reach the store.");
            }
            root.nextQueued();
        }
    }

    Component.onCompleted: refresh()
}
