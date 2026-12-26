import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Эффекты вокруг острова: жидкая светящаяся волна и ударные кольца.
// Данные берёт из MusicVisualizer.
Item {
    id: root

    property var source: null
    property real earSize: 12
    property real cornerRadius: 14
    property real waveDepth: 24      // максимальная высота волны, px

    visible: source !== null && source.presence > 0

    // Гладкий контур волны по спектру, к краям сходит на нет
    function wavePath(values, w) {
        var n = values.length
        if (n < 2 || w <= 0) return "M 0 0 Z"
        var pts = values.map(function(v, i) {
            var taper = Math.sin(Math.PI * (i + 0.5) / n)
            return [w * i / (n - 1), 1 + v * taper * waveDepth]
        })
        var d = "M 0 0 L " + pts[0][0] + " " + pts[0][1]
        for (var i = 1; i < n - 1; i++)
            d += " Q " + pts[i][0] + " " + pts[i][1] + " "
               + (pts[i][0] + pts[i + 1][0]) / 2 + " " + (pts[i][1] + pts[i + 1][1]) / 2
        return d + " L " + w + " " + pts[n - 1][1] + " L " + w + " 0 Z"
    }

    component Wave: Shape {
        id: wave
        property string path: ""
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: wave.width; y2: 0
                GradientStop { position: 0.0; color: root.source ? root.source.color2 : "transparent" }
                GradientStop { position: 0.5; color: root.source ? root.source.color : "transparent" }
                GradientStop { position: 1.0; color: root.source ? root.source.color2 : "transparent" }
            }
            PathSvg { path: wave.path }
        }
    }

    Item {
        id: waveBox
        x: root.earSize + root.cornerRadius * 0.6
        y: root.height - 1
        width: root.width - x * 2
        height: root.waveDepth + 2

        readonly property string path: root.source ? root.wavePath(root.source.values, width) : ""

        // мягкий ореол
        Wave {
            anchors.fill: parent
            path: waveBox.path
            layer.enabled: root.visible
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 24
                blur: 1
                brightness: 0.15
            }
        }
        // чёткое «ядро»
        Wave {
            anchors.fill: parent
            path: waveBox.path
            opacity: 0.45
            layer.enabled: root.visible
            layer.samples: 4
        }
    }

    // ===== Ударные кольца =====
    property int nextRing: 0

    Repeater {
        id: rings
        model: 3
        Rectangle {
            id: ring
            property real t: 1          // 0 = удар, 1 = растаяло
            readonly property real grow: 18 * t

            function fire() { anim.restart() }

            x: root.earSize - grow
            y: -12                      // верхняя грань прячется за краем экрана
            width: root.width - root.earSize * 2 + grow * 2
            height: root.height + 12 + grow
            color: "transparent"
            border.width: 2 * (1 - t) + 0.5
            border.color: root.source ? root.source.color : "transparent"
            bottomLeftRadius: root.cornerRadius + grow
            bottomRightRadius: root.cornerRadius + grow
            opacity: (1 - t) * 0.8
            visible: t < 1

            NumberAnimation {
                id: anim
                target: ring; property: "t"
                from: 0; to: 1
                duration: 520
                easing.type: Easing.OutCubic
            }
        }
    }

    Connections {
        target: root.source
        function onBeatHit(strength) {
            if (strength < 0.7) return      // кольца только на сильные удары
            rings.itemAt(root.nextRing).fire()
            root.nextRing = (root.nextRing + 1) % rings.count
        }
    }
}
