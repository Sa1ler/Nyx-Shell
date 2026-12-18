import QtQuick
import QtQuick.Shapes

// Зимнее оформление острова:
//  - маленькая гирлянда по верхней кромке
//  - крошечные ёлочные игрушки, висящие под островом
//  - иней и мерцающие искорки на боковых стенках (форма острова не меняется)
// Ставится поверх контента острова и растягивается вместе с ним.
Item {
    id: root

    property bool active: false
    property real earRadius: 12
    // Радиус нижних углов острова (передаётся из DynamicIsland: root.animRadius)
    property real cornerRadius: 14

    // Реальный радиус углов с теми же ограничениями, что и в форме выреза
    readonly property real bodyR:
        Math.max(0, Math.min(cornerRadius, height - earRadius, (width - 2 * earRadius) / 2))
    // Длина вертикальной стенки (между ухом и скруглением)
    readonly property real wallSpan: Math.max(0, height - earRadius - bodyR)

    visible: opacity > 0
    opacity: active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutQuad } }

    // ===== Общие фазы анимаций =====
    property real phase: 0      // мерцание лампочек и искорок
    NumberAnimation on phase {
        from: 0; to: 1
        duration: 3000
        loops: Animation.Infinite
        running: root.visible
    }

    property real sway: 0       // покачивание игрушек
    NumberAnimation on sway {
        from: 0; to: 1
        duration: 6000
        loops: Animation.Infinite
        running: root.visible
    }

    // ===== Параметры гирлянды (мелкая) =====
    readonly property int swags: 7
    readonly property int perSwag: 2
    readonly property real wireY: 0.8
    readonly property real sag: 2

    readonly property real x0: earRadius + 5
    readonly property real x1: width - earRadius - 5
    readonly property real swagW: Math.max(1, (x1 - x0) / swags)

    readonly property var palette: ["#3D8BFF", "#FF3B4E", "#2ED573", "#FFC24A"]

    readonly property string wireSvg: {
        var s = "M " + x0 + " " + wireY
        for (var i = 0; i < swags; i++) {
            var a = x0 + i * swagW
            var b = a + swagW
            s += " Q " + ((a + b) / 2) + " " + (wireY + 2 * sag) + " " + b + " " + wireY
        }
        return s
    }

    // Искорка-блик (маленький четырёхлучевой крестик)
    component Sparkle: Item {
        property real level: 0
        width: 0
        height: 0
        opacity: level
        scale: 0.5 + 0.5 * level

        Rectangle { x: -4; y: -4; width: 8; height: 8; radius: 4; color: "#9FD4FF"; opacity: 0.18 }
        Rectangle { x: -3; y: -0.5; width: 6; height: 1; radius: 0.5; color: "#E3F4FF" }
        Rectangle { x: -0.5; y: -3; width: 1; height: 6; radius: 0.5; color: "#E3F4FF" }
    }

    // ===== Гирлянда сверху =====
    Item {
        id: garland
        width: root.width
        height: 9

        y: root.active ? 0 : -9
        Behavior on y { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

        Shape {
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "#3C7A58"
                strokeWidth: 1
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathSvg { path: root.wireSvg }
            }
        }

        Repeater {
            model: root.swags * root.perSwag

            delegate: Item {
                id: bulb

                required property int index

                readonly property int swagIndex: Math.floor(index / root.perSwag)
                readonly property real t: ((index % root.perSwag) + 1) / (root.perSwag + 1)
                readonly property color tint: root.palette[index % 4]
                readonly property real glow:
                    0.55 + 0.45 * (0.5 + 0.5 * Math.sin(2 * Math.PI * root.phase + (index % 4) * Math.PI / 2))

                x: root.x0 + (swagIndex + t) * root.swagW
                y: root.wireY + 4 * root.sag * t * (1 - t)

                // Свечение
                Rectangle {
                    x: -5; y: -2
                    width: 10; height: 10
                    radius: 5
                    color: Qt.rgba(bulb.tint.r, bulb.tint.g, bulb.tint.b, 0.18 * bulb.glow)
                }

                // Цоколь
                Rectangle {
                    x: -1; y: 0
                    width: 2; height: 1.4
                    radius: 0.4
                    color: "#3A4A40"
                }

                // Колба
                Rectangle {
                    x: -1.7; y: 1.1
                    width: 3.4; height: 4.2
                    radius: 1.7
                    color: bulb.tint
                    opacity: 0.55 + 0.45 * bulb.glow
                }

                // Блик
                Rectangle {
                    x: -1; y: 1.7
                    width: 0.8; height: 1.1
                    radius: 0.4
                    color: "#FFFFFF"
                    opacity: 0.55 * bulb.glow
                }
            }
        }
    }

    // ===== Боковые стороны: тонкий иней вдоль стенок =====
    Repeater {
        model: 2

        delegate: Rectangle {
            required property int index

            x: index === 0 ? root.earRadius + 1 : root.width - root.earRadius - 2.5
            y: root.earRadius
            width: 1.5
            height: root.wallSpan
            visible: height > 2

            gradient: Gradient {
                GradientStop { position: 0.0; color: "#66A9D4F0" }
                GradientStop { position: 1.0; color: "#00A9D4F0" }
            }
        }
    }

    // ===== Боковые стороны: мерцающие искорки на кромке =====
    Repeater {
        model: 6

        delegate: Sparkle {
            required property int index

            readonly property bool rightSide: index % 2 === 1
            readonly property int k: Math.floor(index / 2)
            readonly property real frac: [0.5, 0.2, 0.8][k]
            readonly property real minSpan: [0, 40, 40][k]

            x: rightSide ? root.width - root.earRadius : root.earRadius
            y: root.earRadius + root.wallSpan * frac
            visible: root.wallSpan >= minSpan

            level: Math.pow(Math.max(0, Math.sin(2 * Math.PI * (root.phase + index * 0.17))), 4)
        }
    }

    // ===== Ёлочные игрушки под островом =====
    readonly property int ornaments: 7
    readonly property var ornamentColors: ["#E5384B", "#3D8BFF", "#E8C25A", "#2ED573", "#C9D6E4"]

    readonly property real ornX0: earRadius + bodyR + 8
    readonly property real ornX1: width - earRadius - bodyR - 8

    Repeater {
        model: root.ornaments

        delegate: Item {
            id: orn

            required property int index

            readonly property real len: 3 + ((index * 2) % 3) * 2.5       // длина нити
            readonly property real d: 5.6 + (index % 3) * 0.8             // диаметр шарика
            readonly property bool drop: index % 4 === 3                  // иногда "капелька"
            readonly property color tint: root.ornamentColors[index % 5]

            x: root.ornX0 + (index + 0.5) / root.ornaments * Math.max(0, root.ornX1 - root.ornX0)
            y: root.height - 0.5
            width: 0
            height: len + d * 1.4

            transformOrigin: Item.Top
            rotation: 5 * Math.sin(2 * Math.PI * root.sway + index * 0.9)

            // Игрушки по очереди "отвисают" при включении
            property real appear: root.active ? 1 : 0
            Behavior on appear {
                SequentialAnimation {
                    PauseAnimation { duration: root.active ? 250 + orn.index * 80 : 0 }
                    NumberAnimation { duration: 550; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
            }
            scale: Math.max(0, appear)

            // Нить
            Rectangle {
                x: -0.4; y: 0
                width: 0.8; height: orn.len
                color: "#9AAFC2"
                opacity: 0.7
            }

            // Золотой колпачок
            Rectangle {
                x: -1.4; y: orn.len - 0.6
                width: 2.8; height: 1.6
                radius: 0.5
                color: "#D9B45A"
            }

            // Корпус игрушки
            Rectangle {
                x: -orn.d / 2
                y: orn.len + 0.8
                width: orn.d
                height: orn.drop ? orn.d * 1.4 : orn.d
                radius: orn.d / 2
                color: orn.tint

                // Блик
                Rectangle {
                    x: parent.width * 0.2
                    y: parent.width * 0.2
                    width: Math.max(1, parent.width * 0.22)
                    height: Math.max(1, parent.width * 0.3)
                    radius: width / 2
                    color: "#FFFFFF"
                    opacity: 0.6
                }
            }
        }
    }
}
