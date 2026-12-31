//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DropExpensiveFonts
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.services    // views/ грузятся по пути, без этой строки плеер и cava не найдутся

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

    Panel {
        id: panel
        theme: themeManager.theme
        soundManager: soundManager
    }

    // qs -c widgets ipc call widgets toggle
    IpcHandler {
        target: "widgets"

        function toggle(): void { panel.toggle() }
        function open(): void   { panel.opened = true }
        function close(): void  { panel.opened = false }

        function add(type: string): string { return panel.add(type) ? "добавлен: " + type : "нет типа: " + type }
        function types(): string  { return panel.typeList() }
        function list(): string   { return panel.itemList() }
        function showAll(): void  { panel.hiddenAll = false }
        function hideAll(): void  { panel.hiddenAll = true }
    }
}
