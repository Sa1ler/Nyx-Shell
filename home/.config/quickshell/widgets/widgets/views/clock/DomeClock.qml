import QtQuick
import QtQuick.Shapes
import Quickshell

// Material You: фигурный тональный циферблат и стрелки-капсулы
Item {
    id: root
    property var theme: null
    property var config: null
    readonly property var o: config?.options ?? ({})
    readonly property color accent: theme?.colors?.accent ?? "#A8C7FA"
    readonly property color bg: theme?.colors?.background ?? "#141418"

    function mix(a, b, t) { return Qt.tint(a, Qt.alpha(b, t)) }
    readonly property string tone: o.tone ?? "Тональный"
    readonly property bool light: theme?.light ?? false
    // «Тёмный» тон остаётся тёмным и в светлой теме
    readonly property bool darkFace: tone === "Тёмный" || (tone === "Тональный" && !light)
    readonly property color face: tone === "Яркий" ? mix(accent, "white", 0.3)
        : tone === "Тёмный" ? mix(light ? "#141418" : bg, accent, 0.08) : mix(bg, accent, light ? 0.2 : 0.28)
    readonly property color ink: darkFace ? mix(accent, "white", 0.7) : mix(accent, "black", tone === "Яркий" ? 0.75 : 0.65)
    readonly property color main: tone === "Яркий" ? mix(accent, "black", 0.5)
        : tone === "Тёмный" && light ? mix(accent, "white", 0.4) : accent
    readonly property color third: Qt.hsla((Math.max(0, accent.hslHue) + 0.17) % 1, 0.6, darkFace ? 0.75 : 0.32, 1)

    readonly property string shape: o.shape ?? "Печенье"
    readonly property string marks: o.marks ?? "Цифры"
    readonly property string sec: o.sec ?? "Точка"
    readonly property real r: Math.max(10, Math.min(width, height) / 2 - 8)
    SystemClock { id: clock; precision: root.sec === "Нет" ? SystemClock.Minutes : SystemClock.Seconds }

    readonly property var outline: {
        const pts = [], n = shape === "Цветок" ? 8 : 12
        const amp = shape === "Цветок" ? 0.13 : shape === "Печенье" ? 0.065 : 0
        for (let i = 0; i <= 240; ++i) {
            const a = i / 240 * Math.PI * 2, s = Math.sin(a), c = Math.cos(a)
            const k = shape === "Квадрат" ? 0.94 * Math.pow(s ** 4 + c ** 4, -0.25) : 1 - amp * (1 - Math.cos(n * a)) / 2
            pts.push(Qt.point(r + r * k * s, r - r * k * c))
        }
        return pts
    }

    component Hand: Item {
        property real angle
        property real len
        property real thick
        property color ink
        x: root.r; y: root.r
        rotation: angle
        Behavior on rotation { RotationAnimation { direction: RotationAnimation.Shortest; duration: 500; easing.type: Easing.OutBack } }
        Rectangle {
            x: -width / 2; y: -parent.len + width / 2
            width: parent.thick; height: parent.len; radius: width / 2
            color: parent.ink; antialiasing: true
        }
    }

    Item {
        width: root.r * 2; height: width
        anchors.centerIn: parent

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // фигура медленно поворачивается вместе с секундами
            rotation: (root.o.spin ?? false) && root.shape !== "Квадрат" ? clock.seconds * 6 : 0
            Behavior on rotation { RotationAnimation { direction: RotationAnimation.Clockwise; duration: 1000 } }
            ShapePath { strokeWidth: -1; fillColor: root.face; PathPolyline { path: root.outline } }
        }
        Repeater {
            model: root.marks === "Нет" ? 0 : 12
            Item {
                id: mark
                required property int index
                readonly property bool big: index % 3 === 0
                readonly property bool digit: root.marks === "Цифры" && big
                readonly property real a: index * Math.PI / 6
                x: root.r + Math.sin(a) * root.r * 0.71
                y: root.r - Math.cos(a) * root.r * 0.71
                Text {
                    visible: mark.digit
                    anchors.centerIn: parent
                    text: mark.index || 12; color: root.ink
                    font { pixelSize: Math.round(root.r * 0.19); weight: Font.Bold }
                }
                Rectangle {
                    visible: !mark.digit
                    anchors.centerIn: parent
                    width: root.r * (mark.big ? 0.08 : 0.04); height: width; radius: width / 2
                    color: Qt.alpha(root.ink, mark.big ? 0.9 : 0.45)
                }
            }
        }
        // крупное цифровое время на заднем плане
        Text {
            visible: root.o.digits ?? false
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.r * 0.4
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Qt.alpha(root.ink, 0.55)
            font { pixelSize: Math.round(root.r * 0.17); weight: Font.DemiBold }
        }
        Rectangle {
            visible: root.o.date ?? true
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.r * 1.27
            width: day.implicitWidth + root.r * 0.16; height: root.r * 0.18; radius: height / 2
            color: root.third
            Text {
                id: day
                anchors.centerIn: parent
                text: clock.date.toLocaleDateString(Qt.locale("ru_RU"), "ddd d")
                color: root.mix(root.third, root.darkFace ? "black" : "white", 0.82)
                font { pixelSize: Math.max(8, Math.round(root.r * 0.11)); weight: Font.Bold }
            }
        }
        Hand { angle: (clock.hours % 12 + clock.minutes / 60) * 30; len: root.r * 0.5; thick: root.r * 0.14; ink: root.main }
        Hand { angle: clock.minutes * 6; len: root.r * 0.72; thick: root.r * 0.09; ink: root.ink }
        Hand { visible: root.sec === "Стрелка"; angle: clock.seconds * 6; len: root.r * 0.78; thick: Math.max(2, root.r * 0.025); ink: root.third }
        Item {
            visible: root.sec === "Точка"
            x: root.r; y: root.r
            rotation: clock.seconds * 6
            Behavior on rotation { RotationAnimation { direction: RotationAnimation.Shortest; duration: 600; easing.type: Easing.OutCubic } }
            Rectangle { width: root.r * 0.11; height: width; radius: width / 2; x: -width / 2; y: -root.r * 0.84 - width / 2; color: root.third }
        }
        Rectangle { anchors.centerIn: parent; width: root.r * 0.06; height: width; radius: width / 2; color: root.face }
    }
}
