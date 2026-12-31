import QtQuick
import qs.views
import qs.ui

// Виджет в режиме редактирования. Двигается внутри одного слоя за курсором,
// а окно на рабочем столе получает позицию один раз, после отпускания
Item {
    id: frame
    required property string wid
    property var store: null
    property Item surface: null
    property string screenName: ""
    property bool up: false

    readonly property var cfg: store.find(wid)
    readonly property bool current: store.selectedId === wid
    property bool held: false
    property bool settle: true       // плавно доезжать до позиции
    property bool ready: false
    property real lx: 0
    property real ly: 0
    property real lw: 0
    property real lh: 0
    // удаление: лёгкий замах, затем сжатие с поворотом и растворение
    readonly property bool dying: store.dying.indexOf(wid) >= 0
    property real gone: dying ? 1 : 0
    Behavior on gone { NumberAnimation { duration: 400; easing.type: Easing.InBack; easing.overshoot: 2.2 } }
    scale: 1 - 0.5 * gone
    rotation: -6 * gone
    opacity: 1 - Math.max(0, gone)
    enabled: !dying
    Component.onCompleted: Qt.callLater(() => frame.ready = true)

    visible: !!cfg && store.screenFor(cfg.screen).name === screenName
    x: held ? lx : (cfg ? cfg.x : 0)
    y: held ? ly : (cfg ? cfg.y : 0)
    width: held ? lw : (cfg ? cfg.w : 0)
    height: held ? lh : (cfg ? cfg.h : 0)
    z: held ? 2 : current ? 1 : 0

    Behavior on x { enabled: frame.settle && frame.ready; NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }
    Behavior on y { enabled: frame.settle && frame.ready; NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }
    Behavior on width { enabled: frame.settle && frame.ready; NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }
    Behavior on height { enabled: frame.settle && frame.ready; NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }

    Item {
        anchors.fill: parent
        scale: frame.held ? 1.03 : 1
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        // при закрытии гаснет, когда окно на столе уже снова видно
        opacity: frame.up ? 1 : 0
        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation { duration: frame.up ? 0 : 120 }
                NumberAnimation { duration: 100 }
            }
        }

        // тень «приподнятого» виджета во время перетаскивания
        Surface {
            anchors.fill: parent
            radius: frame.cfg ? frame.cfg.radius : 0
            color: "transparent"; line: "transparent"
            opacity: frame.held ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        // Содержимое сразу получает итоговый размер и только масштабируется вслед за рамкой:
        // так оно не перестраивается на каждом кадре. При растягивании мышью размер живой
        WidgetView {
            id: view
            width: frame.held || !frame.cfg ? frame.width : frame.cfg.w
            height: frame.held || !frame.cfg ? frame.height : frame.cfg.h
            anchors.centerIn: parent
            scale: width > 0 && height > 0 ? Math.min(frame.width / width, frame.height / height) : 1
            store: frame.store; cfg: frame.cfg
            opacity: frame.cfg && frame.cfg.enabled ? 1 : 0.3
        }

        Rectangle {
            anchors.fill: parent
            radius: frame.cfg ? frame.cfg.radius : 0
            color: "#F87171"
            opacity: frame.dying ? 0.28 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        // тонкий контур, заметный только у выбранного и под курсором
        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: (frame.cfg ? frame.cfg.radius : 0) + 4
            color: "transparent"
            border.width: frame.current ? 2 : 1
            border.color: frame.current ? frame.store.cAccent : frame.store.cText
            opacity: !frame.up ? 0 : frame.current ? 1 : body.containsMouse ? 0.5 : frame.store.light ? 0.25 : 0.12
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
    }

    DragArea { id: body; anchors.fill: parent; hoverEnabled: true }

    Rectangle {
        anchors { right: parent.right; bottom: parent.bottom; margins: -9 }
        width: 14; height: 14; radius: 7
        color: frame.store.cBg
        border { width: 3; color: frame.store.cAccent }
        scale: frame.current && frame.cfg && !frame.cfg.locked ? 1 : 0
        visible: scale > 0
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        DragArea { anchors.fill: parent; anchors.margins: -10; resize: true }
    }

    Rectangle {
        visible: frame.held && frame.store.draggingId === frame.wid
        anchors.horizontalCenter: parent.horizontalCenter
        y: frame.y > 48 ? -40 : frame.height + 14
        width: info.implicitWidth + 24; height: 28; radius: 14
        color: frame.store.cBg
        Text {
            id: info
            anchors.centerIn: parent
            color: frame.store.cText
            font.pixelSize: 12
            text: Math.round(frame.width) + " × " + Math.round(frame.height)
        }
    }

    component DragArea: MouseArea {
        property bool resize: false
        property point from
        property var origin: null

        cursorShape: frame.cfg && frame.cfg.locked ? Qt.ArrowCursor
                   : resize ? Qt.SizeFDiagCursor : Qt.SizeAllCursor
        preventStealing: true

        function finish() {
            if (!frame.held) return
            const t = frame.store.ghost
            frame.settle = true
            if (frame.store.draggingId && t) frame.store.place(frame.wid, t.x, t.y, t.w, t.h)
            frame.held = false
            frame.store.draggingId = ""
            frame.store.ghost = null
        }

        onPressed: function(mouse) {
            const c = frame.cfg
            if (!c) return
            frame.store.selectedId = c.id
            if (c.locked) return
            from = mapToItem(frame.surface, mouse.x, mouse.y)
            origin = { x: c.x, y: c.y, w: c.w, h: c.h }
            frame.lx = c.x; frame.ly = c.y; frame.lw = c.w; frame.lh = c.h
            frame.settle = false
            frame.held = true
        }
        onReleased: finish()
        onCanceled: finish()
        onPositionChanged: function(mouse) {
            if (!frame.held) return
            const p = mapToItem(frame.surface, mouse.x, mouse.y)
            const dx = p.x - from.x, dy = p.y - from.y
            const s = frame.store, W = frame.surface.width, H = frame.surface.height
            if (!s.draggingId && Math.abs(dx) + Math.abs(dy) < 4) return
            s.draggingId = frame.wid
            const free = mouse.modifiers & Qt.ShiftModifier
            let t
            if (resize) {
                frame.lw = s.clamp(origin.w + dx, 80, W - origin.x)
                frame.lh = s.clamp(origin.h + dy, 60, H - origin.y)
                t = free ? { x: origin.x, y: origin.y, w: Math.round(frame.lw), h: Math.round(frame.lh),
                             gx: -1, gy: -1, screen: frame.screenName }
                         : s.snapSize(frame.wid, origin.x, origin.y, frame.lw, frame.lh)
                if (t.gx >= 0) frame.lw = t.w
                if (t.gy >= 0) frame.lh = t.h
            } else {
                frame.lx = s.clamp(origin.x + dx, 0, W - origin.w)
                frame.ly = s.clamp(origin.y + dy, 0, H - origin.h)
                t = free ? { x: Math.round(frame.lx), y: Math.round(frame.ly), w: origin.w,
                             h: origin.h, gx: -1, gy: -1, screen: frame.screenName }
                         : s.snap(frame.wid, frame.lx, frame.ly, origin.w, origin.h)
                // виджет сам «встаёт» на ось; дельта считается от начала, поэтому он не застревает
                if (t.gx >= 0) frame.lx = t.x
                if (t.gy >= 0) frame.ly = t.y
            }
            s.ghost = t
        }
    }
}
