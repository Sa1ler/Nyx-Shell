import QtQuick

// Симуляция снега.
//
// Реалистичность держится на нескольких вещах:
//  - у каждой снежинки своя «глубина» z: далёкие мелкие, медленные и бледные,
//    ближние крупные, быстрые и яркие (параллакс);
//  - у каждой своя фаза, частота и амплитуда покачивания, плюс лёгкий
//    «трепет» скорости падения, поэтому траектории не повторяются;
//  - общий ветер плавно меняется порывами (сумма медленных синусоид),
//    а ближние снежинки он сдувает сильнее далёких;
//  - у ближних снежинок мягкое гало, у дальних только ядро.
Item {
    id: root

    property var config: null

    // ===== Плавное включение / выключение =====
    readonly property bool wanted: config ? config.active : false
    property real fade: wanted ? 1 : 0
    Behavior on fade { NumberAnimation { duration: 1500; easing.type: Easing.InOutSine } }
    readonly property bool running: fade > 0.001

    // ===== Состояние симуляции =====
    property var flakes: []
    property real time: 0
    // Масштаб под разрешение: на 1080p равен 1
    readonly property real k: Math.max(0.75, height / 1080)

    // Прозрачность по слоям глубины (от дальних к ближним)
    readonly property var alphaByBin: [0.30, 0.50, 0.72, 0.95]

    function makeFlake(y) {
        // Дальних снежинок больше, чем ближних
        var z = Math.pow(Math.random(), 1.5)
        return {
            x: Math.random() * width,
            y: y,
            z: z,
            bin: Math.min(3, Math.floor(z * 4)),
            phase: Math.random() * 6.2832,
            freq: 0.6 + Math.random() * 1.6,
            amp: (4 + 14 * z) * (0.6 + Math.random() * 0.8),
            drift: (Math.random() - 0.5) * 8,
            speedJ: 0.8 + Math.random() * 0.4
        }
    }

    function step(dt) {
        if (!config || width <= 0 || height <= 0) return

        time += dt

        var sp = config.speed
        var turb = config.turbulence
        var sz = config.flakeSize
        var W = width
        var H = height
        var kk = k

        // Ветер: постоянный + плавные порывы
        var gust = turb * (Math.sin(time * 0.31) * 22
                         + Math.sin(time * 0.83 + 1.7) * 12
                         + Math.sin(time * 1.9 + 0.4) * 5)
        var wind = config.wind + gust

        // Сколько снежинок нужно (на очень больших экранах ограничиваем)
        var areaK = Math.min(2, (W * H) / (1920 * 1080))
        var n = Math.round(config.intensity / 100 * 450 * areaK)

        var fl = flakes
        // Первый запуск: заполняем весь экран; потом новые летят сверху
        var fromTop = fl.length > 0
        while (fl.length < n)
            fl.push(makeFlake(fromTop ? -Math.random() * H * 0.6 : Math.random() * H))

        var keep = []
        for (var i = 0; i < fl.length; i++) {
            var f = fl[i]
            var r = (0.9 + 2.3 * f.z) * sz * kk
            var depth = 0.35 + 0.65 * f.z

            var flutter = 1 + 0.18 * Math.sin(time * f.freq * 1.3 + f.phase * 2)
            var vy = (38 + 95 * f.z) * f.speedJ * sp * flutter * kk
            var vx = wind * depth
                   + Math.cos(time * f.freq + f.phase) * f.amp * f.freq * turb
                   + f.drift

            f.x += vx * dt
            f.y += vy * dt

            // Горизонтальный перенос по кругу
            var m = r * 3
            if (f.x < -m) f.x += W + 2 * m
            else if (f.x > W + m) f.x -= W + 2 * m

            if (f.y - r * 3 > H) {
                // Лишние (при снижении интенсивности) просто долетают и пропадают
                if (i >= n) continue
                f = makeFlake(-Math.random() * 40 * kk - r * 3)
            }
            keep.push(f)
        }
        flakes = keep
    }

    FrameAnimation {
        running: root.running
        onTriggered: {
            root.step(Math.min(frameTime, 0.05))
            canvas.requestPaint()
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            if (!root.running || !root.config) return

            var fl = root.flakes
            var base = root.config.flakeOpacity * root.fade
            var sz = root.config.flakeSize
            var kk = root.k
            var TAU = Math.PI * 2

            ctx.fillStyle = "#EEF6FF"

            // Проход 0: мягкое гало у ближних, проход 1: ядро.
            // Внутри прохода снежинки одного слоя рисуются одним путём
            for (var pass = 0; pass < 2; pass++) {
                for (var b = 0; b < 4; b++) {
                    ctx.globalAlpha = root.alphaByBin[b] * base * (pass === 0 ? 0.2 : 1.0)
                    ctx.beginPath()
                    for (var j = 0; j < fl.length; j++) {
                        var f = fl[j]
                        if (f.bin !== b) continue
                        var r = (0.9 + 2.3 * f.z) * sz * kk
                        if (pass === 0) {
                            if (f.z < 0.35) continue
                            r *= 2.2
                        }
                        ctx.moveTo(f.x + r, f.y)
                        ctx.arc(f.x, f.y, r, 0, TAU)
                    }
                    ctx.fill()
                }
            }
        }
    }
}
