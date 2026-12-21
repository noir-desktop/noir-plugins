pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls

Controls.Button {
    id: button
    required property var theme
    property bool emphasized: false
    property bool selected: false
    font.family: "Inter"
    font.pixelSize: 13
    font.weight: Font.Medium
    implicitHeight: 36
    leftPadding: 12
    rightPadding: 12
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
    contentItem: Text {
        text: button.text
        font: button.font
        textFormat: Text.PlainText
        color: button.emphasized ? button.theme.onPrimary : button.selected ? button.theme.primary : button.theme.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        opacity: button.enabled ? 1 : 0.5
    }
    background: Rectangle {
        radius: 6
        color: button.emphasized ? button.theme.primary : button.selected ? Qt.alpha(button.theme.primary, 0.15) : button.hovered ? button.theme.border : button.theme.elevated
        border.width: button.visualFocus ? 2 : 0
        border.color: button.emphasized ? button.theme.onPrimary : button.theme.primary
    }
}
