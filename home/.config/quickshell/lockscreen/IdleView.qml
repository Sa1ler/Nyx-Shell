import QtQuick
import QtQuick.Shapes

// Начальный экран: плавающие свечения, кольца, статус и подсказка внизу
Item {
    id: root

    property real intro: 0
    property color accent: "#5B9BFF"
    property real u: 1
    property bool menu: false
    property bool active: false
    property bool finger: false
    property real px: 0
    property real py: 0
    Behavior on px { SmoothedAnimation { velocity: 0.6 } }
    Behavior on py { SmoothedAnimation { velocity: 0.6 } }

    // При открытии меню всё уходит, остаётся чистый блюр
    opacity: menu ? 0 : 1
    visible: opacity > 0
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: root.menu ? 0 : 400 }
            NumberAnimation { duration: 650; easing.type: Easing.InOutSine }
        }
    }
    // Возвращается, мягко приближаясь
    scale: menu ? 1.12 : 1
    Behavior on scale { NumberAnimation { duration: 1000; easing.type: Easing.OutCubic } }

    component Glow: Shape {
        id: glow
        property real size: 900
        property color tint: root.accent
        width: size; height: size
        opacity: root.intro
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: glow.size / 2; centerY: glow.size / 2
                focalX: centerX; focalY: centerY
                centerRadius: glow.size / 2
                GradientStop { position: 0; color: Qt.alpha(glow.tint, 0.3) }
                GradientStop { position: 1; color: Qt.alpha(glow.tint, 0) }
            }
            PathRectangle { width: glow.size; height: glow.size }
        }
    }

    Glow {
        size: 1100 * root.u
        x: -size * 0.35 + root.px * 90
        y: root.height * 0.35
        SequentialAnimation on scale {
            running: root.active && !root.menu; loops: Animation.Infinite
            NumberAnimation { to: 1.25; duration: 5000; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 5000; easing.type: Easing.InOutSine }
        }
    }
    Glow {
        size: 900 * root.u
        x: root.width - size * 0.6
        y: -size * 0.3 - root.py * 70
        tint: Qt.hsla((root.accent.hslHue + 0.15) % 1, 0.7, 0.6, 1)
        SequentialAnimation on scale {
            running: root.active && !root.menu; loops: Animation.Infinite
            NumberAnimation { to: 0.8; duration: 4000; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.15; duration: 4000; easing.type: Easing.InOutSine }
        }
    }

    // Расходящиеся кольца в центре
    Repeater {
        model: 3
        Rectangle {
            required property int index
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: root.px * (14 + index * 12)
            anchors.verticalCenterOffset: root.py * (14 + index * 12)
            width: (240 + index * 170) * root.u * (0.6 + 0.4 * root.intro)
            height: width; radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(root.accent, 0.28 - index * 0.08)
            opacity: root.intro
        }
    }

    Text {
        id: hint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 56 * root.u
        text: root.finger ? "или начните вводить пароль" : "Начните вводить пароль"
        color: "white"; font.pixelSize: 15; font.letterSpacing: 2
        property real breath: 1
        opacity: root.intro * breath
        SequentialAnimation on breath {
            running: root.active && !root.menu; loops: Animation.Infinite
            NumberAnimation { to: 0.5; duration: 1800; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1800; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on anchors.bottomMargin {
            running: root.active && !root.menu; loops: Animation.Infinite
            NumberAnimation { to: 68 * root.u; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 56 * root.u; duration: 1200; easing.type: Easing.InOutSine }
        }
    }
}
