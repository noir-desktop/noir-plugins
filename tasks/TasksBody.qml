pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/tasks.js" as TasksLogic
import "noir-ui/qml" as NoirUi

// Shared Tasks view for the desktop card and the bar panel. Each
// instance keeps only view state (selected chip, editor flags); the
// service owns the data, so the card and the panel always agree.
Item {
    id: root

    required property var service
    required property var theme
    // Set by the host while the panel is open.
    property bool panelOpen: false
    property bool showTitle: true
    property var selectedList: "all"
    property bool categoriesOpen: false
    property bool addInputOpen: false
    property bool listInputVisible: false
    property bool completedOpen: false
    property int editingTaskId: -1
    property var activeEditField: null
    property bool scrollToEndPending: false

    width: parent ? parent.width : 344
    implicitWidth: 344
    implicitHeight: 388
    height: parent && parent.height > 0 ? parent.height : implicitHeight

    TapHandler {
        enabled: root.editingTaskId >= 0 && root.activeEditField !== null
        onTapped: eventPoint => {
            const field = root.activeEditField;
            if (!field) {
                return;
            }
            const pt = root.mapToItem(field, eventPoint.position.x, eventPoint.position.y);
            if (pt.x < 0 || pt.y < 0 || pt.x > field.width || pt.y > field.height) {
                field.commitEdit();
            }
        }
    }

    Connections {
        target: root.service
        function onSnapshotChanged(): void {
            if (root.scrollToEndPending) {
                root.scrollToEndPending = false;
                Qt.callLater(() => taskList.positionViewAtEnd());
            }
        }
    }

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

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

    // Title row: name, open count, Clear done link.
    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: 40
        spacing: 8

        Text {
            visible: root.showTitle
            text: qsTr("Tasks")
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }

        Item {
            Layout.fillWidth: true
        }

        Controls.AbstractButton {
            id: clearDoneButton
            visible: root.service.doneCount > 0
            text: qsTr("Clear done")
            padding: 0
            leftPadding: 4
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
                color: root.theme.primary
                font.family: "Inter"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.underline: clearDoneButton.hovered || clearDoneButton.visualFocus
            }
            background: Item {}
        }

        Controls.AbstractButton {
            id: refreshButton
            implicitWidth: 32
            implicitHeight: 32
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.minimumWidth: 32
            Layout.maximumWidth: 32
            Layout.minimumHeight: 32
            Layout.maximumHeight: 32
            padding: 0
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Refresh tasks")
            onClicked: root.service.refresh()
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Item {
                implicitWidth: 32
                implicitHeight: 32
                NoirUi.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    name: "refresh-cw"
                    tint: root.theme.foreground
                }
            }
            background: Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 8
                color: refreshButton.hovered ? root.theme.elevated : root.theme.surface
                border.width: refreshButton.visualFocus ? 2 : 1
                border.color: refreshButton.visualFocus ? root.theme.primary : root.theme.border
            }
        }

        Controls.AbstractButton {
            id: categoriesButton
            implicitWidth: 32
            implicitHeight: 32
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.minimumWidth: 32
            Layout.maximumWidth: 32
            Layout.minimumHeight: 32
            Layout.maximumHeight: 32
            padding: 0
            focusPolicy: Qt.StrongFocus
            Accessible.name: root.categoriesOpen ? qsTr("Hide lists") : qsTr("Show lists")
            onClicked: root.categoriesOpen = !root.categoriesOpen
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Item {
                implicitWidth: 32
                implicitHeight: 32
                NoirUi.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    name: "folder"
                    tint: root.categoriesOpen ? root.theme.primary : root.theme.foreground
                }
            }
            background: Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 8
                color: root.categoriesOpen ? Qt.alpha(root.theme.primary, 0.15) : root.theme.surface
                border.width: categoriesButton.visualFocus ? 2 : 1
                border.color: categoriesButton.visualFocus
                    ? root.theme.primary
                    : (root.categoriesOpen ? Qt.alpha(root.theme.primary, 0.35) : root.theme.border)
            }
        }

        Controls.AbstractButton {
            id: addTaskButton
            implicitWidth: 32
            implicitHeight: 32
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.minimumWidth: 32
            Layout.maximumWidth: 32
            Layout.minimumHeight: 32
            Layout.maximumHeight: 32
            padding: 0
            focusPolicy: Qt.StrongFocus
            Accessible.name: root.addInputOpen ? qsTr("Close add task") : qsTr("Add task")
            onClicked: {
                root.addInputOpen = !root.addInputOpen;
                if (root.addInputOpen) {
                    addField.forceActiveFocus();
                }
            }
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Item {
                implicitWidth: 32
                implicitHeight: 32
                Text {
                    anchors.centerIn: parent
                    text: "+"
                    textFormat: Text.PlainText
                    color: root.theme.background
                    font.family: "Inter"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
            }
            background: Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 8
                color: addTaskButton.hovered ? Qt.lighter(root.theme.primary, 1.08) : root.theme.primary
                border.width: addTaskButton.visualFocus ? 2 : 1
                border.color: addTaskButton.visualFocus ? root.theme.foreground : "transparent"
            }
        }
    }

    // List chips: All, one per list, and the add-list chip.
    Flickable {
        visible: root.categoriesOpen
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        contentWidth: chipsRow.implicitWidth
        contentHeight: 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        RowLayout {
            id: chipsRow
            height: 32
            spacing: 6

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

                    Layout.preferredHeight: 32
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 12
                    rightPadding: 12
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

                    contentItem: Item {
                        implicitWidth: chipContent.implicitWidth
                        implicitHeight: chipContent.implicitHeight

                        RowLayout {
                            id: chipContent
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                visible: chip.modelData.id !== "all"
                                Layout.preferredWidth: 8
                                Layout.preferredHeight: 8
                                radius: 4
                                color: chip.selected
                                    ? root.theme.background
                                    : (chip.listIndex < 0 ? root.theme.mutedForeground : root.theme[TasksLogic.dotColor(chip.listIndex)])
                            }

                            Text {
                                text: chip.modelData.name
                                textFormat: Text.PlainText
                                color: chip.selected ? root.theme.background : root.theme.mutedForeground
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: chip.selected ? Font.DemiBold : Font.Medium
                            }

                            Text {
                                text: String(chip.modelData.open)
                                textFormat: Text.PlainText
                                color: chip.selected ? Qt.alpha(root.theme.background, 0.7) : root.theme.faintForeground
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                    }

                    background: Rectangle {
                        radius: 8
                        color: chip.selected ? root.theme.primary : chip.hovered ? root.theme.surface : "transparent"
                        border.width: chip.visualFocus ? 2 : 0
                        border.color: chip.selected ? root.theme.foreground : root.theme.primary
                    }
                }
            }

            // Delete button for the selected non-default list.
            Controls.AbstractButton {
                id: deleteListButton
                visible: root.selectedList !== "all" && root.selectedList !== 1
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                padding: 0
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
                contentItem: Item {
                    NoirUi.Icon {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        name: "x"
                        tint: deleteListButton.hovered ? root.theme.destructive : root.theme.mutedForeground
                    }
                }
                background: Rectangle {
                    radius: 8
                    color: deleteListButton.hovered ? root.theme.surface : "transparent"
                    border.width: deleteListButton.visualFocus ? 2 : 0
                    border.color: root.theme.primary
                }
            }

            Controls.AbstractButton {
                id: addListChip
                visible: !root.listInputVisible
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                padding: 0
                focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Add list")
                text: "+"
                onClicked: root.listInputVisible = true
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                contentItem: Item {
                    Text {
                        anchors.centerIn: parent
                        text: addListChip.text
                        textFormat: Text.PlainText
                        color: root.theme.foreground
                        font.family: "Inter"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                    }
                }
                background: Rectangle {
                    radius: 8
                    color: root.theme.surface
                    border.width: addListChip.visualFocus ? 2 : 1
                    border.color: addListChip.visualFocus ? root.theme.primary : root.theme.border
                }
            }

            Controls.TextField {
                id: listNameInput
                visible: root.listInputVisible
                Layout.preferredWidth: 120
                Layout.preferredHeight: 32
                leftPadding: 10
                rightPadding: 10
                verticalAlignment: TextInput.AlignVCenter
                maximumLength: 32
                font.family: "Inter"
                font.pixelSize: 13
                color: root.theme.foreground
                placeholderText: qsTr("List name")
                placeholderTextColor: root.theme.faintForeground
                Accessible.name: qsTr("New list name")
                background: Rectangle {
                    radius: 8
                    color: root.theme.surface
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
    }

    // Inline error row with Retry.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        visible: root.service.error !== ""
        radius: 8
        color: root.theme.surface
        border.width: 1
        border.color: root.theme.border

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            NoirUi.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                name: "circle-alert"
                tint: root.theme.destructive
            }

            Text {
                Layout.fillWidth: true
                text: root.service.error
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 13
            }

            Controls.AbstractButton {
                id: retryButton
                text: qsTr("Retry")
                padding: 0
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
                    color: root.theme.primary
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.underline: retryButton.hovered || retryButton.visualFocus
                }
                background: Item {}
            }
        }
    }

    // Open tasks grouped under list headings (scrolls independently; add field stays pinned at footer).
    ListView {
        id: taskList
        visible: root.service.openCount > 0 || root.service.doneCount > 0
        opacity: root.service.error !== "" ? 0.5 : 1.0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.selectedList === "all" ? root.service.lists : root.service.lists.filter(item => item.id === root.selectedList)
        spacing: 8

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
                Layout.preferredHeight: 28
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
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Text {
                    text: String(group.groupTasks.length)
                    textFormat: Text.PlainText
                    color: root.theme.faintForeground
                    font.family: "Inter"
                    font.pixelSize: 12
                }
            }

            Repeater {
                model: group.groupTasks

                delegate: RowLayout {
                    id: row
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 12

                    HoverHandler {
                        id: rowHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    Controls.CheckBox {
                        id: doneBox
                        padding: 0
                        implicitWidth: 20
                        implicitHeight: 20
                        Accessible.name: qsTr("Complete task %1").arg(row.modelData.title)
                        checked: false
                        focusPolicy: Qt.StrongFocus
                        onClicked: root.service.invoke("toggle", { id: row.modelData.id })
                        indicator: Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: "transparent"
                            border.width: 2
                            border.color: doneBox.hovered || doneBox.visualFocus ? root.theme.primary : root.theme.faintForeground
                        }
                    }

                    Controls.AbstractButton {
                        id: titleButton
                        visible: root.editingTaskId !== row.modelData.id
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        padding: 0
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: qsTr("Edit task %1").arg(row.modelData.title)
                        onClicked: {
                            root.editingTaskId = row.modelData.id;
                        }
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        contentItem: Text {
                            verticalAlignment: Text.AlignVCenter
                            text: row.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: root.theme.foreground
                            font.family: "Inter"
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                        background: Item {}
                    }

                    Controls.TextField {
                        id: editTaskField
                        visible: root.editingTaskId === row.modelData.id
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        leftPadding: 8
                        rightPadding: 8
                        verticalAlignment: TextInput.AlignVCenter
                        maximumLength: 200
                        selectByMouse: true
                        font.family: "Inter"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: root.theme.foreground
                        Accessible.name: qsTr("Edit task title")
                        background: Rectangle {
                            radius: 6
                            color: root.theme.surface
                            border.width: 1
                            border.color: root.theme.primary
                        }
                        property bool cancelled: false
                        onVisibleChanged: {
                            if (visible) {
                                cancelled = false;
                                root.activeEditField = editTaskField;
                                text = row.modelData.title;
                                forceActiveFocus();
                                selectAll();
                            } else if (root.activeEditField === editTaskField) {
                                root.activeEditField = null;
                            }
                        }
                        Connections {
                            target: editTaskField.Window.window
                            function onActiveChanged(): void {
                                if (editTaskField.Window.window && !editTaskField.Window.window.active
                                    && root.editingTaskId === row.modelData.id) {
                                    editTaskField.commitEdit();
                                }
                            }
                        }
                        function commitEdit(): void {
                            if (cancelled) {
                                return;
                            }
                            const trimmed = text.trim();
                            if (trimmed !== "" && trimmed !== row.modelData.title) {
                                root.service.invoke("update", { id: row.modelData.id, title: trimmed });
                            }
                            root.editingTaskId = -1;
                        }
                        onAccepted: commitEdit()
                        Keys.onEscapePressed: {
                            cancelled = true;
                            root.editingTaskId = -1;
                        }
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                root.service.widgetTyping = true;
                            } else {
                                if (root.editingTaskId === row.modelData.id) {
                                    commitEdit();
                                }
                                if (!addField.activeFocus && !listNameInput.activeFocus) {
                                    root.service.widgetTyping = false;
                                }
                            }
                        }
                    }

                    Controls.AbstractButton {
                        id: deleteButton
                        visible: rowHover.hovered || deleteButton.visualFocus || deleteButton.activeFocus
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        padding: 0
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: qsTr("Delete task %1").arg(row.modelData.title)
                        onClicked: root.service.invoke("delete", { id: row.modelData.id })
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        contentItem: Item {
                            NoirUi.Icon {
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                name: "trash-2"
                                tint: deleteButton.hovered ? root.theme.destructive : root.theme.mutedForeground
                            }
                        }
                        background: Rectangle {
                            radius: 6
                            color: deleteButton.hovered ? root.theme.surface : "transparent"
                        }
                    }
                }
            }
        }
        footer: ColumnLayout {
            width: taskList.width
            visible: root.service.doneCount > 0
            spacing: 2

            Controls.AbstractButton {
                id: completedHeader
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                padding: 0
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
                        text: qsTr("Completed (%1)").arg(root.service.doneCount)
                        textFormat: Text.PlainText
                        color: root.theme.mutedForeground
                        font.family: "Inter"
                        font.pixelSize: 13
                    }
                    Item { Layout.fillWidth: true }
                }
                background: Item {}
            }

            Repeater {
                model: root.completedOpen ? (root.service.snapshot?.tasks ?? []).filter(item => item.done
                    && (root.selectedList === "all" || item.listId === root.selectedList)) : []

                delegate: RowLayout {
                    id: doneRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 12

                    Controls.CheckBox {
                        id: reopenBox
                        padding: 0
                        implicitWidth: 20
                        implicitHeight: 20
                        checked: true
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: qsTr("Reopen task %1").arg(doneRow.modelData.title)
                        onClicked: root.service.invoke("toggle", { id: doneRow.modelData.id })
                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }
                        indicator: Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: reopenBox.hovered ? Qt.lighter(root.theme.primary, 1.1) : root.theme.primary
                            border.width: reopenBox.visualFocus ? 2 : 0
                            border.color: root.theme.foreground

                            NoirUi.Icon {
                                anchors.centerIn: parent
                                width: 12
                                height: 12
                                name: "check"
                                tint: root.theme.background
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: doneRow.modelData.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: root.theme.faintForeground
                        font.family: "Inter"
                        font.pixelSize: 14
                        font.strikeout: true
                        Accessible.name: qsTr("Completed task %1").arg(doneRow.modelData.title)
                    }
                }
            }
        }
    }

    // Empty state.
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.service.snapshot !== null && root.service.openCount === 0 && root.service.doneCount === 0 && root.service.error === ""

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 6

            NoirUi.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 20
                height: 20
                name: "check"
                tint: root.theme.faintForeground
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Nothing to do")
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Press + to add the first one.")
                textFormat: Text.PlainText
                color: root.theme.mutedForeground
                font.family: "Inter"
                font.pixelSize: 13
            }
        }
    }

    // Fixed footer add field with the #list hint and live target preview.
    Controls.TextField {
        id: addField
        readonly property var parsed: TasksLogic.parseAddText(text)
        readonly property bool hasListPreview: parsed.listName !== null && parsed.listName !== ""

        visible: root.addInputOpen
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        leftPadding: 12
        rightPadding: hasListPreview ? listPreview.implicitWidth + 24 : 12
        verticalAlignment: TextInput.AlignVCenter
        maximumLength: 240
        selectByMouse: true
        placeholderText: qsTr("Add a task... (#list to file it)")
        Accessible.name: qsTr("Add a task")
        font.family: "Inter"
        font.pixelSize: 14
        color: root.theme.foreground
        placeholderTextColor: root.theme.faintForeground
        background: Rectangle {
            radius: 8
            color: root.theme.surface
            border.width: 1
            border.color: addField.activeFocus ? root.theme.primary : root.theme.border
        }
        onVisibleChanged: {
            if (visible) {
                forceActiveFocus();
            }
        }
        onAccepted: {
            if (text.trim() !== "") {
                root.scrollToEndPending = true;
                root.service.invoke("add", { text: text });
                text = "";
            }
        }
        Keys.onEscapePressed: {
            text = "";
            root.addInputOpen = false;
            focus = false;
        }
        onActiveFocusChanged: {
            if (activeFocus) {
                root.service.widgetTyping = true;
            } else if (!listNameInput.activeFocus) {
                root.service.widgetTyping = false;
            }
        }

        RowLayout {
            id: listPreview
            visible: addField.hasListPreview
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: root.theme.primary
            }

            Text {
                text: addField.parsed.listName ?? ""
                textFormat: Text.PlainText
                color: root.theme.mutedForeground
                font.family: "Inter"
                font.pixelSize: 12
                font.weight: Font.Medium
            }
        }
    }
    }
}
