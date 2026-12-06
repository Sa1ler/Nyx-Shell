import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    readonly property string device: "intel_backlight"
    readonly property string basePath: "/sys/class/backlight/" + device

    property int brightness: 0
    property int maxValue: 0
    property bool initialized: false

    // Целевое значение в процентах, которое ещё не подтверждено ядром (-1 = нет)
    property int pending: -1

    // Управление монитором udev: false на время паузы перед перезапуском
    property bool monitorEnabled: true
    property int restartAttempts: 0
    readonly property int maxRestartAttempts: 5

    signal adjusted()

    function applyRaw(raw) {
        if (maxValue <= 0 || isNaN(raw)) return
        var percent = Math.max(0, Math.min(100, Math.round(raw / maxValue * 100)))

        if (!initialized) {
            initialized = true
            brightness = percent
        } else if (percent !== brightness) {
            brightness = percent
            if (percent === pending) pending = -1
            adjusted()
        }
    }

    // max_brightness: читается один раз
    FileView {
        id: maxFile
        path: root.basePath + "/max_brightness"
        onLoaded: {
            root.maxValue = parseInt(text(), 10)
            curFile.reload()
        }
    }

    // brightness: перечитывается только по событию
    FileView {
        id: curFile
        path: root.basePath + "/brightness"
        onLoaded: root.applyRaw(parseInt(text(), 10))
    }

    // Единственный постоянный процесс: ядро будит его только при изменении.
    // Запускается, только когда подсветка существует (maxValue > 0): на машине без
    // intel_backlight (например, настольный ПК) процесс не создаётся вообще.
    Process {
        id: monitor
        running: root.maxValue > 0 && root.monitorEnabled
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--kernel", "--subsystem-match=backlight"]

        stdout: SplitParser {
            onRead: function(line) {
                // Процесс жив и выдаёт строки: серия неудачных перезапусков закончилась
                root.restartAttempts = 0
                if (line.indexOf("backlight") !== -1)
                    curFile.reload()
            }
        }

        // Перезапуск, если udevadm завершился сам. Число попыток ограничено,
        // иначе при отсутствии udevadm процесс создавался бы каждые 2 секунды вечно.
        onExited: {
            if (root.restartAttempts < root.maxRestartAttempts) {
                root.restartAttempts++
                root.monitorEnabled = false
                restartTimer.start()
            } else {
                console.warn("[BrightnessManager] udevadm monitor не запускается, слежение за яркостью отключено")
            }
        }
    }

    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: root.monitorEnabled = true
    }

    // Объединение частых вызовов: не больше одного brightnessctl за 40 мс
    Timer {
        id: flushTimer
        interval: 40
        onTriggered: {
            if (root.pending < 0) return
            Quickshell.execDetached(["brightnessctl", "-q", "set", root.pending + "%"])
            clearPending.restart()
        }
    }

    // Страховка: если udev-событие не пришло или значение округлилось иначе
    Timer {
        id: clearPending
        interval: 400
        onTriggered: root.pending = -1
    }

    function setBrightness(percent) {
        pending = Math.max(0, Math.min(100, Math.round(percent)))
        if (!flushTimer.running) flushTimer.start()
    }

    function changeBrightness(delta) {
        var base = pending >= 0 ? pending : brightness
        setBrightness(base + delta)
    }
}