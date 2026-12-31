import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Фото в фигуре: рамка, фильтр, кадрирование
Item {
    id: root
    property var theme: null
    property var config: null
    readonly property var o: config?.options ?? ({})
    readonly property string shape: o.shape ?? "Прямоугольник"
    readonly property string path: o.path ?? ""
    readonly property bool polaroid: shape === "Полароид"
    readonly property color accent: theme?.colors?.accent ?? "#5B9BFF"
    readonly property bool light: theme?.light ?? false
    readonly property color frameColor: polaroid || o.frameColor === "Белая" || !o.frameColor ? "#F5F3EE"
        : o.frameColor === "Акцент" ? accent : "#17181B"
    readonly property real border: polaroid ? Math.max(8, width * 0.055) : (o.border ?? 0)
    readonly property bool square: ["Круг", "Печенье", "Цветок", "Сердце", "Соты"].indexOf(shape) >= 0
    readonly property real w: square ? Math.min(width, height) - 16 : width - 16
    readonly property real h: square ? w : height - 16

    function outline(w, h) {
        const pts = [], add = (x, y) => pts.push(Qt.point(x, y))
        const arc = (cx, cy, r, from, to) => {
            for (let i = 0; i <= 24; ++i) {
                const a = (from + (to - from) * i / 24) * Math.PI / 180
                add(cx + r * Math.cos(a), cy + r * Math.sin(a))
            }
        }
        if (w <= 0 || h <= 0) return pts
        if (shape === "Прямоугольник" || polaroid || shape === "Арка") {
            const r = Math.min(polaroid ? 6 : (config?.radius ?? 28), w / 2, h / 2)
            const top = shape === "Арка" ? Math.min(w / 2, h - r) : r
            if (shape === "Арка") {
                for (let i = 0; i <= 48; ++i) {
                    const a = Math.PI * (1 + i / 48)
                    add(w / 2 + w / 2 * Math.cos(a), top + top * Math.sin(a))
                }
            } else { arc(r, r, r, 180, 270); arc(w - r, r, r, 270, 360) }
            arc(w - r, h - r, r, 0, 90); arc(r, h - r, r, 90, 180)
        } else if (shape === "Сердце") {
            for (let i = 0; i <= 160; ++i) {
                const t = i / 160 * Math.PI * 2
                const x = 16 * Math.sin(t) ** 3
                const y = 13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)
                add(w / 2 + x * w / 32, h * (12 - y) / 29)
            }
        } else {
            const hex = shape === "Соты", steps = hex ? 6 : 240
            const n = shape === "Цветок" ? 8 : 12
            const amp = shape === "Цветок" ? 0.13 : shape === "Печенье" ? 0.065 : 0
            for (let i = 0; i <= steps; ++i) {
                const a = i / steps * Math.PI * 2, k = 1 - amp * (1 - Math.cos(n * a)) / 2
                add(w / 2 * (1 + k * Math.sin(a)), h / 2 * (1 - k * Math.cos(a)))
            }
        }
        if (pts.length) pts.push(pts[0])
        return pts
    }

    Item {
        width: root.w; height: root.h
        anchors.centerIn: parent
        rotation: root.o.tilt ?? 0
        Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        layer.enabled: root.o.shadow ?? true
        layer.smooth: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowOpacity: 0.45; shadowBlur: 0.7; shadowVerticalOffset: 4 }

        // подложка: она же рамка
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: root.border > 0 ? root.frameColor : root.path ? "transparent" : root.light ? "#E3E4E8" : "#2A2B30"
                PathPolyline { path: root.outline(root.w, root.h) }
            }
        }
        Item {
            id: window
            x: root.border; y: root.border
            width: root.w - 2 * root.border
            height: root.h - root.border - (root.polaroid ? root.border * 3.6 : root.border)

            Item {
                id: picture
                anchors.fill: parent
                clip: true
                visible: false
                layer.enabled: true
                Image {
                    readonly property real k: implicitWidth > 0
                        ? Math.max(picture.width / implicitWidth, picture.height / implicitHeight) * (root.o.zoom ?? 100) / 100 : 1
                    source: root.path ? "file://" + encodeURI(root.path).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
                    sourceSize: Qt.size(1600, 1600)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    mipmap: true
                    width: implicitWidth * k; height: implicitHeight * k
                    x: (picture.width - width) * (0.5 + (root.o.posX ?? 0) / 100)
                    y: (picture.height - height) * (0.5 + (root.o.posY ?? 0) / 100)
                }
            }
            Shape {
                id: mask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.samples: 4
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeWidth: -1; fillColor: "black"; PathPolyline { path: root.outline(window.width, window.height) } }
            }
            MultiEffect {
                anchors.fill: parent
                visible: !!root.path
                source: picture
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
                saturation: root.o.filter === "Ч/Б" ? -1 : 0
                colorization: root.o.filter === "Сепия" ? 0.75 : root.o.filter === "В тон" ? 0.6 : 0
                colorizationColor: root.o.filter === "Сепия" ? "#C99B6A" : root.accent
            }
            Text {
                anchors.centerIn: parent
                visible: !root.path
                text: "\uf03e"
                color: root.light ? "#6B6E76" : "#8A8D96"
                font.pixelSize: Math.max(16, Math.min(parent.width, parent.height) * 0.25)
            }
        }
    }
}
