import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var soundManager: null

    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    Behavior on accentColor { ColorAnimation { duration: 500 } }

    readonly property string time: Qt.formatTime(clock.date, "hh:mm")

    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: root.visible
    }

    FontMetrics {
        id: metrics
        font.pixelSize: 16
        font.weight: Font.Bold
        font.family: "Inter"
    }

    // ===== Цифра: прежняя уплывает вверх, новая поднимается снизу =====
    component Digit: Item {
        id: digit

        property string value: ""
        property int delay: 0

        property string shown: ""
        property string previous: ""
        property real progress: 1     // 0 -> 1: ход смены
        property real glow: 0         // новая цифра вспыхивает акцентом и остывает
        property bool ready: false

        // Одна ширина у всех цифр, чтобы часы не «дрожали»
        width: Math.ceil(metrics.advanceWidth("0"))
        height: Math.ceil(metrics.height)
        clip: true

        Component.onCompleted: { shown = value; ready = true }

        onValueChanged: {
            if (!ready) return
            previous = shown
            shown = value
            progress = 0
            glow = 1
            roll.restart()
        }

        SequentialAnimation {
            id: roll
            PauseAnimation { duration: digit.delay }
            NumberAnimation {
                target: digit; property: "progress"
                from: 0; to: 1; duration: 520
                easing.type: Easing.OutBack; easing.overshoot: 1.1
            }
            NumberAnimation {
                target: digit; property: "glow"
                to: 0; duration: 700; easing.type: Easing.InOutSine
            }
        }

        // Уходящая
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: -digit.progress * digit.height * 0.8
            text: digit.previous
            color: root.textColor
            opacity: Math.max(0, 1 - digit.progress * 1.4)
            scale: 1 - digit.progress * 0.35
            font: metrics.font
        }

        // Новая
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (1 - digit.progress) * digit.height * 0.8
            text: digit.shown
            color: Qt.tint(root.textColor,
                           Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, digit.glow))
            opacity: Math.min(1, digit.progress * 1.4)
            scale: 0.65 + digit.progress * 0.35
            font: metrics.font
        }
    }

    Row {
        id: face
        anchors.centerIn: parent

        // Задержки дают волну справа налево, когда меняется сразу несколько цифр
        Digit { value: root.time.charAt(0); delay: 180 }
        Digit { value: root.time.charAt(1); delay: 120 }

        // ----- Разделитель: две точки акцентного цвета -----
        Item {
            width: 9
            height: Math.ceil(metrics.height)

            Column {
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: 2

                    Rectangle {
                        width: 3
                        height: 3
                        radius: 1.5
                        color: root.accentColor
                    }
                }
            }
        }

        Digit { value: root.time.charAt(3); delay: 60 }
        Digit { value: root.time.charAt(4) }
    }
}
