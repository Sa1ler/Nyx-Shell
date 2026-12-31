//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // Настройки лежат в config.json, меняются командой nyx overheat
    readonly property int limitTemp: cfg.limit
    readonly property int coolTemp: cfg.cool
    readonly property int window: 15                     // усреднение: 15 замеров по 2 с
    readonly property int snoozeMs: cfg.snooze * 60000   // пауза после разблокировки
    property var history: []                             // последние 2 минуты

    FileView {
        path: Quickshell.shellDir + "/config.json"
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: cfg
            property bool enabled: true
            property int limit: 95
            property int cool: 75
            property int snooze: 5
        }
    }

    property int temp: 0
    property string source: ""      // какой чип сейчас самый горячий
    property bool snoozed: false
    property bool testMode: false

    SettingsManager { id: settingsMgr }
    ThemeManager { id: themeManager; settingsManager: settingsMgr }

    function lock() { sessionLock.locked = true }

    function unlock() {
        sessionLock.locked = false
        testTimer.stop()
        if (!testMode) { snoozed = true; snoozeTimer.restart() }
        testMode = false
    }

    // Решение принимается по среднему за 30 секунд, а не по отдельным скачкам
    function update(value, kind) {
        source = kind
        history = history.concat(value).slice(-60)
        const recent = history.slice(-window)
        temp = Math.round(recent.reduce((sum, t) => sum + t, 0) / recent.length)

        if (temp <= coolTemp) { snoozed = false; snoozeTimer.stop() }
        if (cfg.enabled && recent.length === window && temp >= limitTemp && !snoozed && !sessionLock.locked) {
            testMode = false
            lock()
        }
    }

    Process {
        id: reader
        command: ["sh", Quickshell.shellDir + "/sensors.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(" ")
                const value = parseInt(parts[0])
                if (isNaN(value)) console.warn("overheat: датчик температуры не найден")
                else root.update(value, parts[1])
            }
        }
    }

    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: reader.running = true
    }

    Timer { id: snoozeTimer; interval: root.snoozeMs; onTriggered: root.snoozed = false }
    // Тестовая блокировка снимается сама, чтобы не запереть себя
    Timer { id: testTimer; interval: 30000; onTriggered: root.unlock() }

    IpcHandler {
        target: "overheat"
        function test(): void { root.testMode = true; testTimer.restart(); root.lock() }
        function status(): string {
            return root.source + " " + root.temp + "°C в среднем за 30 с" + (sessionLock.locked ? ", экран заблокирован" : root.snoozed ? ", пауза после разблокировки" : "")
        }
        function unlock(): void { root.unlock() }
        function isLocked(): bool { return sessionLock.locked }
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            color: "#0d0a0c"

            OverheatScreen {
                anchors.fill: parent
                theme: themeManager.theme
                temp: root.temp
                source: root.source
                coolTemp: root.coolTemp
                limitTemp: root.limitTemp
                history: root.history
                testMode: root.testMode
                onUnlockRequested: root.unlock()
            }
        }
    }
}
