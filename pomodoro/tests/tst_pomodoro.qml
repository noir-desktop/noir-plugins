import QtQuick
import QtTest
import ".." as Pom

Item {
    width: 380
    height: 440
    QtObject {
        id: mock
        property string mode: "focus"
        property bool busy: false
        property bool running: false
        property real progress: 1
        property real total: 1500000
        property real remaining: 1500000
        property string countdown: "25:00"
        property string error: ""
        property var snapshot: ({
                title: "Focus",
                completed: 0,
                sessions: 4
            })
        property string action: ""
        function invoke(value) {
            action = value;
        }
    }
    Pom.PomodoroPanel {
        id: panel
        anchors.fill: parent
        service: mock
        theme: ({
                primary: "#F5A623",
                onPrimary: "#0B0B0C",
                mutedForeground: "#A1A1AA",
                foreground: "#F4F4F5",
                elevated: "#18181B",
                border: "#222226",
                outline: "#64646B",
                surface: "#121214",
                destructive: "#FFB7B0"
            })
    }
    TestCase {
        name: "PomodoroKeyboard"
        when: windowShown
        function test_selectAndToggle() {
            const mode = findChild(panel, "mode-short");
            verify(mode !== null);
            mode.forceActiveFocus();
            verify(mode.activeFocus);
            keyClick(Qt.Key_Return);
            compare(mock.action, "short");
            const toggle = findChild(panel, "toggleTimer");
            verify(toggle !== null);
            toggle.forceActiveFocus();
            keyClick(Qt.Key_Space);
            compare(mock.action, "start");
        }
    }
}
