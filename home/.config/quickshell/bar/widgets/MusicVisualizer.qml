import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris

// Визуализатор музыки: слушает cava, ловит бит и отдаёт острову
// добавку к размеру и яркость свечения. Заодно рисует полоски спектра.
Item {
    id: root

    // ===== Входные параметры =====
    property color color: "#5B9BFF"
    property real sideMargin: 14

    // ===== Настройки =====
    property bool enabledVisualizer: true
    property bool wanted: true            // остров выключает, когда эффекты не видны
    property bool requireMpris: true      // false = реагировать на любой звук в системе
    readonly property int barCount: 24
    property real bassSensitivity: 1.0    // 1.3 = отзывчивее, 0.8 = спокойнее
    property real widthByLevel: 6         // px расширения от общей громкости
    property real widthByBass: 22         // px, пока звучит бас
    property real widthByBeat: 18         // px толчка на удар
    property real heightByLevel: 1
    property real heightByBass: 3
    property real heightByBeat: 4
    property real maxBarHeight: 10
    property real springStiffness: 0.14   // выше = резче
    property real springDamping: 0.3      // ниже = дольше «желе»

    // Второй цвет переливов: сдвиг по тону от акцента
    readonly property color color2: Qt.hsla(
        (Math.max(0, color.hslHue) + 0.16) % 1,
        Math.max(0.7, color.hslSaturation), 0.65, 1)

    signal beatHit(real strength)

    // ===== Выходы для острова =====
    readonly property real expandW: (level * widthByLevel + punch * widthByBass + spring * widthByBeat) * presence
    readonly property real expandH: (level * heightByLevel + punch * heightByBass + spring * heightByBeat) * presence
    readonly property real glow: Math.min(1, flash * 0.8 + level * 0.4) * presence

    // ===== Состояние =====
    readonly property bool playing: enabledVisualizer && wanted
        && (!requireMpris || Mpris.players.values.some(p => p.isPlaying))

    // Плавное включение/выключение, чтобы на паузе остров не дёргался
    property real presence: playing ? 1 : 0
    Behavior on presence { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

    property var values: []       // симметричный спектр: бас в центре
    property var targets: []      // последний кадр cava
    property real level: 0
    property real kick: 0         // вспышка на бит
    property real flash: 0        // она же, но сглаженная
    property real rawLevel: 0
    property real spring: 0       // смещение пружины
    property real velocity: 0
    property real bassPeak: 0.3   // недавний максимум баса, под него подстраивается шкала
    property real bassTarget: 0
    property real punch: 0        // сглаженный уровень баса 0..1
    property var bassHistory: []
    property double lastBeat: 0

    function reset() {
        values = []
        targets = []
        level = 0
        kick = 0
        flash = 0
        rawLevel = 0
        spring = 0
        velocity = 0
        bassPeak = 0.3
        bassTarget = 0
        punch = 0
        bassHistory = []
    }

    // Один кадр cava: "12;340;...;"
    function processFrame(line) {
        var parts = line.split(";")
        var raw = []
        var sum = 0
        for (var i = 0; i < barCount; i++) {
            var x = Math.min(1, (parseInt(parts[i]) || 0) / 1000)
            raw.push(x)
            sum += x
        }

        // Бас: нижние 6 полос (примерно до 130 Гц). Максимум важнее среднего,
        // потому что бочка часто сидит в одной-двух полосах
        var low = raw.slice(0, 6)
        var bass = 0.7 * Math.max.apply(null, low) + 0.3 * low.reduce((a, b) => a + b, 0) / low.length

        // Шкала подстраивается под трек, так что тихий бас тоже заметен
        bassPeak = Math.max(0.3, bass, bassPeak * 0.997)
        var norm = bass / bassPeak
        bassTarget = Math.min(1, Math.pow(Math.max(0, norm - 0.15) / 0.85, 1.6) * bassSensitivity)

        // Удар: заметный подъём относительно минимума за последние кадры
        var rise = bassHistory.length ? norm - Math.min.apply(null, bassHistory) / bassPeak : 0
        var now = Date.now()
        if (norm > 0.35 && rise > 0.16 / bassSensitivity && now - lastBeat > 140) {
            var strength = Math.min(1, 0.4 + rise * 1.2)
            kick = strength
            velocity += 0.4 * strength
            lastBeat = now
            beatHit(strength)
        }
        bassHistory = bassHistory.concat(bass).slice(-5)
        rawLevel = sum / barCount

        var v = []
        for (var k = 0; k < barCount; k++) {
            var d = Math.floor(Math.abs(k - (barCount - 1) / 2))
            v.push((raw[d * 2] + raw[d * 2 + 1]) / 2)
        }
        targets = v
    }

    // Движение считается на каждом кадре монитора, а не по приходу данных cava,
    // поэтому оно ровное и на 60, и на 144 Гц
    // Не чаще ~60 раз в секунду даже на 144-герцовом мониторе
    FrameAnimation {
        property real acc: 0
        running: root.presence > 0
        onTriggered: {
            acc += frameTime
            if (acc < 0.0155) return
            root.step(Math.min(2, acc * 60))
            acc = 0
        }
    }

    // k = длительность кадра в долях от 1/60 с
    function step(k) {
        function ease(from, to, rate) { return from + (to - from) * (1 - Math.pow(1 - rate, k)) }

        kick *= Math.pow(0.9, k)
        flash = ease(flash, kick, kick > flash ? 0.35 : 0.15)

        // Пружина: толчок, перелёт и затухающее покачивание
        velocity += (-spring * springStiffness - velocity * springDamping) * k
        spring = Math.max(-0.5, Math.min(1.2, spring + velocity * k))

        level = ease(level, rawLevel, rawLevel > level ? 0.2 : 0.06)
        punch = ease(punch, bassTarget, bassTarget > punch ? 0.45 : 0.14)

        values = targets.map(function(t, i) {
            var prev = values[i] || 0
            return ease(prev, t, t > prev ? 0.35 : 0.12)
        })
    }

    Process {
        // cava работает только пока есть музыка (и пока идёт затухание)
        running: root.playing || root.presence > 0
        command: ["sh", "-c",
            'cfg="${XDG_RUNTIME_DIR:-/tmp}/nyx-cava.conf"\n' +
            'printf "%s\\n" ' +
            '"[general]" "framerate=45" "bars=' + root.barCount + '" "autosens=1" ' +
            '"lower_cutoff_freq=30" "higher_cutoff_freq=12000" ' +
            '"[input]" "method=pipewire" "source=auto" ' +
            '"[output]" "method=raw" "raw_target=/dev/stdout" "data_format=ascii" ' +
            '"ascii_max_range=1000" "bar_delimiter=59" "frame_delimiter=10" ' +
            '"channels=mono" "mono_option=average" ' +
            '"[smoothing]" "noise_reduction=20" > "$cfg"\n' +
            // большой буфер захвата, чтобы cava не заставляла PipeWire работать с мелким
            'exec env PIPEWIRE_LATENCY=2048/48000 cava -p "$cfg"'
        ]
        stdout: SplitParser {
            onRead: data => root.processFrame(data)
        }
        onRunningChanged: if (!running) root.reset()
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 127) console.warn("MusicVisualizer: cava не установлена")
        }
    }

    // ===== Полоски спектра у нижнего края =====
    // Без музыки полосок не существует вовсе
    Loader {
        anchors.fill: parent
        active: root.presence > 0
        sourceComponent: Item {
            Row {
                id: spectrum
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                opacity: 0.65 * root.presence

                readonly property real barWidth: Math.max(1,
                    (root.width - root.sideMargin * 2 - spacing * (root.barCount - 1)) / root.barCount)

                Repeater {
                    model: root.barCount
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: spectrum.barWidth
                        height: 1 + (root.values[index] || 0) * root.maxBarHeight
                        radius: Math.min(width, height) / 2
                        // перелив от центра к краям
                        color: {
                            var t = Math.abs(index / (root.barCount - 1) - 0.5) * 2
                            var a = root.color, b = root.color2
                            return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
                        }
                    }
                }
            }
        }
    }
}
