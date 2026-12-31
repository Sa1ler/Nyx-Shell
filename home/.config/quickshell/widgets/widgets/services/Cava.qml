pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Один cava на все визуализаторы; работает, только пока есть хотя бы один.
// Слышит только плеер из виджета музыки, а не весь звук системы (см. cava.py)
Singleton {
    id: cava
    property int users: 0
    property var levels: []
    property bool failed: false
    property string last: ""

    // кого слушать: имя на D-Bus, название и desktop-файл плеера
    readonly property string target: {
        const p = Media.player
        return p ? [p.dbusName, p.identity, p.desktopEntry].join("\t") : ""
    }
    onTargetChanged: send()
    function send() { if (proc.running) proc.write(target + "\n") }

    Process {
        id: proc
        running: cava.users > 0
        stdinEnabled: true
        command: ["python3", Quickshell.shellDir + "/services/cava.py"]
        onStarted: { cava.failed = false; cava.send() }
        onExited: code => {
            cava.levels = []
            cava.last = ""
            if (cava.users > 0 && code !== 0) cava.failed = true
        }
        stderr: SplitParser { onRead: line => console.warn("cava:", line) }
        stdout: SplitParser {
            onRead: line => {
                if (line === cava.last) return    // в тишине ничего не перерисовываем
                cava.last = line
                cava.levels = line.split(";").filter(s => s !== "").map(s => Number(s) / 1000)
            }
        }
    }
}
