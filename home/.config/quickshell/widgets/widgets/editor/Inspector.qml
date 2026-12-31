import QtQuick
import Quickshell
import qs.ui
import qs.views

// Настройки выбранного виджета: карточка рядом с ним
Item {
    id: box
    property var store: null
    property bool up: false
    property string screenName: ""
    property int page: 0

    readonly property var pal: store.pal
    readonly property var sel: store.selected
    readonly property bool open: up && !!sel && !store.draggingId
                                 && store.screenFor(sel.screen).name === screenName
    // помним последний виджет, чтобы карточка не пустела, пока гаснет
    property string lastId: ""
    onSelChanged: if (sel) lastId = sel.id
    readonly property var it: store.find(lastId)
    readonly property var cat: it ? store.catFor(it.type) : null
    readonly property var def: it ? store.defFor(it) : null
    // строки меняются только при смене вида, иначе ползунок пересоздаётся под пальцем
    readonly property string key: def ? it.type + "/" + def.id : ""
    readonly property var options: {
        const p = key.split("/")
        const c = key ? store.catFor(p[0]) : null
        return c ? c.variants.find(v => v.id === p[1]).options : []
    }

    property real bottomSpace: 16      // место под нижней панелью
    readonly property real topSpace: 66

    property string side: "right"
    property point pos: Qt.point(0, 0)
    property var pins: ({})             // куда пользователь сам перетащил, по виджетам
    readonly property bool manual: !!pins[lastId]
    property string placed: ""

    // пока курсор на карточке, она не уезжает из-под руки
    function replace() {
        if (!it || !parent || (hover.hovered && placed === lastId)) return
        placed = lastId
        const w = width, h = height, g = 16
        const maxX = parent.width - w - 16, maxY = parent.height - bottomSpace - h
        const fit = (x, y) => Qt.point(Math.round(Math.max(16, Math.min(x, maxX))),
                                       Math.round(Math.max(topSpace, Math.min(y, maxY))))
        if (pins[lastId]) { pos = fit(pins[lastId].x, pins[lastId].y); return }
        const cx = it.x + it.w / 2 - w / 2
        const cy = it.y <= maxY ? it.y : it.y + it.h - h
        const others = store.items.filter(o => o.id !== it.id && store.screenFor(o.screen).name === screenName)
        const over = (p, o) => Math.max(0, Math.min(p.x + w, o.x + o.w) - Math.max(p.x, o.x))
                             * Math.max(0, Math.min(p.y + h, o.y + o.h) - Math.max(p.y, o.y))
        let best = null
        const list = [["right", it.x + it.w + g, cy], ["left", it.x - g - w, cy],
                      ["bottom", cx, it.y + it.h + g], ["top", cx, it.y - g - h]]
        list.forEach((c, i) => {
            const p = fit(c[1], c[2])
            // прежняя сторона в приоритете, чтобы карточка не металась
            const score = over(p, it) * 20 + others.reduce((sum, o) => sum + over(p, o), 0)
                        + (c[0] === side ? 0 : 6000 + i * 1000)
            if (!best || score < best.score) best = { p: p, side: c[0], score: score }
        })
        side = best.side
        pos = best.p
    }
    readonly property string geometry: it ? [lastId, it.x, it.y, it.w, it.h, width, height, bottomSpace, open].join() : ""
    onGeometryChanged: Qt.callLater(replace)
    HoverHandler {
        id: hover
        // после ухода курсора двигаемся, только если закрываем сам виджет
        onHoveredChanged: if (!hovered && box.it && box.x < box.it.x + box.it.w && box.x + box.width > box.it.x
                              && box.y < box.it.y + box.it.h && box.y + box.height > box.it.y) box.replace()
    }
    x: pos.x
    y: pos.y

    width: 312
    // высота по содержимому, без пустоты внизу
    height: Math.min(540, parent.height - topSpace - bottomSpace, head.height + body.implicitHeight + foot.height + 56)
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.9
    visible: opacity > 0
    transformOrigin: side === "right" ? Item.Left : side === "left" ? Item.Right
                     : side === "bottom" ? Item.Top : Item.Bottom
    Behavior on opacity { NumberAnimation { duration: 160 } }
    Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
    Behavior on x { enabled: box.visible && !grip.pressed; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: box.visible && !grip.pressed; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    function patch(p) { if (it) store.update(it.id, p) }
    function toggle(p) { store.play("switch.wav"); patch(p) }

    component Card: Rectangle {
        default property alias content: inner.data
        width: parent.width
        height: inner.implicitHeight + 20
        radius: 18
        color: box.pal.fill
        Column { id: inner; x: 10; y: 10; width: parent.width - 20; spacing: 8 }
    }

    Surface { anchors.fill: parent; color: box.store.cBg; line: box.pal.line }

    // содержимое мягко въезжает при открытии, смене виджета и вкладки
    property real enter: 1
    NumberAnimation { id: enterAnim; target: box; property: "enter"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
    onOpenChanged: if (open) enterAnim.restart()
    onLastIdChanged: enterAnim.restart()
    onPageChanged: enterAnim.restart()

    // хвостик всегда смотрит на центр виджета
    Rectangle {
        readonly property string side: box.side
        readonly property bool across: side === "right" || side === "left"
        readonly property real cx: box.it ? box.it.x + box.it.w / 2 - box.x : 0
        readonly property real cy: box.it ? box.it.y + box.it.h / 2 - box.y : 0
        visible: !box.manual && (across ? cy > 16 && cy < box.height - 16 : cx > 16 && cx < box.width - 16)
        width: 14; height: 14; rotation: 45
        x: side === "right" ? -7 : side === "left" ? box.width - 7 : cx - 7
        y: side === "bottom" ? -7 : side === "top" ? box.height - 7 : cy - 7
        color: box.store.cBg
    }

    MouseArea { anchors.fill: parent; onWheel: wheel => wheel.accepted = true }

    Column {
        id: head
        x: 16; y: 16; width: parent.width - 32
        spacing: 12
            Item {
                width: parent.width; height: 36
                MouseArea {
                    id: grip
                    property point from
                    property point origin
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: mouse => { from = mapToItem(box.parent, mouse.x, mouse.y); origin = Qt.point(box.x, box.y) }
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        const p = mapToItem(box.parent, mouse.x, mouse.y)
                        const x = Math.max(8, Math.min(origin.x + p.x - from.x, box.parent.width - box.width - 8))
                        const y = Math.max(8, Math.min(origin.y + p.y - from.y, box.parent.height - box.height - 8))
                        box.pos = Qt.point(x, y)
                        box.pins = Object.assign({}, box.pins, { [box.lastId]: { x: x, y: y } })
                    }
                    onDoubleClicked: {
                        const p = Object.assign({}, box.pins)
                        delete p[box.lastId]
                        box.pins = p
                        box.placed = ""
                        box.replace()
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 4
                    Text { text: box.cat ? box.cat.title : ""; color: box.pal.text; font { pixelSize: 17; weight: Font.DemiBold } }
                    Text {
                        text: box.it ? (box.def?.title ?? "") + "  " + Math.round(box.it.w) + " × " + Math.round(box.it.h) : ""
                        color: box.pal.dim; font.pixelSize: 11
                    }
                }
                Chip {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 32; pal: box.pal; icon: "\uf00d"
                    onClicked: box.store.selectedId = ""
                }
            }
            Tabs {
                width: parent.width; pal: box.pal
                values: ["Вид", "Размещение"]
                current: values[box.page]
                onPicked: (value, i) => { box.store.click(); box.page = i }
            }

    }

    Flickable {
        id: scroll
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top
                  leftMargin: 16; rightMargin: 16; topMargin: 12; bottomMargin: 12 }
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Connections {
            target: box
            function onLastIdChanged() { scroll.contentY = 0 }
            function onPageChanged() { scroll.contentY = 0 }
        }

        Column {
            id: body
            width: parent.width
            spacing: 12
            opacity: box.enter
            transform: Translate { x: (1 - box.enter) * (box.page ? 24 : -24) }

            Grid {
                columns: 2
                id: kinds
                spacing: 8
                visible: box.page === 0 && !!box.cat && box.cat.variants.length > 1
                Repeater {
                    model: box.cat ? box.cat.variants : []
                    Rectangle {
                        id: kind
                        required property var modelData
                        readonly property bool on: box.def?.id === modelData.id
                        width: (body.width - 8) / 2; height: 84; radius: 16
                        color: on ? Qt.alpha(box.pal.accent, 0.12) : pick.containsMouse ? box.pal.hover : box.pal.fill
                        border { width: 1; color: on ? box.pal.accent : "transparent" }
                        scale: pick.pressed ? 0.94 : 1
                        Behavior on color { ColorAnimation { duration: 180 } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        WidgetView {
                            store: box.store
                            width: kind.modelData.w; height: kind.modelData.h
                            scale: Math.min((kind.width - 10) / width, 52 / height)
                            x: (kind.width - width) / 2; y: 32 - height / 2
                            cfg: ({ type: box.it?.type ?? "", variant: kind.modelData.id, opacity: 0, radius: 0,
                                    options: box.store.defaults(kind.modelData) })
                        }
                        Text {
                            anchors { bottom: parent.bottom; bottomMargin: 7; horizontalCenter: parent.horizontalCenter }
                            text: kind.modelData.title; color: box.pal.text
                            font { pixelSize: 11; weight: Font.Medium }
                        }
                        MouseArea {
                            id: pick
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: box.store.setVariant(box.it.id, kind.modelData.id)
                        }
                    }
                }
            }
            Column {
                width: parent.width
                spacing: 10
                visible: box.page === 0
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220 } }
                Repeater {
                    model: box.options
                    Column {
                        id: opt
                        required property var modelData
                        required property int index
                        // строки появляются каскадом
                        readonly property real shownPart: Math.max(0, Math.min(1, box.enter * 1.8 - index * 0.08))
                        opacity: shownPart
                        transform: Translate { y: (1 - opt.shownPart) * 12 }
                        readonly property string kind: modelData.type
                        readonly property var value: box.it?.options?.[modelData.key] ?? modelData.def
                        function set(v) { if (box.it) box.store.setOption(box.it.id, modelData.key, v) }
                        width: body.width
                        spacing: 6
                        Text { x: 2; visible: opt.kind === "choice"; text: opt.modelData.label; color: box.pal.dim; font.pixelSize: 12 }
                        Loader {
                            width: parent.width
                            sourceComponent: opt.kind === "file" ? file : opt.kind === "number" ? number : opt.kind === "bool" ? flag
                                             : opt.modelData.values.length > 4 ? chips : choice
                        }
                        Component {
                            id: file
                            Chip {
                                pal: box.pal; highlighted: true
                                label: opt.value ? "Заменить фото" : opt.modelData.label
                                onClicked: box.store.pickFile(box.it.id, opt.modelData.key)
                            }
                        }
                        Component {
                            id: chips
                            Flow {
                                spacing: 6
                                Repeater {
                                    model: opt.modelData.values
                                    Chip {
                                        required property var modelData
                                        pal: box.pal; label: modelData
                                        highlighted: opt.value === modelData
                                        onClicked: { box.store.click(); opt.set(modelData) }
                                    }
                                }
                            }
                        }
                        Component {
                            id: choice
                            Tabs {
                                pal: box.pal
                                values: opt.modelData.values
                                current: String(opt.value)
                                onPicked: v => { box.store.click(); opt.set(v) }
                            }
                        }
                        Component {
                            id: number
                            Slider {
                                pal: box.pal
                                label: opt.modelData.label
                                min: opt.modelData.min ?? 0; max: opt.modelData.max ?? 100; step: opt.modelData.step ?? 1
                                value: opt.value
                                reset: opt.modelData.def
                                onMoved: v => opt.set(v)
                            }
                        }
                        Component {
                            id: flag
                            SwitchRow {
                                pal: box.pal
                                label: opt.modelData.label
                                checked: !!opt.value
                                onClicked: { box.store.play("switch.wav"); opt.set(!checked) }
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 10
                visible: box.page === 1
                opacity: visible ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 220 } }
                Card {
                Slider {
                    width: parent.width; pal: box.pal; label: "Фон"; step: 0.05
                    value: box.it ? box.it.opacity : 0
                    shown: Math.round(value * 100) + "%"
                    onMoved: v => box.patch({ opacity: v })
                }
                Slider {
                    width: parent.width; pal: box.pal; label: "Скругление"; max: 60; reset: 28
                    value: box.it ? box.it.radius : 0
                    onMoved: v => box.patch({ radius: v })
                }
                }
                Card {
                SwitchRow {
                    width: parent.width; pal: box.pal; label: "Закрепить"
                    checked: !!box.it && box.it.locked
                    onClicked: box.toggle({ locked: !checked })
                }
                SwitchRow {
                    width: parent.width; pal: box.pal; label: "Поверх окон"
                    checked: !!box.it && box.it.above
                    onClicked: box.toggle({ above: !checked })
                }
                SwitchRow {
                    width: parent.width; pal: box.pal; label: "Показывать"
                    checked: !!box.it && box.it.enabled
                    onClicked: box.toggle({ enabled: !checked })
                }
                }
                Flow {
                    width: parent.width
                    spacing: 6
                    visible: Quickshell.screens.length > 1
                    Repeater {
                        model: Quickshell.screens
                        Chip {
                            required property var modelData
                            pal: box.pal; label: modelData.name
                            highlighted: !!box.it && box.store.screenFor(box.it.screen).name === modelData.name
                            onClicked: {
                                const w = box.it
                                box.patch({ screen: modelData.name })
                                box.store.place(w.id, w.x, w.y, w.w, w.h)
                            }
                        }
                    }
                }
            }

        }
    }

    // тонкий индикатор прокрутки
    Rectangle {
        visible: scroll.contentHeight > scroll.height + 1
        x: parent.width - 8; width: 3; radius: 1.5
        y: scroll.y + scroll.visibleArea.yPosition * scroll.height
        height: scroll.visibleArea.heightRatio * scroll.height
        color: box.pal.hover
    }

    Column {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
            Row {
                width: parent.width
                spacing: 8
                Chip { width: (box.width - 40) / 2; pal: box.pal; label: "Дублировать"; onClicked: box.store.duplicate(box.it.id) }
                Chip { width: (box.width - 40) / 2; pal: box.pal; label: "Удалить"; soft: true; tint: box.pal.danger; onClicked: box.store.remove(box.it.id) }
            }
    }
}
