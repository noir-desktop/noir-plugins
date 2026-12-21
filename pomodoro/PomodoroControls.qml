pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property var service
    required property var theme
    objectName: "sessionControls"
    spacing: 8
    PomodoroButton {
        theme: root.theme
        objectName: "resetTimer"
        text: qsTr("Reset")
        enabled: !root.service.busy && root.service.total > 0
        onClicked: root.service.invoke("reset")
    }
    PomodoroButton {
        theme: root.theme
        objectName: "toggleTimer"
        Layout.preferredWidth: 90
        text: root.service.running ? qsTr("Pause") : root.service.modeLocked ? qsTr("Resume") : qsTr("Start")
        emphasized: true
        enabled: !root.service.busy && root.service.remaining > 0
        onClicked: root.service.invoke(root.service.running ? "pause" : "start")
    }
    PomodoroButton {
        theme: root.theme
        objectName: "skipTimer"
        text: root.service.mode === "timer" ? qsTr("+1 min") : qsTr("Skip")
        enabled: !root.service.busy && root.service.total > 0
        onClicked: root.service.invoke(root.service.mode === "timer" ? "add-minute" : "skip")
    }
}
