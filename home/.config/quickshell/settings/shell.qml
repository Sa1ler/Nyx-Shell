//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Окно настроек Nyx. Запуск:  qs -p ~/.config/quickshell/settings
// Управление:  qs -p ~/.config/quickshell/settings ipc call settings toggle
ShellRoot {
    id: root

    SettingsManager { id: settingsMgr }

    ThemeManager {
        id: themeMgr
        settingsManager: settingsMgr
    }

    SoundManager {
        id: soundMgr
        settingsManager: settingsMgr
    }

    // want  — попап должен быть открыт (его ставит IPC / Esc / клик мимо)
    // shown — состояние для анимации. Включается с небольшой задержкой после
    //         want, когда окно уже показано, иначе анимация проигрывается
    //         «вхолостую» и пользователь видит готовое содержимое
    property bool want: false
    property bool shown: false

    onWantChanged: {
        if (want) {
            openTimer.restart()
        } else {
            openTimer.stop()
            shown = false
        }
    }

    Timer {
        id: openTimer
        interval: 50
        onTriggered: root.shown = root.want
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { root.want = !root.want }
        function open(): void   { root.want = true }
        function close(): void  { root.want = false }
    }

    PanelWindow {
        id: win

        // Окно живёт, пока идёт любая анимация закрытия
        visible: root.want || root.shown || card.opacity > 0.01 || dim.opacity > 0.01

        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "nyx-settings"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.want ? WlrKeyboardFocus.Exclusive
                                               : WlrKeyboardFocus.None

        // Затемнение фона + клик мимо карточки закрывает попап
        Rectangle {
            id: dim
            anchors.fill: parent
            color: "black"
            opacity: root.shown ? 0.35 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.want = false
            }
        }

        // Карточка по центру
        Item {
            id: card

            width: Math.min(880, win.width - 80)
            height: Math.min(580, win.height - 80)
            anchors.centerIn: parent

            opacity: root.shown ? 1 : 0
            scale: root.shown ? 1 : 0.92
            transform: Translate {
                y: root.shown ? 0 : 14
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }

            Behavior on opacity {
                NumberAnimation { duration: root.shown ? 220 : 160; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: root.shown ? 320 : 160
                    easing.type: root.shown ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 0.9
                }
            }

            // Поглощает клики внутри карточки, чтобы они не закрывали попап
            MouseArea { anchors.fill: parent }

            // Панель создаётся только пока попап виден
            Loader {
                anchors.fill: parent
                active: win.visible
                sourceComponent: Panel {
                    theme: themeMgr.theme
                    themeManager: themeMgr
                    soundManager: soundMgr
                    settingsManager: settingsMgr
                    radius: 18
                    onClose: root.want = false
                }
            }

            // Рамка поверх содержимого (чтобы её не перекрывал сайдбар)
            Rectangle {
                z: 10
                anchors.fill: parent
                radius: 18
                color: "transparent"
                border.width: 1
                border.color: themeMgr.colors.border
            }
        }
    }
}
