import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris

// Анализ музыки: слушает cava, ловит бит и отдаёт числа острову.
// Ничего не рисует (рисует IslandSurface).
Item {
    id: root

    // ===== Настройки =====
    property bool enabledVisualizer: true
    property bool wanted: true            // остров выключает, когда эффекты не видны
    property bool requireMpris: true      // false = реагировать на любой звук в системе
    property bool publishValues: false    // массив values нужен только плееру
    property int fps: 45                  // 60 = плавнее, 30 = экономнее
    property real bassSensitivity: 1.0    // 1.3 = отзывчивее, 0.8 = спокойнее
    property real widthByLevel: 6         // px расширения от общей громкости
    property real widthByBass: 22         // px, пока звучит бас
    property real widthByBeat: 18         // px толчка на удар
    property real heightByLevel: 1
    property real heightByBass: 3
    property real heightByBeat: 4
    property real springStiffness: 0.14   // выше = резче
    property real springDamping: 0.3      // ниже = дольше «желе»

    // ===== Выходы =====
    property real expandW: 0
    property real expandH: 0
    property real glow: 0
    property vector4d bandsA
    property vector4d bandsB
    property vector4d bandsC
    property vector2d ring: Qt.vector2d(1, 1)
    property real phase: 0
    property var values: []               // 24 полосы, бас в центре (для плеера)

    readonly property bool playing: enabledVisualizer && wanted
        && (!requireMpris || Mpris.players.values.some(p => p.isPlaying))

    // Плавное включение/выключение, чтобы на паузе остров не дёргался
    property real presence: playing ? 1 : 0
    Behavior on presence { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

    // ===== Внутреннее состояние =====
    // Обычный JS-объект: массивы создаются один раз и переписываются на месте,
    // а изменения внутри не будят биндинги и не плодят мусор для GC
    readonly property var s: ({
        smooth: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        raw: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        history: [0, 0, 0, 0, 0], head: 0,
        level: 0, punch: 0, kick: 0, flash: 0, spring: 0, velocity: 0,
        peak: 0.3, lastBeat: 0, lastFrame: 0, ringA: 1, ringB: 1, next: 0,
        idle: true
    })

    function reset() {
        s.smooth.fill(0); s.raw.fill(0); s.history.fill(0)
        s.level = s.punch = s.kick = s.flash = s.spring = s.velocity = 0
        s.peak = 0.3
        s.lastFrame = 0
        s.ringA = s.ringB = 1
        s.idle = true
        expandW = expandH = glow = 0
        bandsA = bandsB = bandsC = Qt.vector4d(0, 0, 0, 0)
        ring = Qt.vector2d(1, 1)
        values = []
    }

    function ease(from, to, up, down, k) {
        return from + (to - from) * (1 - Math.pow(1 - (to > from ? up : down), k))
    }

    // Один кадр cava: "12;340;...;" — он же один кадр анимации
    function processFrame(line) {
        var st = s
        var now = Date.now()
        // k = длительность кадра в долях от 1/60 с
        var k = st.lastFrame ? Math.min(3, (now - st.lastFrame) * 0.06) : 1
        st.lastFrame = now

        var sum = 0, pos = 0
        for (var i = 0; i < 12; i++) {
            var end = line.indexOf(";", pos)
            var x = end < 0 ? 0 : Math.min(1, (parseInt(line.substring(pos, end)) || 0) / 1000)
            pos = end + 1
            st.raw[i] = x
            sum += x
        }

        // тишина и всё уже улеглось — не трогаем свойства, экран не перерисовывается
        if (st.idle && sum === 0) return

        // Бас: 3 нижние полосы. Максимум важнее среднего
        var a = st.raw[0], b = st.raw[1], c = st.raw[2]
        var bass = 0.7 * Math.max(a, b, c) + 0.1 * (a + b + c)

        // Шкала подстраивается под трек, так что тихий бас тоже заметен
        st.peak = Math.max(0.3, bass, st.peak * Math.pow(0.996, k))
        var norm = bass / st.peak
        var bassTarget = Math.min(1, Math.pow(Math.max(0, norm - 0.15) / 0.85, 1.6) * bassSensitivity)

        // Удар: заметный подъём относительно минимума за последние кадры
        var h = st.history
        var rise = norm - Math.min(h[0], h[1], h[2], h[3], h[4]) / st.peak
        if (norm > 0.35 && rise > 0.16 / bassSensitivity && now - st.lastBeat > 140) {
            var strength = Math.min(1, 0.4 + rise * 1.2)
            st.kick = strength
            st.velocity += 0.4 * strength
            st.lastBeat = now
            if (strength >= 0.7) {          // кольца только на сильные удары
                if (st.next === 0) st.ringA = 0
                else st.ringB = 0
                st.next = 1 - st.next
            }
        }
        h[st.head] = bass
        st.head = (st.head + 1) % h.length

        st.kick *= Math.pow(0.9, k)
        st.flash = ease(st.flash, st.kick, 0.35, 0.15, k)
        st.velocity += (-st.spring * springStiffness - st.velocity * springDamping) * k
        st.spring = Math.max(-0.5, Math.min(1.2, st.spring + st.velocity * k))
        st.level = ease(st.level, sum / 12, 0.2, 0.06, k)
        st.punch = ease(st.punch, bassTarget, 0.45, 0.14, k)
        st.ringA = Math.min(1, st.ringA + k / 31)   // ~520 мс
        st.ringB = Math.min(1, st.ringB + k / 31)

        var m = st.smooth, top = 0
        for (var j = 0; j < 12; j++) {
            m[j] = ease(m[j], st.raw[j], 0.35, 0.12, k)
            if (m[j] > top) top = m[j]
        }
        st.idle = sum === 0 && top < 0.003 && st.level < 0.003 && st.punch < 0.003
            && Math.abs(st.spring) < 0.003 && Math.abs(st.velocity) < 0.003
            && st.flash < 0.003 && st.ringA === 1 && st.ringB === 1

        expandW = (st.level * widthByLevel + st.punch * widthByBass + st.spring * widthByBeat) * presence
        expandH = (st.level * heightByLevel + st.punch * heightByBass + st.spring * heightByBeat) * presence
        glow = Math.min(1, st.flash * 0.8 + st.level * 0.4) * presence
        bandsA = Qt.vector4d(m[0], m[1], m[2], m[3])
        bandsB = Qt.vector4d(m[4], m[5], m[6], m[7])
        bandsC = Qt.vector4d(m[8], m[9], m[10], m[11])
        ring = Qt.vector2d(st.ringA, st.ringB)
        phase = (phase + k / 60) % (Math.PI * 20)   // период кратен всем скоростям в шейдере

        if (publishValues) {
            var v = new Array(24)
            for (var n = 0; n < 24; n++) v[n] = m[Math.floor(Math.abs(n - 11.5))]
            values = v
        }
    }

    Process {
        // cava работает только пока есть музыка (и пока идёт затухание)
        running: root.playing || root.presence > 0
        command: ["sh", "-c",
            'cfg="${XDG_RUNTIME_DIR:-/tmp}/nyx-cava.conf"\n' +
            'printf "%s\\n" ' +
            '"[general]" "framerate=' + root.fps + '" "bars=12" "autosens=1" ' +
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
}
