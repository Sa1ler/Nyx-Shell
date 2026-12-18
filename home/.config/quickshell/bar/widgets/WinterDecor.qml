import QtQuick
import QtQuick.Shapes

// Зимнее оформление острова: гирлянда по верхней кромке и шапка Санты слева.
// Ставится поверх контента острова и растягивается вместе с ним.
Item {
    id: root

    property bool active: false
    property real earRadius: 12

    visible: opacity > 0
    opacity: active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutQuad } }

    // ===== Параметры гирлянды =====
    // Количество провисаний и лампочек постоянно, поэтому при смене размера
    // острова гирлянда плавно растягивается, а не перестраивается
    readonly property int swags: 6
    readonly property int perSwag: 3
    readonly property real wireY: 1
    readonly property real sag: 3

    // Гирлянда начинается правее шапки и заканчивается у правого уха
    readonly property real x0: earRadius + 8
    readonly property real x1: width - earRadius - 5
    readonly property real swagW: Math.max(1, (x1 - x0) / swags)

    readonly property var palette: ["#3D8BFF", "#FF3B4E", "#2ED573"]   // синий, красный, зелёный

    // Одна общая фаза: цвета по очереди мягко разгораются и затухают
    property real phase: 0
    NumberAnimation on phase {
        from: 0; to: 1
        duration: 3000
        loops: Animation.Infinite
        running: root.visible
    }

    // Провод: цепочка парабол от x0 до x1
    readonly property string wireSvg: {
        var s = "M " + x0 + " " + wireY
        for (var i = 0; i < swags; i++) {
            var a = x0 + i * swagW
            var b = a + swagW
            s += " Q " + ((a + b) / 2) + " " + (wireY + 2 * sag) + " " + b + " " + wireY
        }
        return s
    }

    // ===== Гирлянда =====
    Item {
        id: garland
        width: root.width
        height: 14

        // Появляется, выезжая сверху
        y: root.active ? 0 : -14
        Behavior on y { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

        Shape {
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "#3C7A58"
                strokeWidth: 1.2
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
                readonly property color tint: root.palette[index % 3]
                readonly property real glow:
                    0.55 + 0.45 * (0.5 + 0.5 * Math.sin(2 * Math.PI * root.phase + (index % 3) * 2.0944))

                // Лампочка висит на проводе: y считаем по той же параболе
                x: root.x0 + (swagIndex + t) * root.swagW
                y: root.wireY + 4 * root.sag * t * (1 - t)

                // Свечение вокруг
                Rectangle {
                    x: -7; y: -3
                    width: 14; height: 14
                    radius: 7
                    color: Qt.rgba(bulb.tint.r, bulb.tint.g, bulb.tint.b, 0.20 * bulb.glow)
                }

                // Цоколь
                Rectangle {
                    x: -1.3; y: 0
                    width: 2.6; height: 1.8
                    radius: 0.6
                    color: "#3A4A40"
                }

                // Колба
                Rectangle {
                    x: -2.2; y: 1.4
                    width: 4.4; height: 5.4
                    radius: 2.2
                    color: bulb.tint
                    opacity: 0.55 + 0.45 * bulb.glow
                }

                // Блик
                Rectangle {
                    x: -1.4; y: 2.2
                    width: 1.2; height: 1.6
                    radius: 0.6
                    color: "#FFFFFF"
                    opacity: 0.55 * bulb.glow
                }
            }
        }
    }

    // ===== Шапка Санты на левом краю =====
    // Шапка лежит набок: меховая кайма на самом краю острова,
    // колпак свисает влево и вниз, на кончике помпон
    Canvas {
        id: hat
        width: 66
        height: 64
        x: -52          // кайма (x = 51..64 в канвасе) ложится на левый край острова
        y: root.active ? 0 : -40

        transformOrigin: Item.TopRight
        Behavior on y { NumberAnimation { duration: 700; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

        // Лёгкое покачивание вокруг каймы
        SequentialAnimation {
            running: root.visible
            loops: Animation.Infinite
            NumberAnimation { target: hat; property: "rotation"; from: -1.5; to: 1.5; duration: 2600; easing.type: Easing.InOutSine }
            NumberAnimation { target: hat; property: "rotation"; from: 1.5; to: -1.5; duration: 2600; easing.type: Easing.InOutSine }
        }

        Component.onCompleted: requestPaint()
        onAvailableChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            var TAU = Math.PI * 2

            // Тень под шапкой, чтобы она читалась на любых обоях
            ctx.shadowColor = "rgba(0, 0, 0, 0.45)"
            ctx.shadowBlur = 6
            ctx.shadowOffsetX = 0
            ctx.shadowOffsetY = 2

            // ----- Колпак -----
            var red = ctx.createLinearGradient(52, 0, 10, 48)
            red.addColorStop(0, "#F0485A")
            red.addColorStop(1, "#B01628")

            ctx.beginPath()
            ctx.moveTo(52, 0)
            ctx.bezierCurveTo(32, 0, 12, 18, 10, 48)
            ctx.bezierCurveTo(24, 46, 40, 38, 52, 31)
            ctx.closePath()
            ctx.fillStyle = red
            ctx.fill()

            ctx.shadowColor = "transparent"

            ctx.lineWidth = 1
            ctx.strokeStyle = "rgba(90, 0, 14, 0.5)"
            ctx.stroke()

            // Складки: светлая и тёмная
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.strokeStyle = "rgba(255, 255, 255, 0.14)"
            ctx.beginPath()
            ctx.moveTo(50, 11)
            ctx.bezierCurveTo(36, 13, 22, 25, 16, 41)
            ctx.stroke()

            ctx.strokeStyle = "rgba(60, 0, 10, 0.25)"
            ctx.beginPath()
            ctx.moveTo(50, 23)
            ctx.bezierCurveTo(40, 27, 28, 36, 21, 45)
            ctx.stroke()

            // ----- Помпон -----
            ctx.shadowColor = "rgba(0, 0, 0, 0.4)"
            ctx.shadowBlur = 5
            ctx.shadowOffsetY = 2

            // Пушистый край
            ctx.fillStyle = "#EAF1FA"
            for (var k = 0; k < 10; k++) {
                var a = k / 10 * TAU
                ctx.beginPath()
                ctx.arc(9 + 6.8 * Math.cos(a), 53 + 6.8 * Math.sin(a), 2.4, 0, TAU)
                ctx.fill()
            }

            ctx.shadowColor = "transparent"

            var pom = ctx.createRadialGradient(7, 50.5, 1, 9, 53, 8)
            pom.addColorStop(0, "#FFFFFF")
            pom.addColorStop(1, "#D3DFEE")
            ctx.beginPath()
            ctx.arc(9, 53, 7, 0, TAU)
            ctx.fillStyle = pom
            ctx.fill()

            // ----- Меховая кайма -----
            ctx.shadowColor = "rgba(0, 0, 0, 0.4)"
            ctx.shadowBlur = 5
            ctx.shadowOffsetY = 2

            var fur = ctx.createLinearGradient(51, 0, 64, 0)
            fur.addColorStop(0, "#FFFFFF")
            fur.addColorStop(1, "#D9E4F0")

            ctx.beginPath()
            ctx.moveTo(51, 0)
            ctx.lineTo(64, 0)
            ctx.lineTo(64, 25.5)
            ctx.arc(57.5, 25.5, 6.5, 0, Math.PI, false)
            ctx.closePath()
            ctx.fillStyle = fur
            ctx.fill()

            ctx.shadowColor = "transparent"

            // Пушистая кромка слева
            ctx.fillStyle = "#F6FAFF"
            for (var y = 4; y <= 26; y += 7) {
                ctx.beginPath()
                ctx.arc(51, y, 3.4, 0, TAU)
                ctx.fill()
            }
        }
    }
}
