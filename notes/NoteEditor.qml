pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "noir-ui/qml" as NoirUi

// Inline note editor: title and body drafts stay local while typing so
// a snapshot refresh never clobbers them. Saves go through the serial
// service queue; a failed save keeps the editor open with the error.
ColumnLayout {
    id: root

    required property var service
    required property var theme
    required property int noteId

    signal back()

    property bool confirmDelete: false

    readonly property var note: {
        const rows = service.snapshot?.notes ?? [];
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].id === noteId) {
                return rows[i];
            }
        }
        return null;
    }

    spacing: 8

    function loadDraft(): void {
        if (root.noteId < 0) {
            return;
        }
        // The list snapshot carries previews only; fetch the full body.
        titleField.text = root.note?.title ?? "";
        bodyArea.text = "";
        root.service.invoke("get", { id: root.noteId });
        titleField.forceActiveFocus();
    }

    function saveDraft(): void {
        saveTimer.stop();
        if (titleField.text === (root.note?.title ?? "") && !bodyDirty) {
            return;
        }
        root.service.invoke("update", { id: root.noteId, title: titleField.text, body: bodyArea.text });
        bodyDirty = false;
    }

    property bool bodyDirty: false
    property string loadedBody: ""

    onNoteIdChanged: {
        confirmDelete = false;
        bodyDirty = false;
        if (noteId >= 0) {
            loadDraft();
        }
    }

    Component.onCompleted: loadDraft()
    Component.onDestruction: {
        // A save still queued when the shell exits can be lost; the idle
        // delay keeps that window short (see README).
        if (bodyDirty || (root.note && titleField.text !== root.note.title)) {
            saveDraft();
        }
        service.widgetTyping = false;
    }

    Connections {
        target: root.service
        function onOpenNoteChanged(): void {
            const full = root.service.openNote;
            if (full && full.id === root.noteId && !root.bodyDirty) {
                root.loadedBody = full.body ?? "";
                bodyArea.text = full.body ?? "";
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 600
        onTriggered: root.saveDraft()
    }

    // Editor header: back, title field, delete.
    RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Controls.AbstractButton {
            id: backButton
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Back to notes")
            onClicked: {
                root.saveDraft();
                root.back();
            }
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: NoirUi.Icon {
                name: "chevron-left"
                tint: root.theme.foreground
            }
            background: Rectangle {
                radius: 14
                color: backButton.hovered ? root.theme.elevated : "transparent"
            }
        }

        Controls.TextField {
            id: titleField
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            maximumLength: 200
            selectByMouse: true
            Accessible.name: qsTr("Note title")
            font.family: "Inter"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            color: root.theme.foreground
            background: Item {}
            onTextChanged: saveTimer.restart()
            Keys.onEscapePressed: {
                root.saveDraft();
                root.back();
            }
            onActiveFocusChanged: {
                root.service.widgetTyping = activeFocus || bodyArea.activeFocus;
            }
        }

        Controls.AbstractButton {
            id: deleteButton
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Delete note")
            onClicked: root.confirmDelete = true
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: NoirUi.Icon {
                name: "trash-2"
                tint: root.theme.destructive
            }
            background: Rectangle {
                radius: 14
                color: deleteButton.hovered ? root.theme.elevated : "transparent"
            }
        }
    }

    // Delete confirmation in place.
    RowLayout {
        Layout.fillWidth: true
        visible: root.confirmDelete
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: qsTr("Delete this note?")
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 13
        }

        Controls.AbstractButton {
            id: confirmButton
            text: qsTr("Delete")
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Confirm delete note")
            onClicked: {
                root.service.invoke("delete", { id: root.noteId });
                root.confirmDelete = false;
                root.back();
            }
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Text {
                text: confirmButton.text
                textFormat: Text.PlainText
                color: root.theme.destructive
                font.family: "Inter"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            background: Item {}
        }

        Controls.AbstractButton {
            id: cancelButton
            text: qsTr("Cancel")
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Cancel delete note")
            onClicked: root.confirmDelete = false
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Text {
                text: cancelButton.text
                textFormat: Text.PlainText
                color: root.theme.mutedForeground
                font.family: "Inter"
                font.pixelSize: 12
            }
            background: Item {}
        }
    }

    // Inline save error; the editor stays open.
    Text {
        Layout.fillWidth: true
        visible: root.service.error !== ""
        text: root.service.error
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        color: root.theme.destructive
        font.family: "Inter"
        font.pixelSize: 12
    }

    Controls.TextArea {
        id: bodyArea
        Layout.fillWidth: true
        Layout.preferredHeight: 200
        Layout.fillHeight: true
        selectByMouse: true
        wrapMode: Text.WordWrap
        Accessible.name: qsTr("Note body")
        font.family: "Inter"
        font.pixelSize: 13
        color: root.theme.foreground
        background: Rectangle {
            radius: 8
            color: root.theme.background
            border.width: 1
            border.color: bodyArea.activeFocus ? root.theme.primary : root.theme.border
        }
        onTextChanged: {
            if (length > 20000) {
                remove(20000, length);
                return;
            }
            if (text !== root.loadedBody) {
                root.bodyDirty = true;
            }
            saveTimer.restart();
        }
        Keys.onEscapePressed: {
            root.saveDraft();
            root.back();
        }
        onActiveFocusChanged: {
            root.service.widgetTyping = activeFocus || titleField.activeFocus;
        }
    }
}
