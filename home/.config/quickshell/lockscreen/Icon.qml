import QtQuick
import QtQuick.Shapes

// Линейные значки 24x24, чтобы не зависеть от иконочных шрифтов
Item {
    id: root
    property string name: "lock"
    property color color: "white"
    property real size: 20

    readonly property var paths: ({
        lock:   "M6 11 H18 V20 H6 Z M8.5 11 V8 A3.5 3.5 0 0 1 15.5 8 V11",
        unlock: "M6 11 H18 V20 H6 Z M8.5 11 V7 A3.5 3.5 0 0 1 15.5 7",
        enter:  "M5 12 H19 M13 6 L19 12 L13 18",
        power:  "M12 3 V12 M7 6.5 A8 8 0 1 0 17 6.5",
        reboot: "M19 12 A7 7 0 1 1 16 6.3 M16 3 V7 H12",
        sleep:  "M19 14.500 A8 8 0 1 1 9.500 5 A6.500 6.500 0 0 0 19 14.500 Z",
        play:   "M8 5 L19 12 L8 19 Z",
        pause:  "M9 5 V19 M15 5 V19",
        check:  "M5 12.5 L10 17.5 L19 7"
    })

    width: size
    height: size
    Shape {
        width: 24; height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color; strokeWidth: 2; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.paths[root.name] }
        }
    }
}
