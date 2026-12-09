//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io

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
        target: "controlcenter"

        // qs -c controlcenter ipc call controlcenter toggle panel
        function toggle(mode: string): void { panel.toggleByName(mode) }
        function close(mode: string): void  { panel.closeByName(mode) }
    }

    Panel {
        id: panel
        theme: themeManager.theme
        themeManager: themeManager
        soundManager: soundManager
        settingsManager: settingsMgr
    }
}