pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/notes.js" as NotesLogic
import "noir-ui/qml" as NoirUi

// Shared Notes view for the desktop card and the bar panel. Each
// instance keeps only view state (chip, search text, editor); the
// service owns the data, so the card and the panel always agree.
ColumnLayout {
    id: root

    required property var service
    required property var theme
    // Set by the host while the panel is open.
    property bool panelOpen: false
    property var selectedNotebook: "all"
    property bool searchOpen: false
    property string searchText: ""
    property int editingId: -1
    property bool pendingEditor: false
    property double nowMs: Date.now()

    width: parent ? parent.width : 344
    spacing: 8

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

    // Title row: icon, name, count, search and add buttons.
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        NoirUi.Icon {
            Layout.preferredWidth: 16
            Layout.preferredHeight: 16
            name: "file-text"
            tint: root.theme.foreground
        }

        Text {
            text: qsTr("Notes")
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Text {
            text: String(root.service.notesCount)
            textFormat: Text.PlainText
            color: root.theme.mutedForeground
            font.family: "Inter"
            font.pixelSize: 12
        }

        Item {
            Layout.fillWidth: true
        }

        Controls.AbstractButton {
            id: searchButton
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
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
            contentItem: NoirUi.Icon {
                name: "search"
                tint: root.theme.foreground
            }
            background: Rectangle {
                radius: 14
                color: searchButton.hovered ? root.theme.elevated : "transparent"
            }
        }

        Controls.AbstractButton {
            id: addButton
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("New note")
            text: "+"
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
            contentItem: Text {
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: addButton.text
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 14
            }
            background: Rectangle {
                radius: 14
                color: addButton.hovered ? root.theme.elevated : "transparent"
                border.width: 1
                border.color: root.theme.border
            }
        }
    }

    // Search field with clear button; Escape closes it.
    RowLayout {
        Layout.fillWidth: true
        visible: root.searchOpen && root.editingId < 0
        spacing: 4

        Controls.TextField {
            id: searchField
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            maximumLength: 100
            selectByMouse: true
            placeholderText: qsTr("Search notes")
            Accessible.name: qsTr("Search notes")
            font.family: "Inter"
            font.pixelSize: 13
            color: root.theme.foreground
            placeholderTextColor: root.theme.mutedForeground
            background: Rectangle {
                radius: 8
                color: root.theme.background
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
        }

        Controls.AbstractButton {
            id: clearSearchButton
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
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
            contentItem: NoirUi.Icon {
                name: "x"
                tint: root.theme.mutedForeground
            }
            background: Rectangle {
                radius: 14
                color: clearSearchButton.hovered ? root.theme.elevated : "transparent"
            }
        }
    }

    // Notebook chips.
    RowLayout {
        Layout.fillWidth: true
        visible: root.editingId < 0
        spacing: 4

        Repeater {
            model: [{ id: "all", name: qsTr("All"), count: root.service.notesCount }].concat(root.service.notebooks)

            Controls.AbstractButton {
                id: notebookChip

                required property var modelData
                readonly property bool selected: root.selectedNotebook === "all"
                    ? modelData.id === "all"
                    : modelData.id === root.selectedNotebook
                readonly property int notebookIndex: root.service.notebooks.findIndex(item => item.id === modelData.id)

                Layout.preferredHeight: 28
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

                contentItem: RowLayout {
                    spacing: 6

                    Rectangle {
                        visible: notebookChip.modelData.id !== "all"
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        radius: 4
                        color: notebookChip.notebookIndex < 0 ? root.theme.mutedForeground : root.theme[NotesLogic.dotColor(notebookChip.notebookIndex)]
                    }

                    Text {
                        text: notebookChip.modelData.id === "all" ? qsTr("All") : notebookChip.modelData.name + " " + notebookChip.modelData.count
                        textFormat: Text.PlainText
                        color: notebookChip.selected ? root.theme.background : root.theme.foreground
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }

                background: Rectangle {
                    radius: 14
                    color: notebookChip.selected ? root.theme.primary : notebookChip.hovered ? root.theme.elevated : "transparent"
                    border.width: notebookChip.visualFocus ? 2 : 0
                    border.color: root.theme.primary
                }
            }
        }
    }

    // Inline error row with Retry.
    RowLayout {
        Layout.fillWidth: true
        visible: root.service.error !== "" && root.editingId < 0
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
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 12
                font.underline: retryButton.hovered || retryButton.visualFocus
            }
            background: Item {}
        }
    }

    // Note rows: dot, title, age and one-line preview.
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(200, Math.max(96, contentHeight))
        Layout.fillHeight: true
        clip: true
        visible: root.editingId < 0
        model: NotesLogic.noteRows(root.service.snapshot)
        spacing: 4

        delegate: Controls.AbstractButton {
            id: noteRow
            required property var modelData
            width: ListView.view.width
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Open note %1").arg(modelData.title)
            onClicked: root.editingId = modelData.id
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                id: noteHover
                cursorShape: Qt.PointingHandCursor
            }

            contentItem: RowLayout {
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 5
                    color: root.theme.primary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: noteRow.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: root.theme.foreground
                            font.family: "Inter"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Text {
                            text: NotesLogic.ageLabel(noteRow.modelData.updatedMs, root.nowMs)
                            textFormat: Text.PlainText
                            color: root.theme.mutedForeground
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
                        font.pixelSize: 12
                    }
                }
            }

            background: Rectangle {
                radius: 8
                color: noteRow.hovered || noteRow.visualFocus ? root.theme.elevated : "transparent"
                border.width: noteRow.visualFocus ? 2 : 0
                border.color: root.theme.primary
            }
        }
    }

    // Empty state.
    Text {
        Layout.fillWidth: true
        visible: root.editingId < 0 && root.service.snapshot !== null && root.service.notesCount === 0 && root.service.error === ""
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("No notes yet")
        textFormat: Text.PlainText
        color: root.theme.mutedForeground
        font.family: "Inter"
        font.pixelSize: 13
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
