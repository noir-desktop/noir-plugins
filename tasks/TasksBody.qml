pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/tasks.js" as TasksLogic
import "noir-ui/qml" as NoirUi

// Shared Tasks view for the desktop card and the bar panel. Each
// instance keeps only view state (selected chip, editor flags); the
// service owns the data, so the card and the panel always agree.
ColumnLayout {
    id: root

    required property var service
    required property var theme
    // Set by the host while the panel is open.
    property bool panelOpen: false
    property var selectedList: "all"
    property bool listInputVisible: false
    property bool completedOpen: false

    width: parent ? parent.width : 344
    spacing: 8

    onPanelOpenChanged: {
        if (panelOpen) {
            service.refresh();
        }
    }

    Timer {
        interval: 30000
        running: root.panelOpen
        repeat: true
        onTriggered: root.service.refresh()
    }

    // Title row: icon, name, open count, Clear done link.
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        NoirUi.Icon {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            name: "check"
            tint: root.theme.foreground
        }

        Text {
            text: qsTr("Tasks")
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Text {
            text: qsTr("%1 open").arg(root.service.openCount)
            textFormat: Text.PlainText
            color: root.theme.mutedForeground
            font.family: "Inter"
            font.pixelSize: 12
        }

        Item {
            Layout.fillWidth: true
        }

        Controls.AbstractButton {
            id: clearDoneButton
            visible: root.service.doneCount > 0
            text: qsTr("Clear done")
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Clear done tasks")
            onClicked: root.service.invoke("clear_done")
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Text {
                text: clearDoneButton.text
                textFormat: Text.PlainText
                color: root.theme.mutedForeground
                font.family: "Inter"
                font.pixelSize: 12
                font.underline: clearDoneButton.hovered || clearDoneButton.visualFocus
            }
            background: Item {}
        }
    }

    // List chips: All, one per list, and the add-list chip.
    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
            id: chips
            model: [{ id: "all", name: qsTr("All"), open: root.service.openCount }].concat(root.service.lists)

            Controls.AbstractButton {
                id: chip

                required property var modelData
                readonly property bool selected: root.selectedList === "all"
                    ? modelData.id === "all"
                    : modelData.id === root.selectedList
                readonly property int listIndex: root.service.lists.findIndex(item => item.id === modelData.id)

                Layout.preferredHeight: 28
                focusPolicy: Qt.StrongFocus
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.id === "all" ? qsTr("All tasks") : qsTr("List %1").arg(modelData.name)
                Accessible.selected: chip.selected
                onClicked: {
                    root.selectedList = modelData.id;
                }
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                contentItem: RowLayout {
                    spacing: 6

                    Rectangle {
                        visible: chip.modelData.id !== "all"
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: chip.listIndex < 0 ? root.theme.mutedForeground : root.theme[TasksLogic.dotColor(chip.listIndex)]
                    }

                    Text {
                        text: chip.modelData.id === "all" ? qsTr("All") : TasksLogic.chipLabel(chip.modelData)
                        textFormat: Text.PlainText
                        color: chip.selected ? root.theme.background : root.theme.foreground
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }

                background: Rectangle {
                    radius: 14
                    color: chip.selected ? root.theme.primary : chip.hovered ? root.theme.elevated : "transparent"
                    border.width: chip.visualFocus ? 2 : 0
                    border.color: root.theme.primary
                }
            }
        }

        // Delete button for the selected non-default list.
        Controls.AbstractButton {
            id: deleteListButton
            visible: root.selectedList !== "all" && root.selectedList !== 1
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Delete list %1").arg(TasksLogic.listName(root.service.lists, root.selectedList))
            onClicked: {
                root.service.invoke("delete_list", { id: root.selectedList });
                root.selectedList = "all";
            }
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: NoirUi.Icon {
                name: "x"
                tint: root.theme.mutedForeground
            }
            background: Rectangle {
                radius: 14
                color: deleteListButton.hovered ? root.theme.elevated : "transparent"
            }
        }

        Controls.AbstractButton {
            id: addListChip
            visible: !root.listInputVisible
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Add list")
            text: "+"
            onClicked: root.listInputVisible = true
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Text {
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: addListChip.text
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 14
            }
            background: Rectangle {
                radius: 14
                color: addListChip.hovered ? root.theme.elevated : "transparent"
                border.width: 1
                border.color: root.theme.border
            }
        }

        Controls.TextField {
            id: listNameInput
            visible: root.listInputVisible
            Layout.preferredWidth: 120
            Layout.preferredHeight: 28
            maximumLength: 32
            font.family: "Inter"
            font.pixelSize: 12
            color: root.theme.foreground
            Accessible.name: qsTr("New list name")
            background: Rectangle {
                radius: 14
                color: root.theme.background
                border.width: 1
                border.color: listNameInput.activeFocus ? root.theme.primary : root.theme.border
            }
            onVisibleChanged: {
                if (visible) {
                    forceActiveFocus();
                }
            }
            onAccepted: {
                if (text.trim() !== "") {
                    root.service.invoke("add_list", { name: text.trim() });
                }
                text = "";
                root.listInputVisible = false;
            }
            Keys.onEscapePressed: {
                text = "";
                root.listInputVisible = false;
            }
            onActiveFocusChanged: {
                if (activeFocus) {
                    root.service.widgetTyping = true;
                } else if (!addField.activeFocus) {
                    root.service.widgetTyping = false;
                }
            }
        }
    }

    // Add field with the #list hint.
    Controls.TextField {
        id: addField
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        maximumLength: 240
        selectByMouse: true
        placeholderText: qsTr("Add a task... (#list to file it)")
        Accessible.name: qsTr("Add a task")
        font.family: "Inter"
        font.pixelSize: 13
        color: root.theme.foreground
        placeholderTextColor: root.theme.mutedForeground
        background: Rectangle {
            radius: 8
            color: root.theme.background
            border.width: 1
            border.color: addField.activeFocus ? root.theme.primary : root.theme.border
        }
        onAccepted: {
            if (text.trim() !== "") {
                root.service.invoke("add", { text: text });
                text = "";
            }
        }
        Keys.onEscapePressed: {
            focus = false;
        }
        onActiveFocusChanged: {
            if (activeFocus) {
                root.service.widgetTyping = true;
            } else if (!listNameInput.activeFocus) {
                root.service.widgetTyping = false;
            }
        }
    }

    // Inline error row with Retry.
    RowLayout {
        Layout.fillWidth: true
        visible: root.service.error !== ""
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: root.service.error
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: root.theme.destructive
            font.family: "Inter"
            font.pixelSize: 12
        }

        Controls.AbstractButton {
            id: retryButton
            text: qsTr("Retry")
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Retry loading tasks")
            onClicked: root.service.refresh()
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Text {
                text: retryButton.text
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 12
                font.underline: retryButton.hovered || retryButton.visualFocus
            }
            background: Item {}
        }
    }

    // Open tasks grouped under list headings.
    ListView {
        id: taskList
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(264, Math.max(96, contentHeight))
        Layout.fillHeight: true
        clip: true
        model: root.selectedList === "all" ? root.service.lists : root.service.lists.filter(item => item.id === root.selectedList)
        spacing: 4

        delegate: ColumnLayout {
            id: group
            required property var modelData
            width: taskList.width
            spacing: 2
            visible: groupTasks.length > 0

            readonly property var groupTasks: {
                const rows = root.service.snapshot?.tasks ?? [];
                const out = [];
                for (let i = 0; i < rows.length; i++) {
                    if (!rows[i].done && rows[i].listId === group.modelData.id) {
                        out.push(rows[i]);
                    }
                }
                return out;
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: root.theme[TasksLogic.dotColor(root.service.lists.findIndex(item => item.id === group.modelData.id))]
                }

                Text {
                    text: group.modelData.name
                    textFormat: Text.PlainText
                    color: root.theme.foreground
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    text: String(group.groupTasks.length)
                    textFormat: Text.PlainText
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 12
                }
            }

            Repeater {
                model: group.groupTasks

                delegate: RowLayout {
                    id: row
                    required property var modelData
                    width: group.width
                    spacing: 8

                    HoverHandler {
                        id: rowHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    Controls.CheckBox {
                        id: doneBox
                        Accessible.name: qsTr("Complete task %1").arg(row.modelData.title)
                        checked: false
                        focusPolicy: Qt.StrongFocus
                        onClicked: root.service.invoke("toggle", { id: row.modelData.id })
                        indicator: Rectangle {
                            implicitWidth: 18
                            implicitHeight: 18
                            radius: 9
                            color: "transparent"
                            border.width: 2
                            border.color: doneBox.hovered || doneBox.visualFocus ? root.theme.primary : root.theme.mutedForeground
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: root.theme.foreground
                        font.family: "Inter"
                        font.pixelSize: 13
                    }

                    Controls.AbstractButton {
                        visible: rowHover.hovered || deleteButton.visualFocus || deleteButton.activeFocus
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        id: deleteButton
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: qsTr("Delete task %1").arg(row.modelData.title)
                        onClicked: root.service.invoke("delete", { id: row.modelData.id })
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        contentItem: NoirUi.Icon {
                            name: "trash-2"
                            tint: root.theme.mutedForeground
                        }
                        background: Rectangle {
                            radius: 6
                            color: deleteButton.hovered ? root.theme.elevated : "transparent"
                        }
                    }
                }
            }
        }
    }

    // Empty state.
    Text {
        Layout.fillWidth: true
        visible: root.service.snapshot !== null && root.service.openCount === 0 && root.service.error === ""
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Nothing to do")
        textFormat: Text.PlainText
        color: root.theme.mutedForeground
        font.family: "Inter"
        font.pixelSize: 13
    }

    // Completed section.
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.service.doneCount > 0
        spacing: 2

        Controls.AbstractButton {
            id: completedHeader
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: root.completedOpen ? qsTr("Hide completed tasks") : qsTr("Show completed tasks")
            onClicked: root.completedOpen = !root.completedOpen
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: RowLayout {
                spacing: 6
                NoirUi.Icon {
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    name: root.completedOpen ? "chevron-down" : "chevron-right"
                    tint: root.theme.mutedForeground
                }
                Text {
                    text: qsTr("+ Completed (%1)").arg(root.service.doneCount)
                    textFormat: Text.PlainText
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 12
                }
            }
            background: Item {}
        }

        Repeater {
            model: root.completedOpen ? (root.service.snapshot?.tasks ?? []).filter(item => item.done
                && (root.selectedList === "all" || item.listId === root.selectedList)) : []

            delegate: RowLayout {
                id: doneRow
                required property var modelData
                width: parent.width
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    radius: 9
                    color: root.theme.primary
                }

                Text {
                    Layout.fillWidth: true
                    text: doneRow.modelData.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.strikeout: true
                    Accessible.name: qsTr("Completed task %1").arg(doneRow.modelData.title)
                }
            }
        }
    }
}
