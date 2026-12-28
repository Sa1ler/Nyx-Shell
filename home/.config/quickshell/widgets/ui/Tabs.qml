import QtQuick

// Переключатель вариантов с плашкой, переезжающей к выбранному
Rectangle {
    id: tabs
    property var pal
    property var values: []
    property string current: ""
    signal picked(string value, int index)

    readonly property int at: Math.max(0, values.indexOf(current))
    readonly property real cellW: (width - 6) / Math.max(1, values.length)

    height: 34
    radius: height / 2
    color: pal.fill

    // два «хвоста» с разной скоростью: плашка тянется как капля
    property real lead: at * cellW
    property real tail: at * cellW
    Behavior on lead { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
    Behavior on tail { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

    Rectangle {
        x: 3 + Math.min(tabs.lead, tabs.tail)
        y: 3
        width: tabs.cellW + Math.abs(tabs.lead - tabs.tail)
        height: parent.height - 6
        radius: height / 2
        color: tabs.pal.hover
        border { width: 1; color: tabs.pal.line }
    }
    Repeater {
        model: tabs.values
        Item {
            id: cell
            required property var modelData
            required property int index
            x: 3 + index * tabs.cellW
            width: tabs.cellW
            height: tabs.height

            Text {
                anchors.centerIn: parent
                text: cell.modelData
                color: tabs.at === cell.index ? tabs.pal.text : ma.containsMouse ? tabs.pal.text : tabs.pal.dim
                scale: ma.pressed ? 0.92 : 1
                font { pixelSize: 12; weight: Font.DemiBold }
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 140 } }
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tabs.picked(cell.modelData, cell.index)
            }
        }
    }
}
