import QtQuick

// Общая подложка панелей: мягкая тень, лёгкий градиент и блик по кромке
Item {
    id: surface
    property color color: "#141418"
    property color line: "#22FFFFFF"
    property real radius: 24

    Repeater {
        model: 8
        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: -(index + 1) * 3
            anchors.topMargin: -(index + 1) * 3 + 8
            anchors.bottomMargin: -(index + 1) * 3 - 8
            radius: surface.radius + (index + 1) * 3
            color: "transparent"
            border { width: 3; color: Qt.rgba(0, 0, 0, 0.09 * (1 - index / 8)) }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: surface.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(surface.color, 1.22) }
            GradientStop { position: 0.35; color: surface.color }
        }
        border { width: 1; color: surface.line }
    }
}
