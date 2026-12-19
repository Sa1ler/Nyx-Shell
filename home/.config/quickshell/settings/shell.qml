//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io

// Окно настроек Nyx. Запуск:  qs -p ~/.config/quickshell/settings
// Управление:  qs -p ~/.config/quickshell/settings ipc call settings toggle
ShellRoot {
    SettingsManager { id: settingsMgr }

    ThemeManager {
        id: themeManager
        settingsManager: settingsMgr
    }

    SoundManager {
        id: soundManager
        settingsManager: settingsMgr
    }

    IpcHandler {
        target: "settings"

        function toggle(): void { win.visible = !win.visible }
        function open(): void   { win.visible = true }
        function close(): void  { win.visible = false }
    }

    FloatingWindow {
        id: win

        title: "Nyx Settings"
        visible: false
        implicitWidth: 880
        implicitHeight: 580
        minimumSize: Qt.size(720, 480)
        color: themeManager.colors.background

        // Панель создаётся только пока окно открыто: в закрытом состоянии
        // от настроек остаются лишь менеджеры
        Loader {
            anchors.fill: parent
            active: win.visible
            sourceComponent: Panel {
                theme: themeManager.theme
                themeManager: themeManager
                soundManager: soundManager
                settingsManager: settingsMgr
                onClose: win.visible = false
            }
        }
    }
}
