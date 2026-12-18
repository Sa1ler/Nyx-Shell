import QtQuick
import Quickshell
import Quickshell.Io

// Настройки снега. Хранятся в snow/config.json и применяются на лету:
// можно править файл руками или менять через IPC.
Item {
    id: root

    property bool active: true
    property int intensity: 50        // 0..100  — сколько снежинок
    property real speed: 1.0          // 0.1..4  — скорость падения
    property real flakeSize: 1.0      // 0.4..3  — размер снежинок
    property real wind: 0             // -300..300 px/s — постоянный ветер (минус = влево)
    property real turbulence: 1.0     // 0..3    — покачивание и порывы ветра
    property real flakeOpacity: 0.9   // 0.05..1 — прозрачность

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function dump() {
        return JSON.stringify({
            active: active,
            intensity: intensity,
            speed: speed,
            flakeSize: flakeSize,
            wind: wind,
            turbulence: turbulence,
            flakeOpacity: flakeOpacity
        }, null, 2)
    }

    function applyJson(txt) {
        var d
        try { d = JSON.parse(txt) } catch (e) { return }
        if (typeof d !== "object" || d === null) return

        if (d.active !== undefined)       active = !!d.active
        if (d.intensity !== undefined)    intensity = clamp(Math.round(Number(d.intensity)) || 0, 0, 100)
        if (d.speed !== undefined)        speed = clamp(Number(d.speed) || 1, 0.1, 4)
        if (d.flakeSize !== undefined)    flakeSize = clamp(Number(d.flakeSize) || 1, 0.4, 3)
        if (d.wind !== undefined)         wind = clamp(Number(d.wind) || 0, -300, 300)
        if (d.turbulence !== undefined)   turbulence = clamp(Number(d.turbulence) || 0, 0, 3)
        if (d.flakeOpacity !== undefined) flakeOpacity = clamp(Number(d.flakeOpacity) || 0.9, 0.05, 1)
    }

    function setValue(key, raw) {
        var v = parseFloat(raw)
        if (isNaN(v)) return false

        switch (key) {
        case "intensity":  intensity = clamp(Math.round(v), 0, 100); break
        case "speed":      speed = clamp(v, 0.1, 4); break
        case "size":
        case "flakeSize":  flakeSize = clamp(v, 0.4, 3); break
        case "wind":       wind = clamp(v, -300, 300); break
        case "turbulence": turbulence = clamp(v, 0, 3); break
        case "opacity":
        case "flakeOpacity": flakeOpacity = clamp(v, 0.05, 1); break
        default: return false
        }
        saveSoon()
        return true
    }

    function resetDefaults() {
        intensity = 50
        speed = 1.0
        flakeSize = 1.0
        wind = 0
        turbulence = 1.0
        flakeOpacity = 0.9
        saveSoon()
    }

    // Запись с задержкой, чтобы серия быстрых изменений не долбила диск
    function saveSoon() { saveTimer.restart() }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: file.setText(root.dump() + "\n")
    }

    FileView {
        id: file
        path: Quickshell.shellPath("config.json")
        watchChanges: true

        onFileChanged: reload()
        onLoaded: root.applyJson(text())
        // Файла ещё нет — создаём с настройками по умолчанию
        onLoadFailed: root.saveSoon()
    }
}
