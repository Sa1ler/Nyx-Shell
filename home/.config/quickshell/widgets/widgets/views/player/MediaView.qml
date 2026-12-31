import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.services

// Четыре вида: карточка, фигура, винил и аура
Item {
    id: root
    property var theme: null
    property var config: null
    readonly property var o: config?.options ?? ({})
    readonly property string kind: config?.variant ?? "card"
    readonly property bool live: !!config?.id        // превью в меню не трогают плеер
    property bool counted: false
    onLiveChanged: if (live && !counted) { counted = true; Media.users++ }
    Component.onCompleted: if (live && !counted) { counted = true; Media.users++ }
    Component.onDestruction: if (counted) Media.users--

    readonly property var player: live ? Media.player : null
    readonly property bool playing: !!player && player.isPlaying
    // новая картинка подменяет старую, только когда уже загрузилась
    property string art: ""
    Image {
        visible: false; asynchronous: true
        source: root.live ? Media.cover : ""
        onSourceChanged: if (source.toString() === "") root.art = ""
        onStatusChanged: if (status === Image.Ready) root.art = source.toString()
    }
    readonly property string title: player ? (Media.songTitle || "Без названия") : "Ничего не играет"
    readonly property string artist: player ? Media.songArtist : ""
    readonly property color themeAccent: theme?.colors?.accent ?? "#5B9BFF"
    property color artColor: "transparent"
    // аура и винил всегда тёмные, карточка и фигура следуют теме
    readonly property bool light: theme?.light ?? false
    readonly property bool dark: !light || kind === "aura" || kind === "disc"
    readonly property color fg: dark ? "#F4F4F6" : theme.colors.textPrimary
    readonly property color sub: dark ? "#A4A6AE" : theme.colors.textSecondary
    readonly property color baseAccent: (o.tint ?? true) && artColor.a > 0 ? artColor : themeAccent
    readonly property color accent: !light ? baseAccent
        : Qt.hsla(Math.max(0, baseAccent.hslHue), baseAccent.hslSaturation,
                  dark ? Math.max(0.65, baseAccent.hslLightness) : Math.min(0.45, baseAccent.hslLightness), 1)
    Behavior on artColor { ColorAnimation { duration: 500 } }
    property real dragFraction: -1
    function commit() { Media.seek(dragFraction); release.restart() }
    Timer { id: release; interval: 700; onTriggered: root.dragFraction = -1 }
    readonly property real progress: dragFraction >= 0 ? dragFraction : live ? Media.fraction : 0.35

    // цвет из обложки: самые насыщенные пиксели
    Canvas {
        width: 16; height: 16; opacity: 0
        property string url: root.art
        onUrlChanged: {
            if (!url) root.artColor = "transparent"
            else if (isImageLoaded(url)) requestPaint()
            else loadImage(url)
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (!url || !isImageLoaded(url)) return
            const c = getContext("2d")
            c.drawImage(url, 0, 0, 16, 16)
            const d = c.getImageData(0, 0, 16, 16).data
            let r = 0, g = 0, b = 0, sum = 0
            for (let i = 0; i < d.length; i += 4) {
                const w = Math.pow((Math.max(d[i], d[i+1], d[i+2]) - Math.min(d[i], d[i+1], d[i+2])) / 255, 2)
                r += d[i] * w; g += d[i+1] * w; b += d[i+2] * w; sum += w
            }
            if (sum < 2) return
            const q = Qt.rgba(r / sum / 255, g / sum / 255, b / sum / 255, 1)
            root.artColor = Qt.hsla(Math.max(0, q.hslHue), Math.max(0.6, q.hslSaturation), Math.max(0.62, q.hslLightness), 1)
        }
    }

    function outline(w, h, shape, radius) {
        const pts = [], rx = w / 2, ry = h / 2
        for (let i = 0; i <= 180; ++i) {
            const a = i / 180 * Math.PI * 2, s = Math.sin(a), c = Math.cos(a)
            let k = 1
            if (shape === "Квадрат") k = Math.pow(s ** 6 + c ** 6, -1 / 6)
            else if (shape === "Печенье") k = 1 - 0.035 * (1 - Math.cos(12 * a))
            else if (shape === "Цветок") k = 1 - 0.065 * (1 - Math.cos(8 * a))
            pts.push(Qt.point(rx + rx * k * s, ry - ry * k * c))
        }
        return pts
    }

    // обложка в фигуре; смахивание переключает трек, клик ставит паузу
    component Cover: Item {
        id: cover
        property string shape: "Квадрат"
        property bool swipe: true
        property real shift: 0
        Behavior on shift { enabled: !area.pressed; NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
        Item {
            id: body
            width: parent.width; height: parent.height
            x: cover.shift
            scale: area.push
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            rotation: cover.shift * 0.05
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1; fillColor: Qt.tint(root.dark ? "#232429" : "#E6E7EB", Qt.alpha(root.accent, 0.25))
                    PathPolyline { path: root.outline(cover.width, cover.height, cover.shape) }
                }
            }
            Text { anchors.centerIn: parent; visible: !root.art; text: "\uf001"; color: root.accent; font.pixelSize: cover.width * 0.3 }
            Image {
                id: img
                anchors.fill: parent
                source: root.art; fillMode: Image.PreserveAspectCrop
                visible: false; layer.enabled: true
            }
            Shape {
                id: mask
                anchors.fill: parent
                visible: false; layer.enabled: true; layer.samples: 4
                ShapePath { strokeWidth: -1; fillColor: "black"; PathPolyline { path: root.outline(cover.width, cover.height, cover.shape) } }
            }
            MultiEffect {
                anchors.fill: parent
                visible: !!root.art
                source: img
                maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            enabled: cover.swipe
            cursorShape: Qt.PointingHandCursor
            property real from
            onPressed: m => from = m.x
            readonly property real push: pressed ? 0.96 : 1
            onPositionChanged: m => cover.shift = (m.x - from) * 0.6
            onReleased: {
                if (cover.shift < -30) Media.next()
                else if (cover.shift > 30) Media.prev()
                else if (Math.abs(cover.shift) < 4) Media.toggle()
                cover.shift = 0
            }
        }
    }

    component Btn: Rectangle {
        id: btn
        property string icon
        property bool main: false
        property real nudge: 0              // куда «толкается» значок: назад или вперёд
        property real shift: 0
        signal clicked
        width: main ? 48 : 38; height: width
        radius: main && root.playing ? 16 : width / 2
        color: main ? (hit.containsMouse ? Qt.lighter(root.accent, 1.15) : root.accent)
                    : Qt.alpha(root.fg, hit.pressed ? 0.28 : hit.containsMouse ? 0.18 : 0.08)
        scale: hit.pressed ? 0.84 : hit.containsMouse ? 1.1 : 1
        Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 3 } }
        Behavior on color { ColorAnimation { duration: 120 } }
        onIconChanged: if (main) pop.restart()
        // волна от нажатия
        Rectangle {
            id: ripple
            anchors.centerIn: parent
            width: btn.width; height: width; radius: width / 2
            color: root.fg; opacity: 0
        }
        ParallelAnimation {
            id: wave
            NumberAnimation { target: ripple; property: "scale"; from: 0.3; to: 1.6; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: ripple; property: "opacity"; from: 0.4; to: 0; duration: 420 }
        }
        SequentialAnimation {
            id: kick
            NumberAnimation { target: btn; property: "shift"; to: btn.nudge; duration: 90 }
            NumberAnimation { target: btn; property: "shift"; to: 0; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 4 }
        }
        Text {
            id: glyph
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.shift
            text: btn.icon; color: !btn.main ? root.fg : root.accent.hslLightness > 0.5 ? "#101114" : "#FFFFFF"; font.pixelSize: btn.main ? 18 : 14
            NumberAnimation { id: pop; target: glyph; property: "scale"; from: 0.4; to: 1; duration: 320; easing.type: Easing.OutBack }
        }
        MouseArea {
            id: hit
            anchors { fill: parent; margins: -5 }   // зона нажатия шире самой кнопки
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onPressed: { wave.restart(); kick.restart() }
            onClicked: btn.clicked()
        }
    }
    component Controls: Row {
        spacing: 10
        Btn { anchors.verticalCenter: parent.verticalCenter; icon: "\uf048"; nudge: -6; onClicked: Media.prev() }
        Btn { main: true; icon: root.playing ? "\uf04c" : "\uf04b"; onClicked: Media.toggle() }
        Btn { anchors.verticalCenter: parent.verticalCenter; icon: "\uf051"; nudge: 6; onClicked: Media.next() }
    }
    component Titles: Column {
        property int align: Text.AlignLeft
        property real size: 16
        Text { width: parent.width; text: root.title; elide: Text.ElideRight; horizontalAlignment: parent.align; color: root.fg; font { pixelSize: parent.size; weight: Font.DemiBold } }
        Text {
            width: parent.width; text: root.artist; elide: Text.ElideRight; horizontalAlignment: parent.align; color: root.sub; font.pixelSize: parent.size * 0.75
            // клик по исполнителю переключает плеер
            MouseArea { anchors.fill: parent; onClicked: Media.cycle() }
        }
    }
    component Seek: Item {
        id: seek
        property bool wavy: false
        property real phase: 0
        height: 34
        readonly property real head: width * root.progress
        function line() {
            let d = "M 0 9"
            for (let x = 3; x < head; x += 3) d += " L " + x + " " + (9 + (wavy && root.playing ? 4 * Math.sin(x / 7 - phase) : 0))
            return d + " L " + head + " 9"
        }
        Timer { interval: 33; repeat: true; running: seek.wavy && root.playing && seek.visible; onTriggered: seek.phase += 0.25 }
        Rectangle { x: seek.head; y: 7; width: seek.width - x; height: 4; radius: 2; color: Qt.alpha(root.fg, 0.14) }
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: root.accent; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: seek.line() } }
        }
        Rectangle {
            width: grab.pressed ? 14 : grab.containsMouse ? 12 : 4
            height: grab.pressed || grab.containsMouse ? width : 16
            x: seek.head - width / 2; y: 9 - height / 2; radius: width / 2; color: root.fg
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }
        Text { y: 20; text: root.live ? Media.time(root.progress * Media.length) : "1:12"; color: root.sub; font.pixelSize: 10 }
        Text { y: 20; anchors.right: parent.right; text: root.live ? Media.time(Media.length) : "3:24"; color: root.sub; font.pixelSize: 10 }
        MouseArea {
            id: grab
            width: parent.width; height: 20
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            function frac(x) { return Math.max(0, Math.min(1, x / width)) }
            onPressed: m => { release.stop(); root.dragFraction = frac(m.x) }
            onPositionChanged: m => { if (pressed) root.dragFraction = frac(m.x) }
            onReleased: root.commit()
            onCanceled: root.dragFraction = -1
        }
    }

    // ===== Карточка и аура =====
    Rectangle {
        visible: root.kind === "card" || root.kind === "aura"
        anchors.fill: parent
        radius: root.config?.radius ?? 28
        color: root.dark ? "#17181C" : root.theme.colors.background
        border { width: root.dark ? 0 : 1; color: Qt.alpha(root.fg, 0.15) }
        Image { id: back; anchors.fill: parent; source: root.kind === "aura" ? root.art : ""; fillMode: Image.PreserveAspectCrop; visible: false }
        Rectangle { id: clip; anchors.fill: parent; radius: parent.radius; visible: false; layer.enabled: true }
        MultiEffect {
            anchors.fill: parent
            visible: root.kind === "aura" && !!root.art
            source: back
            autoPaddingEnabled: false
            blurEnabled: true; blur: (root.o.blur ?? 80) / 100; blurMax: 64
            brightness: -(root.o.dim ?? 35) / 100
            maskEnabled: true; maskSource: clip
        }
    }
    Item {
        visible: root.kind === "card"
        anchors { fill: parent; margins: 16 }
        Cover { id: side; width: Math.min(parent.height, parent.width * 0.4); height: width; anchors.verticalCenter: parent.verticalCenter }
        Column {
            x: side.width + 16; width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Titles { width: parent.width }
            Seek { width: parent.width }
            Controls { anchors.horizontalCenter: parent.horizontalCenter }
        }
    }
    Column {
        visible: root.kind === "aura"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 }
        spacing: 12
        Titles { width: parent.width; size: 22 }
        Seek { width: parent.width; wavy: true }
        Controls { anchors.horizontalCenter: parent.horizontalCenter }
    }

    // ===== Фигура с кольцом прогресса по контуру =====
    Column {
        visible: root.kind === "shape"
        anchors.centerIn: parent
        spacing: 10
        readonly property real side: Math.max(60, Math.min(root.width - 20, root.height - 110))
        Item {
            id: ring
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.side; height: width
            readonly property var pts: root.outline(width, height, root.o.shape ?? "Печенье")
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { strokeColor: Qt.alpha(root.fg, 0.18); strokeWidth: 5; fillColor: "transparent"; PathPolyline { path: ring.pts } }
                ShapePath { strokeColor: root.accent; strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathPolyline { path: ring.pts.slice(0, Math.max(2, Math.round(root.progress * 180) + 1)) } }
            }
            // клик по кольцу перематывает
            MouseArea { anchors.fill: parent; onClicked: m => Media.seek((Math.atan2(m.x - width / 2, height / 2 - m.y) / (2 * Math.PI) + 1) % 1) }
            Cover { anchors { fill: parent; margins: 12 } shape: root.o.shape ?? "Печенье" }
        }
        Titles { width: parent.side; align: Text.AlignHCenter; size: 14 }
        Controls { anchors.horizontalCenter: parent.horizontalCenter }
    }

    // ===== Винил: крутится, а если тянуть по кругу, перематывает =====
    Item {
        id: deck
        visible: root.kind === "disc"
        width: Math.max(80, Math.min(root.width, root.height) - 16); height: width
        anchors.centerIn: parent
        property real spin: 0
        FrameAnimation {
            running: deck.visible && root.playing && !scratch.pressed
            onTriggered: deck.spin = (deck.spin + frameTime * (root.o.speed === "45" ? 90 : root.o.speed === "Медленно" ? 25 : 60)) % 360
        }
        Rectangle { anchors.fill: parent; radius: width / 2; color: "#0E0F11"; border { width: 1; color: "#33353B" } }
        Item {
            anchors.fill: parent
            rotation: deck.spin
            Repeater {
                model: 7
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: deck.width * (0.92 - index * 0.05); height: width; radius: width / 2
                    color: "transparent"; border { width: 1; color: Qt.rgba(1, 1, 1, index % 2 ? 0.05 : 0.1) }
                }
            }
            Cover { anchors.centerIn: parent; width: deck.width * 0.56; height: width; shape: "Круг"; swipe: false }
        }
        // неподвижный блик
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Qt.rgba(1, 1, 1, 0.07); strokeWidth: deck.width * 0.16; fillColor: "transparent"
                PathAngleArc { centerX: deck.width / 2; centerY: deck.height / 2; radiusX: deck.width * 0.38; radiusY: radiusX; startAngle: 200; sweepAngle: 45 } }
            ShapePath { strokeColor: root.accent; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: deck.width / 2; centerY: deck.height / 2; radiusX: deck.width / 2 + 4; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * root.progress } }
        }
        MouseArea {
            id: scratch
            anchors.fill: parent
            property real last
            property bool moved
            function angle(m) { return Math.atan2(m.y - height / 2, m.x - width / 2) * 180 / Math.PI }
            onPressed: m => { release.stop(); last = angle(m); moved = false }
            onPositionChanged: m => {
                const d = (angle(m) - last + 540) % 360 - 180
                last = angle(m)
                if (!moved && Math.abs(d) < 1) return
                moved = true
                deck.spin += d
                root.dragFraction = Math.max(0, Math.min(1, root.progress + d / 1080))
            }
            onReleased: if (moved) root.commit()
        }
        Controls { anchors.centerIn: parent }
    }
}
