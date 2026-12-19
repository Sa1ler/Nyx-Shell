import QtQuick
import QtQuick.Shapes

// Новогодний декор острова: гирлянда по верхнему краю + игрушки под островом.
// Кладётся поверх контента внутрь notchContainer (anchors.fill: parent).
Item {
    id: root

    // Горизонтальные границы тела острова внутри контейнера (без «ушей»)
    property real bodyX: 12
    property real bodyWidth: width - 24
    property bool running: visible
    property bool showGarland: true
    property bool showBaubles: true

    // ===== Гирлянда =====
    readonly property int bulbCount: 13
    readonly property real sag: 3
    readonly property var bulbColors: ["#ff3b30", "#2f7bff", "#34d058"]
    property int step: 0

    // «Бегущие» огни: по очереди вспыхивает красная, зелёная и синяя группа
    Timer {
        interval: 650
        repeat: true
        running: root.running && root.showGarland
        onTriggered: root.step = (root.step + 1) % 3
    }

    Item {
        id: garland
        visible: root.showGarland
        x: root.bodyX + 6
        width: root.bodyWidth - 12
        height: 12

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "#3f7d49"
                strokeWidth: 1
                fillColor: "transparent"
                startX: 0
                startY: 0.5
                PathQuad {
                    x: garland.width
                    y: 0.5
                    controlX: garland.width / 2
                    controlY: 0.5 + root.sag * 2
                }
            }
        }

        Repeater {
            model: root.showGarland ? root.bulbCount : 0

            Item {
                id: bulb

                // точка на параболе провода: y = 4 * sag * t * (1 - t)
                readonly property real t: (index + 0.5) / root.bulbCount
                readonly property bool lit: (index + root.step) % 3 === 0
                readonly property color tint: root.bulbColors[index % 3]

                x: garland.width * t
                y: 0.5 + 4 * root.sag * t * (1 - t)

                // свечение
                Rectangle {
                    x: -6; y: -1
                    width: 12; height: 12
                    radius: 6
                    color: bulb.tint
                    opacity: bulb.lit ? 0.3 : 0
                    Behavior on opacity { NumberAnimation { duration: 320 } }
                }
                // цоколь
                Rectangle {
                    x: -1; y: 0
                    width: 2; height: 2
                    color: "#6b6b6b"
                }
                // колба
                Rectangle {
                    x: -2; y: 1.5
                    width: 4; height: 5
                    radius: 2
                    color: bulb.tint
                    opacity: bulb.lit ? 1.0 : 0.35
                    Behavior on opacity { NumberAnimation { duration: 320 } }
                }
            }
        }
    }

    // ===== Игрушки под островом =====
    readonly property var baubles: [
        { len: 5, d: 9,  c: "#e53935", s: "#ff9d98", p: 2100 },
        { len: 9, d: 8,  c: "#2f7bff", s: "#a9c8ff", p: 1800 },
        { len: 5, d: 10, c: "#f4b400", s: "#fff0a0", p: 2400 },
        { len: 8, d: 9,  c: "#2fbf5a", s: "#a8f0be", p: 1950 },
        { len: 5, d: 9,  c: "#d8dee6", s: "#ffffff", p: 2250 },
        { len: 9, d: 8,  c: "#e53935", s: "#ff9d98", p: 1700 }
    ]

    component Bauble: Item {
        id: b

        property real stringLength: 8
        property real diameter: 12
        property color tint: "#e53935"
        property color shine: "#ff9d98"
        property real swing: 4
        property int period: 2000

        width: diameter
        height: stringLength + 2 + diameter
        transformOrigin: Item.Top

        SequentialAnimation on rotation {
            loops: Animation.Infinite
            running: root.running
            NumberAnimation { from: -b.swing; to: b.swing; duration: b.period; easing.type: Easing.InOutSine }
            NumberAnimation { from: b.swing; to: -b.swing; duration: b.period; easing.type: Easing.InOutSine }
        }

        // нитка
        Rectangle {
            x: b.width / 2 - 0.5
            width: 1
            height: b.stringLength
            color: "#8c8c8c"
        }
        // золотая шапочка
        Rectangle {
            x: b.width / 2 - 1.5
            y: b.stringLength
            width: 3; height: 2
            radius: 1
            color: "#d4a62a"
        }
        // шар
        Rectangle {
            y: b.stringLength + 2
            width: b.diameter; height: b.diameter
            radius: b.diameter / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: b.shine }
                GradientStop { position: 0.55; color: b.tint }
                GradientStop { position: 1.0; color: Qt.darker(b.tint, 1.35) }
            }
        }
        // блик
        Rectangle {
            x: b.diameter * 0.22
            y: b.stringLength + 2 + b.diameter * 0.18
            width: b.diameter * 0.26; height: b.diameter * 0.18
            radius: height / 2
            color: "#ffffff"
            opacity: 0.6
            rotation: -30
        }
    }

    Repeater {
        model: root.showBaubles ? root.baubles.length : 0

        Bauble {
            readonly property var cfg: root.baubles[index]

            x: root.bodyX + root.bodyWidth * (0.1 + 0.8 * index / (root.baubles.length - 1)) - width / 2
            y: root.height - 1      // висят от нижней кромки острова

            stringLength: cfg.len
            diameter: cfg.d
            tint: cfg.c
            shine: cfg.s
            period: cfg.p
        }
    }
}
