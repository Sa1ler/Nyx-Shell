import QtQuick

// Строка с тумблером, нажимается целиком
Rectangle {
    id: line
    property var pal
    property string label: ""
    property bool checked: false
    signal clicked()

    height: 36
    radius: height / 2
    color: ma.containsMouse ? pal.fill : "transparent"
    scale: ma.pressed ? 0.97 : 1
    Behavior on color { ColorAnimation { duration: 160 } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

    Text {
        anchors { left: parent.left; leftMargin: 4; right: track.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        text: line.label
        elide: Text.ElideRight
        color: line.pal.text
        font.pixelSize: 12
    }
    Rectangle {
        id: track
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: 40; height: 22; radius: 11
        scale: ma.containsMouse ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        color: line.checked ? line.pal.accent : line.pal.hover
        Behavior on color { ColorAnimation { duration: 220 } }

        Rectangle {
            width: ma.pressed ? 21 : 16
            height: 16; radius: 8
            anchors.verticalCenter: parent.verticalCenter
            x: line.checked ? parent.width - width - 3 : 3
            color: line.checked ? line.pal.ink : line.pal.text
            Behavior on width { NumberAnimation { duration: 120 } }
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            Behavior on color { ColorAnimation { duration: 200 } }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: line.clicked()
    }
}
