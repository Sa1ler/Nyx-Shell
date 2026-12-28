import QtQuick
import Quickshell

// Цифровые часы: перелистывающиеся цифры, дата под ними
Item {
    id: root
    property var theme: null
    property var config: null
    readonly property var o: config && config.options ? config.options : ({})

    readonly property color text: theme?.colors?.textPrimary ?? "#FFFFFF"
    readonly property color dim: theme?.colors?.textSecondary ?? "#888888"
    readonly property color accent: theme?.colors?.accent ?? "#5B9BFF"

    readonly property bool stacked: o.layout === "Столбиком"
    readonly property bool seconds: o.seconds ?? false
    readonly property bool tiles: o.style === "Плитки"
    readonly property bool date: o.date ?? true
    readonly property string family: o.font === "Антиква" ? "serif" : o.font === "Моно" ? "monospace" : "sans-serif"
    readonly property real tall: (o.tall ?? 100) / 100

    SystemClock { id: clock; precision: root.seconds ? SystemClock.Seconds : SystemClock.Minutes }

    function two(n) { return (n < 10 ? "0" : "") + n }
    readonly property string hh: two(o.format === "12 ч" ? (clock.hours % 12 || 12) : clock.hours)
    readonly property string mm: two(clock.minutes)
    readonly property string ss: two(clock.seconds)

    // Кегль подбирается под размер виджета
    readonly property real unitsW: (stacked ? 1.3 : (seconds ? 4.5 : 2.9)) + (tiles ? (stacked ? 0.3 : 0.6) : 0)
    readonly property real unitsH: (stacked ? (seconds ? 2.8 : 1.9) : 1.0) * tall + (date ? 0.42 : 0) + (tiles ? (stacked ? 0.6 : 0.25) : 0)
    readonly property real fs: Math.max(8, Math.min(width * 0.92 / unitsW, height * 0.9 / unitsH) * (o.size ?? 80) / 80 * 0.95)

    component Digit: Item {
        id: d
        property string ch: "0"
        property color ink: root.text
        property string shown
        property string prev
        property real t: 1
        width: root.fs * 0.62
        height: root.fs * 1.05
        clip: true
        onChChanged: { prev = shown; shown = ch; if (prev) flip.restart() }
        Component.onCompleted: shown = ch
        NumberAnimation { id: flip; target: d; property: "t"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }

        Repeater {
            model: 2
            Text {
                required property int index
                width: d.width; height: d.height
                y: (index - d.t) * d.height
                opacity: index ? d.t : 1 - d.t
                text: index ? d.shown : d.prev
                color: d.ink
                font { family: root.family; pixelSize: Math.round(root.fs); weight: root.o.weight ?? 700 }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    component Pair: Item {
        id: pair
        property string value
        property color ink: root.text
        readonly property real padX: root.tiles ? root.fs * 0.14 : 0
        readonly property real padY: root.tiles ? root.fs * 0.1 : 0
        width: digits.width + padX * 2
        height: digits.height + padY * 2

        // плитка в тон цифрам с линией перегиба, как на перекидных часах
        Rectangle {
            visible: root.tiles
            anchors.fill: parent
            radius: root.fs * 0.22
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(pair.ink, 0.17) }
                GradientStop { position: 0.5; color: Qt.alpha(pair.ink, 0.11) }
                GradientStop { position: 1; color: Qt.alpha(pair.ink, 0.07) }
            }
        }
        Row {
            id: digits
            anchors.centerIn: parent
            Digit { ch: pair.value.charAt(0); ink: pair.ink }
            Digit { ch: pair.value.charAt(1); ink: pair.ink }
        }
        Rectangle {
            visible: root.tiles
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: Math.max(1, root.fs * 0.012)
            color: Qt.rgba(0, 0, 0, 0.45)
        }
    }

    component Colon: Item {
        width: root.fs * 0.3
        height: root.fs * (root.tiles ? 1.25 : 1.05)
        // с включёнными секундами двоеточие «дышит»
        opacity: root.seconds && clock.seconds % 2 ? 0.35 : 1
        Behavior on opacity { NumberAnimation { duration: 400 } }
        Column {
            anchors.centerIn: parent
            spacing: root.fs * 0.2
            Repeater {
                model: 2
                Rectangle { width: root.fs * 0.09; height: width; radius: width / 2; color: root.accent }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: root.fs * 0.06

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: time.width
            height: time.height * root.tall

            Grid {
                id: time
                columns: root.stacked ? 1 : 5
                rowSpacing: root.tiles ? root.fs * 0.1 : 0
                horizontalItemAlignment: Grid.AlignHCenter
                transform: Scale { yScale: root.tall }

                Pair { value: root.hh }
                Colon { visible: !root.stacked }
                Pair { value: root.mm; ink: (root.o.tint ?? true) ? root.accent : root.text }
                Colon { visible: !root.stacked && root.seconds }
                Pair { value: root.ss; visible: root.seconds; ink: root.dim }
            }
        }

        Rectangle {
            visible: root.date
            anchors.horizontalCenter: parent.horizontalCenter
            width: dateText.implicitWidth
            height: dateText.font.pixelSize * 2
            color: "transparent"
            Text {
                id: dateText
                anchors.centerIn: parent
                text: clock.date.toLocaleDateString(Qt.locale("ru_RU"), "dddd, d MMMM")
                color: root.dim
                font { family: root.family; weight: Font.Medium; pixelSize: Math.max(8, Math.round(Math.min(root.fs * 0.15, root.width / 22))) }
            }
        }
    }
}
