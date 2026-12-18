//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    SnowConfig { id: snowConfig }

    // qs -c snow ipc call snow toggle
    // qs -c snow ipc call snow set intensity 70
    IpcHandler {
        target: "snow"

        function toggle(): void { snowConfig.active = !snowConfig.active; snowConfig.saveSoon() }
        function on(): void     { snowConfig.active = true;  snowConfig.saveSoon() }
        function off(): void    { snowConfig.active = false; snowConfig.saveSoon() }
        function reset(): void  { snowConfig.resetDefaults() }

        function set(key: string, value: string): string {
            return snowConfig.setValue(key, value) ? "ok" : "unknown key or bad value: " + key
        }

        function get(): string { return snowConfig.dump() }
    }

    // Окно на каждый монитор
    Variants {
        model: Quickshell.screens

        SnowWindow {
            required property var modelData
            screen: modelData
            config: snowConfig
        }
    }
}
