//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"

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
        target: "topbar"

        // единая точка входа: nyx toggle theme / nyx close theme
        function toggle(mode: string): void { island.toggleByName(mode) }
        function close(mode: string): void  { island.closeByName(mode) }
    }

    DynamicIsland {
        id: island
        theme: themeManager.theme
        themeManager: themeManager
        soundManager: soundManager
        settingsManager: settingsMgr
    }
}
