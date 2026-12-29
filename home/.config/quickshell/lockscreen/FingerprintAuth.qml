import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

// Отпечаток: отдельный PAM-процесс, работает параллельно паролю
Scope {
    id: fp

    property bool wanted: false        // экран заблокирован и ждёт вход
    property bool available: false     // есть сканер и записанный палец
    property string status: "off"      // off | waiting | retry | error | success | locked
    property int fails: 0
    property int crashes: 0            // подряд мгновенные сбои сканера
    property double startedAt: 0
    readonly property int maxFails: 5

    signal matched()
    signal mismatched()

    onWantedChanged: wanted ? begin() : stop()
    onAvailableChanged: if (wanted) begin()

    function begin() {
        fails = 0; crashes = 0
        status = available ? "waiting" : "off"
        if (available) restart.restart()
    }
    function stop() {
        restart.stop(); hint.stop(); back.stop()
        if (pam.active) pam.abort()
        if (status !== "success") status = "off"
    }
    // После серии сбоев (например, после сна) пробуем снова по действию пользователя
    function revive() {
        if (wanted && available && status === "off") { crashes = 0; status = "waiting"; restart.restart() }
    }

    Process {
        running: true
        command: ["sh", "-c", 'fprintd-list "$(id -un)" 2>/dev/null | grep -q "#[0-9]"']
        onExited: function(code) { fp.available = code === 0 }
    }

    // Небольшая пауза: шторка успевает опуститься, сканер — освободиться
    Timer {
        id: restart
        interval: 700
        onTriggered: {
            if (!fp.wanted || pam.active) return
            fp.startedAt = Date.now()
            if (!pam.start()) fp.status = "off"
        }
    }
    // Ошибка чтения без завершения проверки: «приложите ещё раз»
    Timer { id: hint; interval: 150; onTriggered: { fp.status = "retry"; back.restart() } }
    Timer { id: back; interval: 1400; onTriggered: if (fp.status === "retry" || fp.status === "error") fp.status = "waiting" }

    PamContext {
        id: pam
        configDirectory: "pam"
        config: "fingerprint.conf"
        onPamMessage: if (messageIsError) hint.restart()
        onCompleted: function(result) {
            hint.stop()
            if (!fp.wanted) return
            if (result === PamResult.Success) {
                fp.status = "success"
                fp.matched()
            } else if (result === PamResult.MaxTries || result === PamResult.Failed) {
                fp.crashes = 0
                fp.fails++
                fp.mismatched()
                if (fp.fails >= fp.maxFails) fp.status = "locked"
                else { fp.status = "error"; back.restart(); restart.restart() }
            } else fp.recover()
        }
        onError: function(error) {
            console.warn("Отпечаток, ошибка PAM:", PamError.toString(error))
            if (fp.wanted) fp.recover()
        }
    }

    // Таймаут — просто перезапуск; быстрые повторные сбои — пауза до действия пользователя
    function recover() {
        crashes = Date.now() - startedAt < 3000 ? crashes + 1 : 0
        if (crashes >= 3) status = "off"
        else restart.restart()
    }
}
