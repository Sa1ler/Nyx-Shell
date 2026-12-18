import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win

    property var config: null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    // Overlay — снег виден поверх всех окон. Если нужно, чтобы
    // полноэкранные окна его перекрывали, замени на WlrLayer.Top
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "snow"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Окно существует только пока снег виден: после плавного
    // затухания оно скрывается и ничего не потребляет
    visible: snow.running

    // Пустая маска: все клики проходят сквозь окно
    mask: Region {}

    Snowfall {
        id: snow
        anchors.fill: parent
        config: win.config
    }
}
