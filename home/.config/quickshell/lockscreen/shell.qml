//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    // Без перезагрузки на лету: она во время блокировки опасна
    Component.onCompleted: Quickshell.watchFiles = false

    SettingsManager { id: settingsMgr }
    ThemeManager { id: themeManager; settingsManager: settingsMgr }
    SoundManager { id: soundManager; settingsManager: settingsMgr }

    LockState { id: lockState; soundManager: soundManager }

    // Снять блокировку снаружи нельзя: только заблокировать и узнать состояние
    IpcHandler {
        target: "lockscreen"
        function lock(): void { lockState.lock() }
        function isLocked(): bool { return lockState.locked }
    }

    WlSessionLock {
        locked: lockState.locked

        LockSurface {
            state: lockState
            theme: themeManager.theme
        }
    }
}
