//@ pragma Env QS_NO_RELOAD_POPUP=1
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

        // явное открытие (для nyx winter on) и состояние зимнего режима
        function open(mode: string): void   { island.openByName(mode) }
        function winter(): string           { return island.winterMode ? "on" : "off" }
    }

    DynamicIsland {
        id: island
        theme: themeManager.theme
        themeManager: themeManager
        soundManager: soundManager
        settingsManager: settingsMgr
    }
}
