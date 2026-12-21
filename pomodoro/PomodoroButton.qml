pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import Qt5Compat.GraphicalEffects

Controls.Button {
    id: button
    required property var theme
    property string iconName: ""
    property int iconSize: 13
    property bool emphasized: false
    property bool selected: false
    readonly property color fgColor: button.emphasized
        ? button.theme.onPrimary
        : button.selected ? button.theme.primary : button.theme.foreground
    font.family: "Inter"
    font.pixelSize: 13
    font.weight: Font.Medium
    implicitHeight: 36
    leftPadding: 10
    rightPadding: 10
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
    contentItem: Item {
        implicitWidth: labelRow.implicitWidth
        implicitHeight: labelRow.implicitHeight
        opacity: button.enabled ? 1 : 0.5

        Row {
            id: labelRow
            anchors.centerIn: parent
            spacing: 5

            Item {
                visible: button.iconName !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: button.iconSize
                height: button.iconSize

                Image {
                    id: iconSource
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: button.iconSize
                    sourceSize.height: button.iconSize
                    smooth: true
                    source: button.iconName !== ""
                        ? Qt.resolvedUrl("noir-ui/icons/" + button.iconName + ".svg")
                        : ""
                    visible: false
                }

                Rectangle {
                    id: iconTint
                    anchors.fill: parent
                    color: button.fgColor
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: iconTint
                    maskSource: iconSource
                    visible: iconSource.status === Image.Ready
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: button.text
                font: button.font
                textFormat: Text.PlainText
                color: button.fgColor
            }
        }
    }
    background: Rectangle {
        radius: 6
        color: button.emphasized ? button.theme.primary : button.selected ? Qt.alpha(button.theme.primary, 0.15) : button.hovered ? button.theme.border : button.theme.elevated
        border.width: button.visualFocus ? 2 : 0
        border.color: button.emphasized ? button.theme.onPrimary : button.theme.primary
    }
}
