import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Логика: снимок экрана → блокировка → проверка пароля через PAM → разблокировка
Scope {
    id: root

    property var soundManager: null

    property bool locked: false     // настоящая блокировка сессии
    property bool shown: false      // шторка опущена
    property bool menu: false
    property string password: ""
    property string status: "idle"  // idle | checking | error | success
    property int attempts: 0
    property bool cyrillic: false
    property bool caps: false
    signal submitted()         // Enter: пароль ушёл на проверку
    signal refused()           // нажатие не принято
    function poke() { if (menu) idleTimer.restart(); fingerprint.revive() }

    // Отпечаток пальца
    readonly property alias fingerStatus: fingerprint.status
    readonly property alias fingerAvailable: fingerprint.available
    readonly property string fingerText:
          status === "success" ? (fingerprint.status === "success" ? "Палец распознан" : "")
        : fingerStatus === "success" ? ""
        : fingerStatus === "error" ? "Палец не распознан · осталось " + (fingerprint.maxFails - fingerprint.fails)
        : fingerStatus === "retry" ? "Не считалось — приложите ещё раз"
        : fingerStatus === "locked" ? "Слишком много попыток — введите пароль"
        : fingerStatus === "waiting" ? "Приложите палец" : ""

    FingerprintAuth {
        id: fingerprint
        wanted: root.shown
        onMatched: root.unlockByFinger()
        onMismatched: root.play("disconnect.wav")
    }

    function unlockByFinger() {
        if (!shown || status === "success") return
        errorTimer.stop()          // иначе он вернёт статус в idle
        status = "success"
        password = ""
        if (pam.active) pam.abort()
        play("connect.wav")
        successTimer.restart()
    }
    function readCaps() { capsDelay.restart() }
    // После ошибки новый ввод начинается с чистой строки
    function clearError() { if (status === "error") { errorTimer.stop(); password = ""; status = "idle" } }
    Timer { id: capsDelay; interval: 60; onTriggered: capsProc.running = true }
    Process {
        id: capsProc
        command: ["sh", "-c", "cat /sys/class/leds/*capslock*/brightness 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.caps = text.indexOf("1") >= 0 }
    }
    // Зависшая проверка не должна запирать ввод навсегда
    Timer {
        interval: 15000; running: root.status === "checking"
        onTriggered: { pam.abort(); root.fail() }
    }

    readonly property string shotDir: Quickshell.env("XDG_RUNTIME_DIR")
    // Страховка для первых проверок: NYX_LOCK_TEST=1 снимает блокировку через 40 с
    readonly property bool testMode: Quickshell.env("NYX_LOCK_TEST") === "1"

    function play(name) { if (soundManager) soundManager.play(name) }

    function lock() {
        if (shown || grab.running) return
        if (locked) {            // позвали, пока шторка ещё уезжала
            closeTimer.stop()
            quitTimer.stop()
            reset()
            shown = true
            return
        }
        grab.running = true
        grabTimeout.restart()
    }

    function reset() { password = ""; status = "idle"; menu = false; attempts = 0; errorTimer.stop(); readCaps() }

    function engage() {
        grabTimeout.stop()
        if (locked) return
        reset()
        shown = true
        locked = true
        play("swoosh.wav")
        if (testMode) testTimer.restart()
    }

    // Наружу не выставляется: вызывается только после успешной проверки
    function release() {
        if (!shown) return
        testTimer.stop()
        shown = false
        play("out.wav")
        closeTimer.restart()
    }

    function openMenu() {
        if (!menu) { menu = true; play("in.wav"); readCaps() }
        idleTimer.restart()
    }

    function type(ch) {
        if (status === "checking" || status === "success") return
        openMenu()
        fingerprint.revive()
        clearError()
        if (password.length >= 128) { refused(); return }
        cyrillic = /[\u0400-\u04FF]/.test(ch)
        password += ch
        play("click.wav")
    }

    function erase(all) {
        if (status === "checking" || status === "success") return
        clearError()
        if (password === "") { if (all) menu = false; return }
        password = all ? "" : password.slice(0, -1)
        idleTimer.restart()
    }

    function submit() {
        if (status !== "idle") return
        if (password.length === 0) { refused(); return }
        status = "checking"
        submitted()
        if (!pam.start()) {
            console.warn("PAM: не удалось запустить проверку, смотри pam/password.conf")
            fail()
        }
    }

    function fail() {
        status = "error"
        attempts++
        play("disconnect.wav")
        errorTimer.restart()
    }

    PamContext {
        id: pam
        configDirectory: "pam"
        config: "password.conf"
        onPamMessage: if (responseRequired) respond(root.password)
        onCompleted: function(result) {
            if (root.status !== "checking") return
            console.warn("PAM результат:", PamResult.toString(result))
            if (result === PamResult.Success) {
                root.status = "success"
                fingerprint.stop()
                root.play("connect.wav")
                successTimer.restart()
            } else root.fail()
        }
        onError: function(error) {
            console.warn("PAM ошибка:", PamError.toString(error))
            if (root.status === "checking") root.fail()
        }
    }

    // Снимок каждого монитора. Не вышло — блокируемся всё равно
    Process {
        id: grab
        command: ["sh", "-c",
            'umask 077; d="$1"; shift; for o; do grim -t ppm -o "$o" "$d/nyx-lock-$o.ppm" & done; wait',
            "sh", root.shotDir].concat(Quickshell.screens.map(s => s.name))
        onExited: root.engage()
    }
    Timer { id: grabTimeout; interval: 1500; onTriggered: root.engage() }

    Timer { id: successTimer; interval: 800; onTriggered: root.release() }
    Timer { id: errorTimer; interval: 900; onTriggered: { root.password = ""; root.status = "idle" } }
    Timer { id: testTimer; interval: 40000; onTriggered: root.release() }
    Timer {
        id: idleTimer
        interval: 20000
        onTriggered: if (root.status === "idle") { root.password = ""; root.menu = false }
    }
    // Даём композитору принять разблокировку и выходим: в фоне ничего не остаётся
    Timer { id: quitTimer; interval: 200; onTriggered: Qt.quit() }
    // Запустили локскрин — значит, надо блокировать
    Timer { interval: 100; running: true; onTriggered: root.lock() }
    Timer {
        id: closeTimer
        interval: 1300
        onTriggered: {
            root.locked = false
            root.password = ""
            Quickshell.execDetached(["sh", "-c", 'rm -f "$1"/nyx-lock-*.ppm', "sh", root.shotDir])
            quitTimer.start()
        }
    }
}
