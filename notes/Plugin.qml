pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Notes service: owns the snapshot, one worker Process at a time and a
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
    // Full body of the note open in the editor (list rows carry previews).
    property var openNote: null
    property string error: ""
    property string requestText: ""
    property bool processStarted: false
    property var pending: []
    property bool refreshPending: false
    // Set by the card or panel body while a text field has focus; the
    // host raises the card window to the Top layer then (see README).
    property bool widgetTyping: false
    readonly property bool busy: worker.running
    readonly property int notesCount: snapshot?.count ?? 0
    readonly property var notebooks: snapshot?.notebooks ?? []
    readonly property string barIcon: "file-text"
    readonly property string barText: ""
    readonly property string barDescription: qsTr("Notes: %1 notes").arg(root.notesCount)
    readonly property int panelWidth: 344
    readonly property bool panelShowsHeader: true
    property Component panelComponent: NotesBody {
        service: root
        theme: root.theme
    }

    readonly property int widgetWidth: 344
    readonly property int widgetHeight: 320
    readonly property bool widgetInteractive: true
    readonly property bool widgetKeyboard: true
    property Component widgetComponent: NotesBody {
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
                if (response.note && typeof response.note === "object") {
                    root.openNote = response.note;
                } else {
                    if (typeof response.count !== "number" || !Array.isArray(response.notes)) {
                        throw new Error("Invalid response");
                    }
                    root.snapshot = response;
                }
            } catch (_) {
                root.error = qsTr("Could not reach the store.");
            }
            root.nextQueued();
        }
    }

    Component.onCompleted: refresh()
}
