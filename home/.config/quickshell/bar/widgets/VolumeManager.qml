import QtQuick
import Quickshell.Services.Pipewire

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink && sink.audio ? sink.audio : null

    readonly property int volume: audio ? Math.max(0, Math.min(100, Math.round(audio.volume * 100))) : 0
    readonly property bool muted: audio ? audio.muted : false

    // false, пока значения не стабилизировались после старта / смены устройства
    property bool initialized: false

    signal adjusted()

    // Без трекера свойства узла не привязываются и остаются пустыми
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    // Окно стабилизации: все изменения громкости в течение него считаются
    // начальной загрузкой и попап не показывают. Каждое такое изменение
    // продлевает окно, поэтому ждём, пока значения перестанут прыгать.
    Timer {
        id: settleTimer
        interval: 400
        onTriggered: root.initialized = true
    }

    onAudioChanged: {
        initialized = false
        if (audio) settleTimer.restart()
        else settleTimer.stop()
    }

    onVolumeChanged: {
        if (initialized) adjusted()
        else if (audio) settleTimer.restart()
    }

    onMutedChanged: {
        if (initialized) adjusted()
        else if (audio) settleTimer.restart()
    }

    Component.onCompleted: if (audio) settleTimer.restart()

    function setVolume(percent) {
        if (!audio) return
        const target = Math.max(0, Math.min(100, Math.round(percent)))
        // При перетаскивании не шлём в PipeWire одно и то же значение повторно
        if (Math.round(audio.volume * 100) !== target) audio.volume = target / 100
    }

    function changeVolume(delta) {
        setVolume(volume + delta)
    }

    function toggleMute() {
        if (audio) audio.muted = !audio.muted
    }
}