import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Widgets
import Quickshell.Services.Mpris

// Попап-плеер: обложка, трек, перемотка и кнопки
Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false
    property real beat: 0                    // пульс из визуализатора, 0..1
    readonly property bool dragging: seekArea.pressed

    readonly property color themeAccent: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    property color artColor: "transparent"
    property color accent: artColor.a > 0 ? artColor : themeAccent
    Behavior on accent { ColorAnimation { duration: 600 } }
    property var spectrum: []
    readonly property color textColor: "#F2F2F2"     // фон острова всегда чёрный
    readonly property color dimColor: "#8C8C8C"

    // Показываем тот плеер, что играл последним, даже если поставить на паузу
    property var lastPlaying: null
    readonly property var playingNow: Mpris.players.values.find(p => p.isPlaying) ?? null
    readonly property var player: Mpris.players.values.includes(lastPlaying)
        ? lastPlaying : (Mpris.players.values[0] ?? null)
    onPlayingNowChanged: if (playingNow && !(lastPlaying && lastPlaying.isPlaying)) lastPlaying = playingNow
    Component.onCompleted: {
        lastPlaying = playingNow
        console.log("Player:", player ? player.identity : "-", "| обложка:", artUrl || "(пусто)")
    }

    readonly property real length: player && player.lengthSupported ? player.length : 0
    readonly property bool canSeek: length > 0 && player.canSeek && player.positionSupported
    property real dragFraction: 0
    readonly property real fraction: dragging ? dragFraction
        : (length > 0 ? Math.max(0, Math.min(1, player.position / length)) : 0)

    // Обложка от плеера; если её нет, а играет YouTube, берём превью ролика
    readonly property string artUrl: {
        if (!player) return ""
        if (player.trackArtUrl) return player.trackArtUrl
        var page = String((player.metadata && player.metadata["xesam:url"]) || "")
        var m = page.match(/(?:youtube\.com\/(?:watch\?(?:.*&)?v=|shorts\/)|youtu\.be\/)([\w-]{11})/)
        return m ? "https://i.ytimg.com/vi/" + m[1] + "/mqdefault.jpg" : foundArt
    }
    onArtUrlChanged: console.log("Player:", player ? player.identity : "-", "| обложка:", artUrl || "(пусто)")

    // ===== Поиск обложки по названию, если плеер её не передал =====
    property string foundArt: ""
    readonly property string trackKey: player && player.trackTitle && player.trackArtist && !player.trackArtUrl
        ? player.trackArtist + "\n" + player.trackTitle : ""
    onTrackKeyChanged: { foundArt = ""; Qt.callLater(findArt) }

    function norm(t) { return String(t || "").toLowerCase().replace(/ё/g, "е").replace(/\s+/g, " ").trim() }

    // Берём только совпадение и по названию, и по исполнителю, чтобы не показать чужую обложку
    function same(title, artist) {
        var t = norm(player.trackTitle), a = norm(player.trackArtist)
        var ft = norm(title), fa = norm(artist)
        return ft !== "" && fa !== "" && (t.indexOf(ft) >= 0 || ft.indexOf(t) >= 0)
            && (a.indexOf(fa) >= 0 || fa.indexOf(a) >= 0)
    }

    function getJson(url, done) {
        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var data = null
            try { if (xhr.status === 200) data = JSON.parse(xhr.responseText) } catch (e) {}
            if (!data) console.warn("Поиск обложки: ответ", xhr.status, url)
            done(data)
        }
        xhr.open("GET", url)
        xhr.send()
    }

    function findArt() {
        var key = trackKey
        if (key === "") return
        var q = encodeURIComponent(player.trackArtist + " " + player.trackTitle)

        // Сначала Яндекс Музыка, если там пусто, то каталог iTunes
        getJson("https://api.music.yandex.net/search?type=track&page=0&text=" + q, data => {
            if (key !== root.trackKey) return      // трек уже сменился
            var list = data?.result?.tracks?.results ?? []
            var hit = list.find(r => r.coverUri && r.artists?.some(a => root.same(r.title, a.name)))
            if (hit) {
                root.foundArt = "https://" + hit.coverUri.replace("%%", "400x400")
                return
            }
            root.getJson("https://itunes.apple.com/search?entity=song&limit=5&term=" + q, res => {
                if (key !== root.trackKey) return
                var r = (res?.results ?? []).find(x => root.same(x.trackName, x.artistName))
                if (r) root.foundArt = r.artworkUrl100.replace("100x100", "600x600")
                else console.log("Обложка не найдена:", key)
            })
        })
    }

    function click() { if (soundManager) soundManager.play("click.wav") }

    function time(sec) {
        var s = Math.max(0, Math.floor(sec))
        var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
        var ss = String(s % 60).padStart(2, "0")
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + ss : m + ":" + ss
    }

    // MPRIS сам не сообщает о ходе позиции: опрашиваем, пока попап открыт
    FrameAnimation {
        running: root.active && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    // ===== Цвет из обложки: самые сочные пиксели миниатюры =====
    Canvas {
        id: picker
        width: 16; height: 16
        opacity: 0
        property string url: root.artUrl
        onUrlChanged: {
            root.artColor = "transparent"
            if (url === "") return
            if (isImageLoaded(url)) requestPaint()
            else loadImage(url)
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (url === "" || !isImageLoaded(url)) return
            var ctx = getContext("2d")
            ctx.drawImage(url, 0, 0, 16, 16)
            var d = ctx.getImageData(0, 0, 16, 16).data
            var r = 0, g = 0, b = 0, sum = 0
            for (var i = 0; i < d.length; i += 4) {
                var max = Math.max(d[i], d[i + 1], d[i + 2])
                var w = Math.pow((max - Math.min(d[i], d[i + 1], d[i + 2])) / 255, 2)
                r += d[i] * w; g += d[i + 1] * w; b += d[i + 2] * w; sum += w
            }
            if (sum < 2) return      // серая обложка: остаётся цвет темы
            var c = Qt.rgba(r / sum / 255, g / sum / 255, b / sum / 255, 1)
            root.artColor = Qt.hsla(Math.max(0, c.hslHue), Math.max(0.6, c.hslSaturation),
                                    Math.max(0.62, c.hslLightness), 1)
        }
    }

    // ===== Появление и смена трека =====
    property real intro: 0
    NumberAnimation on intro { from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
    property real swap: 1
    NumberAnimation { id: swapAnim; target: root; property: "swap"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
    readonly property string title: player ? (player.trackTitle || "Без названия") : "Ничего не играет"
    onTitleChanged: swapAnim.restart()

    // ===== Перемотка шагами: колесо и клавиши =====
    function nudge(sec) {
        if (!canSeek) return
        player.seek(sec)
        badge.text = (sec > 0 ? "+" : "−") + Math.abs(sec) + " с"
        badgeAnim.restart()
    }
    function toggle() { if (player && player.canTogglePlaying) { click(); player.togglePlaying() } }

    Shortcut { sequence: "Space"; enabled: root.active; onActivated: root.toggle() }
    Shortcut { sequence: "Left"; enabled: root.active; onActivated: root.nudge(-5) }
    Shortcut { sequence: "Right"; enabled: root.active; onActivated: root.nudge(5) }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real acc: 0
        onWheel: event => {
            acc += event.angleDelta.y
            if (Math.abs(acc) < 120) return
            root.nudge(acc > 0 ? 5 : -5)
            acc = 0
        }
    }

    // ===== Спектр на фоне =====
    Row {
        anchors.left: cover.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 56
        spacing: 3
        opacity: 0.16 * root.intro
        Repeater {
            model: root.spectrum.length
            Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: (parent.width - 3 * (root.spectrum.length - 1)) / root.spectrum.length
                height: 2 + (root.spectrum[index] || 0) * 54
                radius: width / 2
                color: root.accent
            }
        }
    }

    // ===== Обложка: наклон за мышью, клик = пауза =====
    Item {
        id: cover
        width: height
        height: parent.height
        scale: 0.8 + 0.2 * root.intro

        readonly property real tiltX: coverArea.containsMouse ? (coverArea.mouseX / width - 0.5) : 0
        readonly property real tiltY: coverArea.containsMouse ? (coverArea.mouseY / height - 0.5) : 0

        Image {
            anchors.fill: parent
            source: art.source
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            opacity: 0.3 + root.beat * 0.45
            scale: 1 + root.beat * 0.06
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 40; blur: 1; saturation: 0.4 }
        }

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: root.player && root.player.isPlaying ? 4 : 12   // на паузе «отъезжает»
            Behavior on anchors.margins { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }
            radius: 16
            color: "#161616"
            transform: [
                Rotation {
                    origin.x: cover.width / 2; origin.y: cover.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: cover.tiltX * 18 + (1 - root.swap) * 70
                    Behavior on angle { SmoothedAnimation { velocity: 220 } }
                },
                Rotation {
                    origin.x: cover.width / 2; origin.y: cover.height / 2
                    axis { x: 1; y: 0; z: 0 }
                    angle: -cover.tiltY * 18
                    Behavior on angle { SmoothedAnimation { velocity: 90 } }
                }
            ]

            Text {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                text: "♪"
                color: root.accent
                font.pixelSize: 48
            }
            Image {
                id: art
                anchors.fill: parent
                source: root.artUrl
                sourceSize: Qt.size(360, 360)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
                onStatusChanged: if (status === Image.Error) console.warn("Не удалось загрузить обложку:", source)
            }
            Rectangle {      // подсказка при наведении
                anchors.fill: parent
                color: "#80000000"
                opacity: coverArea.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Icon {
                    anchors.centerIn: parent
                    scale: coverArea.pressed ? 1.5 : 2
                    path: root.player && root.player.isPlaying ? root.pauseIcon : root.playIcon
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                }
            }
        }
        MouseArea {
            id: coverArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle()
        }
    }

    readonly property string playIcon: "M8 5 L19 12 L8 19 Z"
    readonly property string pauseIcon: "M7 5 H10.5 V19 H7 Z M13.5 5 H17 V19 H13.5 Z"

    component Icon: Shape {
        id: ic
        property string path: ""
        property color tint: root.textColor
        width: 24; height: 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeWidth: -1; fillColor: ic.tint; PathSvg { path: ic.path } }
    }

    // ===== Кнопка: пружинит и пускает волну по клику =====
    component IconButton: Item {
        id: btn
        property string icon: ""
        property bool primary: false
        property bool available: true
        signal activated()

        width: primary ? 44 : 32
        height: width
        anchors.verticalCenter: parent.verticalCenter
        opacity: available ? 1 : 0.3
        scale: area.pressed ? 0.85 : (area.containsMouse ? 1.12 : 1)
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 3 } }

        Rectangle {
            id: ripple
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: root.accent
            opacity: 0
        }
        ParallelAnimation {
            id: rippleAnim
            NumberAnimation { target: ripple; property: "scale"; from: 0.8; to: 1.7; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: ripple; property: "opacity"; from: 0.8; to: 0; duration: 420 }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: btn.primary ? root.accent : "#FFFFFF"
            opacity: btn.primary ? 1 : (area.containsMouse ? 0.12 : 0)
            scale: btn.primary ? 1 + root.beat * 0.08 : 1
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
        Icon {
            anchors.centerIn: parent
            scale: btn.primary ? 0.9 : 0.7
            path: btn.icon
            tint: btn.primary ? "#000000" : root.textColor
        }
        MouseArea {
            id: area
            anchors.fill: parent
            enabled: btn.available
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { rippleAnim.restart(); root.click(); btn.activated() }
        }
    }

    // ===== Информация и управление =====
    Item {
        anchors.left: cover.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        opacity: root.intro
        transform: Translate { x: 30 * (1 - root.intro) }

        // Название: длинное прокручивается
        Item {
            id: titleBox
            width: parent.width
            height: 24
            y: 6
            clip: true
            opacity: root.swap
            Text {
                id: titleText
                text: root.title
                textFormat: Text.PlainText
                color: root.textColor
                font.pixelSize: 17
                font.bold: true
                readonly property real overflow: Math.max(0, implicitWidth - titleBox.width)
                onTextChanged: { marquee.stop(); x = 0; Qt.callLater(() => { if (overflow > 0) marquee.restart() }) }
                Component.onCompleted: Qt.callLater(() => { if (overflow > 0) marquee.restart() })
                SequentialAnimation {
                    id: marquee
                    loops: Animation.Infinite
                    PauseAnimation { duration: 1500 }
                    NumberAnimation { target: titleText; property: "x"; to: -titleText.overflow; duration: titleText.overflow * 30 }
                    PauseAnimation { duration: 1500 }
                    NumberAnimation { target: titleText; property: "x"; to: 0; duration: 500; easing.type: Easing.InOutCubic }
                }
            }
        }
        Text {
            width: parent.width
            y: 32
            x: 24 * (1 - root.swap)
            opacity: root.swap
            text: root.player ? (root.player.trackArtist || root.player.identity) : ""
            textFormat: Text.PlainText
            color: root.accent
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        // ----- Перемотка: волна бежит, пока играет -----
        Item {
            id: seek
            width: parent.width
            height: 22
            y: 58

            property real phase: 0
            property real amp: root.player && root.player.isPlaying && !root.dragging ? 3 + root.beat * 2 : 0
            Behavior on amp { NumberAnimation { duration: 200 } }
            readonly property real head: width * root.fraction

            FrameAnimation {
                running: root.active && root.player !== null && root.player.isPlaying
                onTriggered: seek.phase = (seek.phase + frameTime * 6) % (Math.PI * 2)
            }
            function wave() {
                var d = "M 0 11"
                for (var x = 0; x < head; x += 3)
                    d += " L " + x + " " + (11 + Math.sin(x / 5 - phase) * amp)
                return d + " L " + head + " " + (11 + Math.sin(head / 5 - phase) * amp)
            }

            Rectangle {
                x: seek.head; y: 9.5
                width: parent.width - x; height: 3; radius: 1.5
                color: "#2C2C2C"
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 3
                    strokeColor: root.accent
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: seek.wave() }
                }
            }
            Rectangle {
                width: 4
                height: seekArea.containsMouse || root.dragging ? 18 : 12
                radius: 2
                color: root.textColor
                anchors.verticalCenter: parent.verticalCenter
                x: seek.head - 2
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            }
            Rectangle {      // время под курсором
                visible: root.canSeek && (seekArea.containsMouse || root.dragging)
                width: tip.implicitWidth + 10; height: 16; radius: 8
                y: -15
                x: Math.max(0, Math.min(parent.width - width, seekArea.mouseX - width / 2))
                color: "#262626"
                Text {
                    id: tip
                    anchors.centerIn: parent
                    text: root.time(Math.max(0, Math.min(1, seekArea.mouseX / seek.width)) * root.length)
                    color: root.textColor
                    font.pixelSize: 10
                }
            }
            MouseArea {
                id: seekArea
                anchors.fill: parent
                enabled: root.canSeek
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                function pick(x) { root.dragFraction = Math.max(0, Math.min(1, x / width)) }
                onPressed: mouse => pick(mouse.x)
                onPositionChanged: mouse => { if (pressed) pick(mouse.x) }
                onReleased: root.player.position = root.dragFraction * root.length
            }
        }

        Text {
            y: 82
            text: root.length > 0 ? root.time(root.fraction * root.length) : "--:--"
            color: root.dimColor
            font.pixelSize: 10
        }
        Text {
            y: 82
            anchors.right: parent.right
            text: root.length > 0 ? root.time(root.length) : "--:--"
            color: root.dimColor
            font.pixelSize: 10
        }
        Text {
            id: badge
            y: 80
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.accent
            font.pixelSize: 12
            font.bold: true
            opacity: 0
            SequentialAnimation {
                id: badgeAnim
                NumberAnimation { target: badge; property: "opacity"; to: 1; duration: 90 }
                PauseAnimation { duration: 500 }
                NumberAnimation { target: badge; property: "opacity"; to: 0; duration: 250 }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 44
            spacing: 8

            IconButton {
                icon: "M19 5 L9 12 L19 19 Z M5 5 H8 V19 H5 Z"
                available: root.player !== null && root.player.canGoPrevious
                onActivated: root.player.previous()
            }
            IconButton {
                icon: "M12 6 L3 12 L12 18 Z M21 6 L12 12 L21 18 Z"
                available: root.canSeek
                onActivated: root.nudge(-10)
            }
            IconButton {
                primary: true
                icon: root.player && root.player.isPlaying ? root.pauseIcon : root.playIcon
                available: root.player !== null && root.player.canTogglePlaying
                onActivated: root.player.togglePlaying()
            }
            IconButton {
                icon: "M3 6 L12 12 L3 18 Z M12 6 L21 12 L12 18 Z"
                available: root.canSeek
                onActivated: root.nudge(10)
            }
            IconButton {
                icon: "M5 5 L15 12 L5 19 Z M16 5 H19 V19 H16 Z"
                available: root.player !== null && root.player.canGoNext
                onActivated: root.player.next()
            }
        }
    }
}
