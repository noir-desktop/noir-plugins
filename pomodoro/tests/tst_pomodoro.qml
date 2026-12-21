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
        property bool modeLocked: false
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
        function test_tabsLockedUntilStopped() {
            const tabs = ["focus", "short", "long", "timer"];
            mock.modeLocked = true;
            mock.running = true;
            for (const mode of tabs)
                verify(!findChild(panel, "mode-" + mode).enabled);
            mock.running = false;
            for (const mode of tabs)
                verify(!findChild(panel, "mode-" + mode).enabled);
            mock.modeLocked = false;
            for (const mode of tabs)
                verify(findChild(panel, "mode-" + mode).enabled);
        }

        function test_sessionControls() {
            const controls = findChild(panel, "sessionControls");
            verify(controls !== null);
            const reset = findChild(controls, "resetTimer");
            const toggle = findChild(controls, "toggleTimer");
            const skip = findChild(controls, "skipTimer");
            verify(reset !== null);
            verify(toggle !== null);
            verify(skip !== null);
            mock.mode = "focus";
            mock.running = true;
            reset.clicked();
            compare(mock.action, "reset");
            toggle.clicked();
            compare(mock.action, "pause");
            skip.clicked();
            compare(mock.action, "skip");
            mock.mode = "timer";
            compare(skip.text, "+1 min");
            skip.clicked();
            compare(mock.action, "add-minute");
            mock.mode = "focus";
            mock.running = false;
        }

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
