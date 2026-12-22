pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/notes.js" as NotesLogic
import "noir-ui/qml" as NoirUi

// Shared Notes view for the desktop card and the bar panel. Each
// instance keeps only view state (chip, search text, editor); the
// service owns the data, so the card and the panel always agree.
Item {
    id: root

    required property var service
    required property var theme
    // Set by the host while the panel is open.
    property bool panelOpen: false
    property bool showTitle: true
    property var selectedNotebook: "all"
    property bool categoriesOpen: false
    property bool searchOpen: false
    property string searchText: ""
    property bool notebookInputVisible: false
    property int editingId: -1
    property bool pendingEditor: false
    property double nowMs: Date.now()

    width: parent ? parent.width : 344
    implicitWidth: 344
    implicitHeight: 288
    height: parent && parent.height > 0 ? parent.height : implicitHeight

    onPanelOpenChanged: {
        if (panelOpen) {
            service.refresh();
        }
    }

    Connections {
        target: root.service
        function onSnapshotChanged(): void {
            const snapshot = root.service.snapshot;
            if (root.pendingEditor && snapshot && snapshot.newId !== undefined) {
                root.pendingEditor = false;
                root.editingId = snapshot.newId;
            }
        }
    }

    Timer {
        interval: 30000
        running: root.panelOpen
        repeat: true
        onTriggered: root.service.refresh()
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }

    Timer {
        id: searchDebounce
        interval: 200
        onTriggered: root.applyFilters()
    }

    function applyFilters(): void {
        const fields = {};
        if (root.searchText !== "") {
            fields.query = root.searchText;
        }
        if (root.selectedNotebook !== "all") {
            fields.notebookId = root.selectedNotebook;
        }
        root.service.invoke("refresh", fields);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

    // Title row: name, count, search and add buttons.
    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: 40
        visible: root.editingId < 0
        spacing: 8

        Text {
            visible: root.showTitle
            text: qsTr("Notes")
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }

        Item {
            Layout.fillWidth: true
        }

        Text {
            text: String(root.service.notesCount)
            textFormat: Text.PlainText
            color: root.theme.mutedForeground
            font.family: "Inter"
            font.pixelSize: 13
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
            Accessible.name: qsTr("Refresh notes")
            onClicked: root.applyFilters()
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
            Accessible.name: root.categoriesOpen ? qsTr("Hide notebooks") : qsTr("Show notebooks")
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
            id: searchButton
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
            Accessible.name: qsTr("Search notes")
            onClicked: {
                root.searchOpen = !root.searchOpen;
                if (root.searchOpen) {
                    searchField.forceActiveFocus();
                } else {
                    root.searchText = "";
                    searchField.text = "";
                    root.applyFilters();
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
                NoirUi.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    name: "search"
                    tint: root.searchOpen ? root.theme.primary : root.theme.foreground
                }
            }
            background: Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 8
                color: root.searchOpen ? Qt.alpha(root.theme.primary, 0.15) : root.theme.surface
                border.width: searchButton.visualFocus ? 2 : 1
                border.color: searchButton.visualFocus
                    ? root.theme.primary
                    : (root.searchOpen ? Qt.alpha(root.theme.primary, 0.35) : root.theme.border)
            }
        }

        Controls.AbstractButton {
            id: addButton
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
            Accessible.name: qsTr("New note")
            onClicked: {
                const fields = {};
                if (root.selectedNotebook !== "all") {
                    fields.notebookId = root.selectedNotebook;
                }
                root.pendingEditor = true;
                root.service.invoke("add", fields);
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
                color: addButton.hovered ? Qt.lighter(root.theme.primary, 1.08) : root.theme.primary
                border.width: addButton.visualFocus ? 2 : 1
                border.color: addButton.visualFocus ? root.theme.foreground : "transparent"
            }
        }
    }

    // Search field with leading search icon and trailing clear button; Escape closes it.
    Controls.TextField {
        id: searchField
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        visible: root.searchOpen && root.editingId < 0
        leftPadding: 36
        rightPadding: 36
        verticalAlignment: TextInput.AlignVCenter
        maximumLength: 100
        selectByMouse: true
        placeholderText: qsTr("Search notes")
        Accessible.name: qsTr("Search notes")
        font.family: "Inter"
        font.pixelSize: 14
        color: root.theme.foreground
        placeholderTextColor: root.theme.faintForeground
        background: Rectangle {
            radius: 8
            color: root.theme.surface
            border.width: 1
            border.color: searchField.activeFocus ? root.theme.primary : root.theme.border
        }
        onTextChanged: {
            root.searchText = text;
            searchDebounce.restart();
        }
        Keys.onEscapePressed: {
            text = "";
            root.searchText = "";
            root.searchOpen = false;
        }
        onActiveFocusChanged: {
            root.service.widgetTyping = activeFocus;
        }

        NoirUi.Icon {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            name: "search"
            tint: root.theme.mutedForeground
        }

        Controls.AbstractButton {
            id: clearSearchButton
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            padding: 0
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Clear search")
            onClicked: {
                searchField.text = "";
                root.searchText = "";
                root.searchOpen = false;
                root.applyFilters();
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
                    tint: clearSearchButton.hovered ? root.theme.foreground : root.theme.mutedForeground
                }
            }
            background: Rectangle {
                radius: 6
                color: clearSearchButton.hovered ? root.theme.elevated : "transparent"
            }
        }
    }

    // Notebook chips.
    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        visible: root.categoriesOpen && root.editingId < 0
        contentWidth: notebooksRow.implicitWidth
        contentHeight: 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        RowLayout {
            id: notebooksRow
            height: 32
            spacing: 6

            Repeater {
                model: [{ id: "all", name: qsTr("All"), count: root.service.notesCount }].concat(root.service.notebooks)

                Controls.AbstractButton {
                    id: notebookChip

                    required property var modelData
                    readonly property bool selected: root.selectedNotebook === "all"
                        ? modelData.id === "all"
                        : modelData.id === root.selectedNotebook
                    readonly property int notebookIndex: root.service.notebooks.findIndex(item => item.id === modelData.id)

                    Layout.preferredHeight: 32
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 12
                    rightPadding: 12
                    focusPolicy: Qt.StrongFocus
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData.id === "all" ? qsTr("All notes") : qsTr("Notebook %1").arg(modelData.name)
                    Accessible.selected: notebookChip.selected
                    onClicked: {
                        root.selectedNotebook = modelData.id;
                        root.applyFilters();
                    }
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()
                    HoverHandler {
                        cursorShape: Qt.PointingHandCursor
                    }

                    contentItem: Item {
                        implicitWidth: nbChipContent.implicitWidth
                        implicitHeight: nbChipContent.implicitHeight

                        RowLayout {
                            id: nbChipContent
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                visible: notebookChip.modelData.id !== "all"
                                Layout.preferredWidth: 8
                                Layout.preferredHeight: 8
                                radius: 4
                                color: notebookChip.selected
                                    ? root.theme.background
                                    : (notebookChip.notebookIndex < 0 ? root.theme.mutedForeground : root.theme[NotesLogic.dotColor(notebookChip.notebookIndex)])
                            }

                            Text {
                                text: notebookChip.modelData.name
                                textFormat: Text.PlainText
                                color: notebookChip.selected ? root.theme.background : root.theme.mutedForeground
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: notebookChip.selected ? Font.DemiBold : Font.Medium
                            }

                            Text {
                                text: String(notebookChip.modelData.count)
                                textFormat: Text.PlainText
                                color: notebookChip.selected ? Qt.alpha(root.theme.background, 0.7) : root.theme.faintForeground
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                    }

                    background: Rectangle {
                        radius: 8
                        color: notebookChip.selected ? root.theme.primary : notebookChip.hovered ? root.theme.surface : "transparent"
                        border.width: notebookChip.visualFocus ? 2 : 0
                        border.color: notebookChip.selected ? root.theme.foreground : root.theme.primary
                    }
                }
            }

            // Delete button for the selected non-default notebook.
            Controls.AbstractButton {
                id: deleteNotebookButton
                visible: root.selectedNotebook !== "all" && root.selectedNotebook !== 1
                implicitWidth: 32
                implicitHeight: 32
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                padding: 0
                focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Delete notebook")
                onClicked: {
                    root.service.invoke("delete_notebook", { id: root.selectedNotebook });
                    root.selectedNotebook = "all";
                    root.applyFilters();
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
                        tint: deleteNotebookButton.hovered ? root.theme.destructive : root.theme.mutedForeground
                    }
                }
                background: Rectangle {
                    radius: 8
                    color: deleteNotebookButton.hovered ? root.theme.surface : "transparent"
                    border.width: deleteNotebookButton.visualFocus ? 2 : 0
                    border.color: root.theme.primary
                }
            }

            Controls.AbstractButton {
                id: addNotebookChip
                visible: !root.notebookInputVisible
                implicitWidth: 32
                implicitHeight: 32
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                padding: 0
                focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Add notebook")
                text: "+"
                onClicked: root.notebookInputVisible = true
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                contentItem: Item {
                    Text {
                        anchors.centerIn: parent
                        text: addNotebookChip.text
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
                    border.width: addNotebookChip.visualFocus ? 2 : 1
                    border.color: addNotebookChip.visualFocus ? root.theme.primary : root.theme.border
                }
            }

            Controls.TextField {
                id: notebookNameInput
                visible: root.notebookInputVisible
                Layout.preferredWidth: 120
                Layout.preferredHeight: 32
                leftPadding: 10
                rightPadding: 10
                verticalAlignment: TextInput.AlignVCenter
                maximumLength: 32
                font.family: "Inter"
                font.pixelSize: 13
                color: root.theme.foreground
                placeholderText: qsTr("Notebook name")
                placeholderTextColor: root.theme.faintForeground
                Accessible.name: qsTr("New notebook name")
                background: Rectangle {
                    radius: 8
                    color: root.theme.surface
                    border.width: 1
                    border.color: notebookNameInput.activeFocus ? root.theme.primary : root.theme.border
                }
                onVisibleChanged: {
                    if (visible) {
                        forceActiveFocus();
                    }
                }
                onAccepted: {
                    if (text.trim() !== "") {
                        root.service.invoke("add_notebook", { name: text.trim() });
                    }
                    text = "";
                    root.notebookInputVisible = false;
                }
                Keys.onEscapePressed: {
                    text = "";
                    root.notebookInputVisible = false;
                }
                onActiveFocusChanged: {
                    if (activeFocus) {
                        root.service.widgetTyping = true;
                    } else if (!searchField.activeFocus) {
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
        visible: root.service.error !== "" && root.editingId < 0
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
                Accessible.name: qsTr("Retry loading notes")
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

    // Note rows: dot, title, age and one-line preview.
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(200, Math.max(72, contentHeight))
        Layout.fillHeight: true
        clip: true
        visible: root.editingId < 0 && root.service.notesCount > 0
        opacity: root.service.error !== "" ? 0.5 : 1.0
        model: NotesLogic.noteRows(root.service.snapshot)
        spacing: 6

        delegate: Controls.AbstractButton {
            id: noteRow
            required property var modelData
            readonly property int notebookIndex: root.service.notebooks.findIndex(item => item.id === modelData.notebookId)
            width: ListView.view.width
            topPadding: 10
            bottomPadding: 10
            leftPadding: 12
            rightPadding: 12
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Open note %1").arg(modelData.title)
            onClicked: root.editingId = modelData.id
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            contentItem: ColumnLayout {
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: noteRow.notebookIndex < 0
                            ? root.theme.primary
                            : root.theme[NotesLogic.dotColor(noteRow.notebookIndex)]
                    }

                    Text {
                        Layout.fillWidth: true
                        text: noteRow.modelData.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: root.theme.foreground
                        font.family: "Inter"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: NotesLogic.ageLabel(noteRow.modelData.updatedMs, root.nowMs)
                        textFormat: Text.PlainText
                        color: root.theme.faintForeground
                        font.family: "Inter"
                        font.pixelSize: 12
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: noteRow.modelData.preview
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 13
                }
            }

            background: Rectangle {
                radius: 10
                color: noteRow.hovered ? Qt.tint(root.theme.surface, Qt.alpha(root.theme.foreground, 0.04)) : root.theme.surface
                border.width: noteRow.visualFocus ? 2 : 1
                border.color: noteRow.visualFocus ? root.theme.primary : root.theme.border
            }
        }
    }

    // Empty state.
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.editingId < 0 && root.service.snapshot !== null && root.service.notesCount === 0 && root.service.error === ""

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 6

            NoirUi.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 20
                height: 20
                name: "file-text"
                tint: root.theme.faintForeground
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("No notes yet")
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Press + to write the first one.")
                textFormat: Text.PlainText
                color: root.theme.mutedForeground
                font.family: "Inter"
                font.pixelSize: 13
            }
        }
    }

    // Inline editor replaces the list.
    NoteEditor {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.editingId >= 0
        service: root.service
        theme: root.theme
        noteId: root.editingId
        onBack: root.editingId = -1
    }
    }
}
