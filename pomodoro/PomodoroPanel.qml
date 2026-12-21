pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property var service
    required property var theme
    spacing: 16

    component ActionButton: PomodoroButton {
        theme: root.theme
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40
        radius: 8
        color: root.theme.elevated

        RowLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4
            Repeater {
                model: [
                    {
                        id: "focus",
                        label: qsTr("Focus")
                    },
                    {
                        id: "short",
                        label: qsTr("Short break")
                    },
                    {
                        id: "long",
                        label: qsTr("Long break")
                    },
                    {
                        id: "timer",
                        label: qsTr("Timer")
                    }
                ]
                ActionButton {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    font.pixelSize: 12
                    leftPadding: 4
                    rightPadding: 4
                    objectName: "mode-" + modelData.id
                    text: modelData.label
                    selected: root.service.mode === modelData.id
                    enabled: !root.service.busy
                    Accessible.selected: selected
                    onClicked: root.service.invoke(modelData.id)
                }
            }
        }
    }

    CountdownFace {
        Layout.alignment: Qt.AlignHCenter
        service: root.service
        theme: root.theme
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 8
        ActionButton {
            text: qsTr("Reset")
            enabled: !root.service.busy && root.service.total > 0
            onClicked: root.service.invoke("reset")
        }
        ActionButton {
            objectName: "toggleTimer"
            Layout.preferredWidth: 90
            text: root.service.running ? qsTr("Pause") : root.service.remaining < root.service.total ? qsTr("Resume") : qsTr("Start")
            emphasized: true
            enabled: !root.service.busy && root.service.remaining > 0
            onClicked: root.service.invoke(root.service.running ? "pause" : "start")
        }
        ActionButton {
            text: root.service.mode === "timer" ? qsTr("+1 min") : qsTr("Skip")
            enabled: !root.service.busy && root.service.total > 0
            onClicked: root.service.invoke(root.service.mode === "timer" ? "add-minute" : "skip")
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: root.service.mode !== "timer"
        spacing: 8
        Row {
            spacing: 4
            Repeater {
                model: root.service.snapshot?.sessions ?? 4
                Rectangle {
                    required property int index
                    width: 8
                    height: 8
                    radius: 4
                    color: index < (root.service.snapshot?.completed ?? 0) ? root.theme.primary : root.theme.outline
                }
            }
        }
        Text {
            text: qsTr("%1 / %2 focus sessions").arg(root.service.snapshot?.completed ?? 0).arg(root.service.snapshot?.sessions ?? 4)
            font.family: "Inter"
            font.pixelSize: 12
            color: root.theme.mutedForeground
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.service.mode === "timer"
        spacing: 8
        Controls.TextField {
            id: entry
            Layout.fillWidth: true
            implicitHeight: 36
            placeholderText: qsTr("5m coffee break")
            Accessible.name: qsTr("Timer duration and description")
            font.family: "Inter"
            font.pixelSize: 13
            color: root.theme.foreground
            placeholderTextColor: root.theme.mutedForeground
            maximumLength: 210
            background: Rectangle {
                color: root.theme.surface
                radius: 6
                border.width: entry.activeFocus ? 2 : 1
                border.color: entry.activeFocus ? root.theme.primary : root.theme.outline
            }
            onAccepted: if (!root.service.busy && text.trim() !== "")
                root.service.invoke("set-timer", text)
        }
        ActionButton {
            text: qsTr("Set")
            enabled: !root.service.busy && entry.text.trim() !== ""
            onClicked: root.service.invoke("set-timer", entry.text)
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: root.service.mode === "timer" && root.service.total === 0
        spacing: 4

        Repeater {
            model: root.service.snapshot?.recentTimers?.length ? root.service.snapshot.recentTimers : [
                {
                    seconds: 300,
                    text: "5m",
                    label: ""
                },
                {
                    seconds: 600,
                    text: "10m",
                    label: ""
                },
                {
                    seconds: 1800,
                    text: "30m",
                    label: ""
                }
            ]

            ActionButton {
                required property var modelData
                text: String(Math.floor(modelData.seconds / 60)).padStart(2, "0") + ":" + String(modelData.seconds % 60).padStart(2, "0")
                Accessible.name: modelData.label ? text + " " + modelData.label : text
                Controls.ToolTip.visible: hovered && modelData.label !== ""
                Controls.ToolTip.text: modelData.label
                enabled: !root.service.busy
                onClicked: root.service.invoke("set-timer", modelData.text)
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: root.service.error !== ""
        text: root.service.error
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font.pixelSize: 12
        color: root.theme.destructive
    }
}
