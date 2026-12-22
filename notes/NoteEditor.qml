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
    property bool bodyDirty: false
    property string loadedBody: ""
    property bool savedRecently: false

    readonly property var note: {
        const rows = service.snapshot?.notes ?? [];
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].id === noteId) {
                return rows[i];
            }
        }
        return null;
    }

    spacing: 10

    function loadDraft(): void {
        if (root.noteId < 0) {
            return;
        }
        // The list snapshot carries previews only; fetch the full body.
        titleField.text = root.note?.title ?? "";
        bodyArea.text = "";
        savedRecently = false;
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
        savedRecently = true;
    }

    onNoteIdChanged: {
        confirmDelete = false;
        bodyDirty = false;
        savedRecently = false;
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
        Layout.minimumHeight: 32
        spacing: 8

        Controls.AbstractButton {
            id: backButton
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            padding: 0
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
            contentItem: Item {
                NoirUi.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    name: "chevron-left"
                    tint: root.theme.foreground
                }
            }
            background: Rectangle {
                radius: 8
                color: backButton.hovered ? root.theme.surface : "transparent"
                border.width: backButton.visualFocus ? 2 : 0
                border.color: root.theme.primary
            }
        }

        Controls.TextField {
            id: titleField
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            leftPadding: 4
            rightPadding: 4
            verticalAlignment: TextInput.AlignVCenter
            maximumLength: 200
            selectByMouse: true
            placeholderText: qsTr("Untitled")
            placeholderTextColor: root.theme.faintForeground
            Accessible.name: qsTr("Note title")
            font.family: "Inter"
            font.pixelSize: 16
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
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            padding: 0
            focusPolicy: Qt.StrongFocus
            Accessible.name: qsTr("Delete note")
            onClicked: root.confirmDelete = true
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
            contentItem: Item {
                NoirUi.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    name: "trash-2"
                    tint: root.theme.destructive
                }
            }
            background: Rectangle {
                radius: 8
                color: root.confirmDelete
                    ? Qt.alpha(root.theme.primary, 0.15)
                    : (deleteButton.hovered ? root.theme.surface : "transparent")
                border.width: deleteButton.visualFocus ? 2 : 0
                border.color: root.theme.primary
            }
        }
    }

    // Inline save error; the editor stays open.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        visible: root.service.error !== ""
        radius: 8
        color: root.theme.surface
        border.width: 1
        border.color: root.theme.border

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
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
                font.pixelSize: 12
            }
        }
    }

    Controls.TextArea {
        id: bodyArea
        Layout.fillWidth: true
        Layout.preferredHeight: 168
        Layout.fillHeight: true
        padding: 12
        selectByMouse: true
        wrapMode: Text.WordWrap
        placeholderText: qsTr("Write a note...")
        placeholderTextColor: root.theme.faintForeground
        Accessible.name: qsTr("Note body")
        font.family: "Inter"
        font.pixelSize: 14
        color: root.theme.foreground
        opacity: root.confirmDelete ? 0.5 : 1.0
        background: Rectangle {
            radius: 8
            color: root.theme.surface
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

    // Delete confirmation in place.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        visible: root.confirmDelete
        radius: 8
        color: root.theme.surface
        border.width: 1
        border.color: root.theme.border

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: qsTr("Delete this note?")
                textFormat: Text.PlainText
                color: root.theme.foreground
                font.family: "Inter"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Controls.AbstractButton {
                id: cancelButton
                text: qsTr("Cancel")
                padding: 0
                leftPadding: 8
                rightPadding: 8
                Layout.preferredHeight: 30
                focusPolicy: Qt.StrongFocus
                Accessible.name: qsTr("Cancel delete note")
                onClicked: root.confirmDelete = false
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                contentItem: Text {
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: cancelButton.text
                    textFormat: Text.PlainText
                    color: root.theme.mutedForeground
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
                background: Rectangle {
                    radius: 6
                    color: cancelButton.hovered ? root.theme.elevated : "transparent"
                }
            }

            Controls.AbstractButton {
                id: confirmButton
                text: qsTr("Delete")
                padding: 0
                leftPadding: 12
                rightPadding: 12
                Layout.preferredHeight: 30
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
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: confirmButton.text
                    textFormat: Text.PlainText
                    color: root.theme.destructive
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                background: Rectangle {
                    radius: 6
                    color: confirmButton.hovered
                        ? Qt.alpha(root.theme.primary, 0.25)
                        : Qt.alpha(root.theme.primary, 0.15)
                }
            }
        }
    }

    // Footer: save status and character count.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 20
        visible: !root.confirmDelete
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: saveTimer.running ? qsTr("Saving...") : (root.savedRecently ? qsTr("Saved just now") : "")
            textFormat: Text.PlainText
            color: root.theme.faintForeground
            font.family: "Inter"
            font.pixelSize: 12
        }

        Text {
            text: qsTr("%1 / 20000").arg(bodyArea.text.length)
            textFormat: Text.PlainText
            color: root.theme.faintForeground
            font.family: "JetBrains Mono"
            font.pixelSize: 12
        }
    }
}
