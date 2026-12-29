import QtQuick

// Подпись и значение сверху, дорожка с круглой ручкой снизу.
// Двойной клик — сброс, колесо — шаг
Item {
    id: sl
    property var pal
    property string label: ""
    property real value: 0
    property real min: 0
    property real max: 1
    property real step: 1
    property var reset: undefined
    property string shown: Math.round(value * 100) / 100
    signal moved(real v)

    implicitHeight: 46
    height: implicitHeight
    readonly property real ratio: max > min ? Math.max(0, Math.min(1, (value - min) / (max - min))) : 0

    function set(raw) {
        const v = Math.max(min, Math.min(max, Math.round(raw / step) * step))
        if (Math.abs(v - value) > 0.0001) moved(v)
    }
    function pick(px) { set(min + (px - 8) / (width - 16) * (max - min)) }

    Text { x: 2; y: 2; text: sl.label; color: sl.pal.dim; font.pixelSize: 12 }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 2; y: 2
        text: sl.shown; color: sl.pal.text
        font { pixelSize: 12; weight: Font.DemiBold; features: ({ tnum: 1 }) }
    }
    Rectangle {
        id: track
        x: 8; y: 32
        width: parent.width - 16; height: 6; radius: 3
        color: sl.pal.hover
        Rectangle { width: knob.x + knob.width / 2; height: 6; radius: 3; color: sl.pal.accent }
        Rectangle {
            id: knob
            width: 16; height: 16; radius: 8
            x: track.width * sl.ratio - 8; y: -5
            color: sl.pal.text
            border { width: 4; color: sl.pal.accent }
            // ореол под пальцем
            Rectangle {
                anchors.centerIn: parent
                width: 30; height: 30; radius: 15; z: -1
                color: Qt.alpha(sl.pal.accent, 0.25)
                scale: ma.pressed ? 1 : ma.containsMouse ? 0.85 : 0
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }
            scale: ma.pressed ? 1.3 : ma.containsMouse ? 1.15 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            Behavior on x { enabled: !ma.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: pressed
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => sl.pick(mouse.x)
        onPositionChanged: mouse => { if (pressed) sl.pick(mouse.x) }
        onDoubleClicked: if (sl.reset !== undefined) sl.moved(sl.reset)
        onWheel: wheel => {
            if (wheel.modifiers & Qt.ControlModifier) sl.set(sl.value + (wheel.angleDelta.y > 0 ? sl.step : -sl.step))
            else wheel.accepted = false
        }
    }
}
