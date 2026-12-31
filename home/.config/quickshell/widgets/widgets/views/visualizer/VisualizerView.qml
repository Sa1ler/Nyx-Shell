import QtQuick
import QtQuick.Shapes
import qs.services

// Полоски или сплошная волна в любую сторону
Item {
    id: root
    property var theme: null
    property var config: null
    readonly property var o: config?.options ?? ({})
    readonly property bool wave: config?.variant === "wave"
    readonly property color accent: theme?.colors?.accent ?? "#5B9BFF"
    readonly property bool light: theme?.light ?? false
    // в светлой теме «Белый» рисуется цветом текста, иначе его не видно
    readonly property color main: o.color !== "Белый" ? accent : light ? theme.colors.textPrimary : "#F4F4F6"
    readonly property color second: o.color === "Градиент"
        ? Qt.hsla((Math.max(0, accent.hslHue) + 0.2) % 1, 0.75, light ? 0.42 : 0.68, 1) : main

    // превью в меню не имеют id и не запускают cava
    readonly property bool live: !!config?.id
    property bool counted: false
    function track() {
        if (live === counted) return
        counted = live
        Cava.users += live ? 1 : -1
    }
    onLiveChanged: track()
    Component.onCompleted: track()
    Component.onDestruction: if (counted) Cava.users -= 1

    readonly property string dir: o.dir ?? "Вверх"
    readonly property bool sideways: dir === "Влево" || dir === "Вправо" || dir === "Центр ↔"
    readonly property bool centered: dir.startsWith("Центр")
    readonly property bool flipped: dir === "Вниз" || dir === "Вправо"
    readonly property real pad: 10
    readonly property real along: (sideways ? height : width) - 2 * pad
    readonly property real across: (sideways ? width : height) - 2 * pad
    readonly property int count: o.count ?? 40

    readonly property var values: {
        const src = Cava.levels, out = [], gain = (o.gain ?? 100) / 100
        for (let i = 0; i < count; ++i) {
            let t = count > 1 ? i / (count - 1) : 0
            if (o.mirror) t = Math.abs(t * 2 - 1)
            if (o.reverse) t = 1 - t
            const v = !live ? 0.25 + 0.6 * Math.abs(Math.sin(i * 0.55) * Math.cos(i * 0.21))
                            : (src[Math.round(t * (src.length - 1))] ?? 0)
            out.push(Math.min(1, v * gain))
        }
        return out
    }

    // позиция вдоль оси и высота (0..1) → точка на экране
    function place(a, v) {
        const c = pad + (flipped ? v : 1 - v) * across
        return sideways ? Qt.point(c, pad + a) : Qt.point(pad + a, c)
    }

    Repeater {
        model: root.wave ? 0 : root.count
        Rectangle {
            required property int index
            readonly property real v: root.values[index] ?? 0
            readonly property real slot: root.along / root.count
            readonly property real thick: Math.max(1, slot * (1 - (root.o.gap ?? 35) / 100))
            // минимальная высота равна толщине: в тишине остаются точки
            readonly property real len: Math.max(Math.min(thick, root.across), v * root.across)
            readonly property real start: root.centered ? (root.across - len) / 2 : root.flipped ? 0 : root.across - len
            x: root.pad + (root.sideways ? start : index * slot + (slot - thick) / 2)
            y: root.pad + (root.sideways ? index * slot + (slot - thick) / 2 : start)
            width: root.sideways ? len : thick
            height: root.sideways ? thick : len
            radius: (root.o.round ?? true) ? thick / 2 : 0
            color: Qt.tint(root.main, Qt.alpha(root.second, index / root.count))
            antialiasing: true
        }
    }

    function curve(sign) {
        const p = values, n = p.length, pts = []
        for (let i = 0; i < n - 1; ++i) {
            const a = p[Math.max(0, i - 1)], b = p[i], c = p[i + 1], d = p[Math.min(n - 1, i + 2)]
            for (let k = 0; k <= 4; ++k) {
                const t = k / 4
                const v = Math.max(0.008, Math.min(1, 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                                          + (3 * b - a - 3 * c + d) * t * t * t)))
                pts.push(place((i + t) / (n - 1) * along, centered ? 0.5 + sign * v / 2 : v))
            }
        }
        return pts
    }
    readonly property var crest: wave ? curve(1) : []
    readonly property var area: {
        if (!wave || !crest.length) return []
        const back = centered ? curve(-1).reverse() : [place(along, 0), place(0, 0)]
        return crest.concat(back, [crest[0]])
    }

    Shape {
        visible: root.wave
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: root.sideways ? 0 : root.width; y2: root.sideways ? root.height : 0
                GradientStop { position: 0; color: Qt.alpha(root.main, (root.o.fill ?? 70) / 100) }
                GradientStop { position: 1; color: Qt.alpha(root.second, (root.o.fill ?? 70) / 100) }
            }
            PathPolyline { path: root.area }
        }
        ShapePath {
            strokeWidth: (root.o.line ?? 2) || -1
            strokeColor: root.main
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.crest }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.live && Cava.failed
        text: "cava не запустился"
        color: root.accent
        font.pixelSize: 12
    }
}
