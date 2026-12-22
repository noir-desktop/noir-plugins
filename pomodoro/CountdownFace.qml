pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var service
    required property var theme
    property int diameter: 220
    implicitWidth: diameter
    implicitHeight: diameter

    Canvas {
        id: ring
        anchors.fill: parent
        antialiasing: true
        readonly property real progress: root.service.progress
        readonly property color accent: root.theme.primary
        readonly property color track: root.theme.border
        onProgressChanged: requestPaint()
        onAccentChanged: requestPaint()
        onTrackChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const start = -Math.PI / 2;
            ctx.lineWidth = 5;
            ctx.lineCap = "round";
            ctx.strokeStyle = track;
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, width / 2 - 6, 0, 2 * Math.PI);
            ctx.stroke();
            if (progress > 0) {
                ctx.strokeStyle = accent;
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, width / 2 - 6, start, start + progress * 2 * Math.PI);
                ctx.stroke();
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: root.diameter - 30
        spacing: 8
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.service.countdown
            font.family: "JetBrains Mono"
            font.pixelSize: Math.round(root.diameter * (text.length > 5 ? 0.16 : 0.2))
            font.weight: Font.Bold
            color: root.theme.primary
            Accessible.name: qsTr("Time remaining: %1").arg(text)
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.service.snapshot?.label || root.service.snapshot?.title || qsTr("Loading...")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: "Inter"
            font.pixelSize: root.diameter < 200 ? 12 : 13
            color: root.theme.mutedForeground
        }
    }
}
