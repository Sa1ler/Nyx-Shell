pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Один cava на все визуализаторы; работает, только пока есть хотя бы один
Singleton {
    id: cava
    property int users: 0
    property var levels: []
    property bool failed: false
    property string last: ""

    Process {
        running: cava.users > 0
        command: ["sh", "-c", "f=\"${XDG_RUNTIME_DIR:-/tmp}/qs-widgets-cava\"; printf '%s\\n' '[general]' 'bars=96' 'framerate=60' '[output]' 'method=raw' 'raw_target=/dev/stdout' 'data_format=ascii' 'ascii_max_range=1000' 'channels=mono' > \"$f\"; exec cava -p \"$f\""]
        onStarted: cava.failed = false
        onExited: code => { if (cava.users > 0 && code !== 0) cava.failed = true }
        stdout: SplitParser {
            onRead: line => {
                if (line === cava.last) return    // в тишине ничего не перерисовываем
                cava.last = line
                cava.levels = line.split(";").filter(s => s !== "").map(s => Number(s) / 1000)
            }
        }
    }
}
