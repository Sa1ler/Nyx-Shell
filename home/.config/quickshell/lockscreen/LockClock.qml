import QtQuick
import QtQuick.Effects
import Quickshell

// Цифры падают по очереди с отскоком, затем растягивается черта и появляется дата
Column {
    id: root

    property int size: 140
    property real intro: 1
    property color accent: "#5B9BFF"
    readonly property string time: Qt.formatTime(clock.date, "HHmm")

    // Локальный прогресс 0..1 для элемента, стартующего в точке start
    function stage(start) { return Math.max(0, Math.min(1, (intro - start) / 0.4)) }
    function bounce(p) { var q = p - 1; return 1 + q * q * (2.7 * q + 1.7) }

    spacing: size * 0.08
    layer.enabled: true
    layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: 0.45; shadowBlur: 0.8; shadowVerticalOffset: 6 }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    component Digit: Item {
        id: digit
        property int value: 0
        property int order: 0
        property color tint: "white"
        readonly property real p: root.stage(order * 0.08)
        width: root.size * 0.66
        height: root.size * 1.15
        opacity: Math.min(1, p * 2)
        transform: Translate { y: (root.bounce(digit.p) - 1) * root.size }

        // Старая цифра уплывает вверх, новая въезжает снизу — без прокрутки всего ряда
        property int shownValue: value
        property int oldValue: value
        property real flip: 1
        onValueChanged: { oldValue = shownValue; shownValue = value; roll.restart() }
        NumberAnimation { id: roll; target: digit; property: "flip"; from: 0; to: 1; duration: 750; easing.type: Easing.InOutQuart }
        Item {
            anchors.fill: parent
            clip: true
            Repeater {
                model: 2
                Text {
                    required property int index
                    width: digit.width; height: digit.height
                    y: (index - digit.flip) * digit.height
                    opacity: index ? digit.flip : 1 - digit.flip
                    text: index ? digit.shownValue : digit.oldValue
                    color: digit.tint
                    font.family: "Rubik"; font.weight: Font.Bold; font.pixelSize: root.size
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        Digit { order: 0; value: Number(root.time[0]) }
        Digit { order: 1; value: Number(root.time[1]) }
        Item {
            width: root.size * 0.34
            height: root.size * 1.15
            Column {
                anchors.centerIn: parent
                spacing: root.size * 0.18
                Repeater {
                    model: 2
                    Rectangle {
                        width: root.size * 0.11; height: width; radius: width * 0.3
                        color: root.accent
                        scale: root.stage(0.3)
                        rotation: 45 + (1 - root.stage(0.3)) * 180
                    }
                }
            }
        }
        Digit { order: 3; value: Number(root.time[2]); tint: Qt.lighter(root.accent, 1.2) }
        Digit { order: 4; value: Number(root.time[3]); tint: Qt.lighter(root.accent, 1.2) }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.size * 2.2 * root.stage(0.4)
        height: 3; radius: 2
        color: root.accent
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.locale("ru_RU").toString(clock.date, "dddd, d MMMM")
        color: "white"
        opacity: root.stage(0.55)
        font.family: "Rubik"
        font.pixelSize: root.size * 0.17
        font.letterSpacing: 1 + (1 - root.stage(0.55)) * 12
    }
}
