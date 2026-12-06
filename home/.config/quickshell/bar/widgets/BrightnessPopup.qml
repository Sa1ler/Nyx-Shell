import QtQuick

Item {
    id: root

    property var theme: null
    property var manager: null
    property bool active: false

    readonly property int value: manager ? (manager.pending >= 0 ? manager.pending : manager.brightness) : 0
    readonly property bool isZero: value === 0

    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color dimColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color mainColor: isZero ? dimColor : accentColor

    Row {
        anchors.centerIn: parent
        spacing: 12

        // Иконка
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 42
            horizontalAlignment: Text.AlignHCenter
            text: "\uf185"
            font.family: "Font Awesome 6 Free Solid"
            font.pixelSize: 34
            color: root.mainColor
            opacity: root.isZero ? 0.6 : 1.0
        }

        // Ползунок
        Item {
            id: slider
            width: 120
            height: 42
            anchors.verticalCenter: parent.verticalCenter

            readonly property real frac: root.value / 100

            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 5
                radius: 2.5
                color: "#2A2A2A"

                Rectangle {
                    width: track.width * slider.frac
                    height: parent.height
                    radius: parent.radius
                    color: root.mainColor
                }

                Rectangle {
                    x: Math.max(0, Math.min(track.width - width, track.width * slider.frac - width / 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 12
                    radius: 6
                    color: root.mainColor
                }
            }

            MouseArea {
                anchors.fill: parent
                anchors.topMargin: -8
                anchors.bottomMargin: -8
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton

                function seek(x) {
                    if (root.manager) root.manager.setBrightness(x / width * 100)
                }

                onPressed: function(mouse) { seek(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) seek(mouse.x) }
                onWheel: function(wheel) {
                    if (root.manager) root.manager.changeBrightness(wheel.angleDelta.y > 0 ? 5 : -5)
                }
            }
        }

        // Процент
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            horizontalAlignment: Text.AlignRight
            text: root.value + "%"
            font.family: "Inter"
            font.pixelSize: 12
            font.weight: Font.Bold
            color: root.isZero ? root.dimColor : root.textColor
        }
    }
}