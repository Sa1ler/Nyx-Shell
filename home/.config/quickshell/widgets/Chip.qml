import QtQuick
import Quickshell.Widgets

// Кнопка из SettingsPopup: пружинит и пускает волну из точки нажатия
Rectangle {
    id: chip
    property var pal
    property string icon: ""
    property string label: ""
    property bool highlighted: false
    property bool soft: false
    property color tint: pal.accent
    signal clicked()

    readonly property color fg: highlighted ? pal.ink : soft ? tint : pal.text

    implicitHeight: 32
    implicitWidth: row.implicitWidth + 24
    radius: height / 2
    scale: ma.pressed ? 0.94 : 1
    color: highlighted ? (ma.containsMouse ? Qt.lighter(tint, 1.1) : tint)
         : soft ? Qt.rgba(tint.r, tint.g, tint.b, ma.containsMouse ? 0.22 : 0.12)
         : ma.containsMouse ? pal.hover : pal.fill
    border { width: highlighted || soft ? 0 : 1; color: pal.line }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
    Behavior on color { ColorAnimation { duration: 180 } }

    ClippingRectangle {
        anchors.fill: parent
        radius: chip.radius
        color: "transparent"
        Rectangle {
            id: wave
            property real cx: 0
            property real cy: 0
            property real size: 0
            x: cx - size / 2; y: cy - size / 2
            width: size; height: size; radius: size / 2
            color: chip.highlighted ? "#FFFFFF" : chip.tint
            opacity: 0
        }
    }
    ParallelAnimation {
        id: ripple
        NumberAnimation { target: wave; property: "size"; from: 0; to: chip.width * 2.4; duration: 450; easing.type: Easing.OutCubic }
        NumberAnimation { target: wave; property: "opacity"; from: 0.45; to: 0; duration: 450 }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: chip.icon !== "" && chip.label !== "" ? 7 : 0
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.icon
            color: chip.fg
            font { pixelSize: 12; family: "CaskaydiaCove Nerd Font" }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: chip.label
            color: chip.fg
            font { pixelSize: 12; weight: Font.DemiBold }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => { wave.cx = mouse.x; wave.cy = mouse.y; ripple.restart() }
        onClicked: chip.clicked()
    }
}
