import QtQuick

Item {
    id: root

    property var theme: null
    property var manager: null
    property bool active: false

    readonly property int value: manager ? manager.volume : 0
    readonly property bool muted: manager ? manager.muted : false

    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color dimColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color mainColor: muted ? dimColor : accentColor

    Row {
        anchors.centerIn: parent
        spacing: 12

        // Иконка (клик = mute)
        Rectangle {
            width: 42
            height: 42
            radius: 12
            anchors.verticalCenter: parent.verticalCenter
            color: muteMouse.containsMouse ? "#1A1A1A" : "transparent"

            Text {
                anchors.centerIn: parent
                text: root.muted ? "\uf026" : (root.value < 50 ? "\uf027" : "\uf028")
                font.family: "Font Awesome 6 Free Solid"
                font.pixelSize: 38
                color: root.mainColor
            }

            MouseArea {
                id: muteMouse
                anchors.fill: parent
                anchors.margins: -3
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.manager) root.manager.toggleMute()
            }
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
                    if (root.manager) root.manager.setVolume(x / width * 100)
                }

                onPressed: function(mouse) { seek(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) seek(mouse.x) }
                onWheel: function(wheel) {
                    if (root.manager) root.manager.changeVolume(wheel.angleDelta.y > 0 ? 5 : -5)
                }
            }
        }

        // Процент
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            horizontalAlignment: Text.AlignRight
            text: root.muted ? "MUTE" : root.value + "%"
            font.family: "Inter"
            font.pixelSize: 12
            font.weight: Font.Bold
            color: root.muted ? root.dimColor : root.textColor
        }
    }
}