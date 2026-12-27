import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Управление виджетами: хранение раскладки, окна на рабочем столе,
// режим расстановки и сама панель
Scope {
    id: root

    property var theme: null
    property var soundManager: null

    property bool opened: false
    property bool arranging: false
    property string selectedId: ""
    onOpenedChanged: if (!opened) arranging = false

    readonly property int grid: 10

    // ===== Каталог =====
    // Новый виджет = одна запись здесь. source: путь к QML ("widgets/Clock.qml").
    // Виджет получает свойства theme и config (config.options — его настройки).
    // options: { key, label, type: "bool" | "number" | "choice", def, min, max, step, values }
    readonly property var catalog: [
        { type: "blank", title: "Пустой блок", source: "", w: 240, h: 140, options: [] }
    ]
    function defFor(type) { return catalog.find(d => d.type === type) || null }

    // ===== Цвета =====
    function col(key, fallback) {
        return theme && theme.colors && theme.colors[key] ? theme.colors[key] : fallback
    }
    readonly property color cBg: col("background", "#141418")
    readonly property color cText: col("textPrimary", "#EDEDF0")
    readonly property color cDim: col("textSecondary", "#888888")
    readonly property color cAccent: col("accent", "#5B9BFF")
    readonly property color cBorder: col("border", "#2A2A2A")

    // ===== Данные =====
    property var items: []
    // Меняется только при добавлении и удалении, чтобы окна не пересоздавались
    property var ids: []
    property bool canSave: true
    readonly property var selected: find(selectedId)

    function find(id) { return items.find(i => i.id === id) || null }

    function commit(next, save) {
        items = next
        const n = next.map(i => i.id)
        if (n.join() !== ids.join()) ids = n
        if (save !== false) saveTimer.restart()
    }

    function update(id, patch) {
        commit(items.map(i => i.id === id ? Object.assign({}, i, patch) : i))
    }

    function setOption(id, key, value) {
        const it = find(id)
        if (!it) return
        const o = Object.assign({}, it.options)
        o[key] = value
        update(id, { options: o })
    }

    function screenFor(name) {
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    function add(type) {
        const d = defFor(type)
        const s = Quickshell.screens[0]
        if (!d || !s) return
        const options = {}
        d.options.forEach(o => options[o.key] = o.def)
        const shift = (items.length % 8) * 3 * grid
        const it = {
            id: type + "-" + Date.now(), type: type, screen: s.name,
            x: Math.round((s.width - d.w) / 2 / grid) * grid + shift,
            y: Math.round((s.height - d.h) / 2 / grid) * grid + shift,
            w: d.w, h: d.h, opacity: 0.85, radius: 18,
            enabled: true, locked: false, above: false, options: options
        }
        commit(items.concat([it]))
        selectedId = it.id
        arranging = true
        click()
    }

    function remove(id) {
        if (selectedId === id) selectedId = ""
        commit(items.filter(i => i.id !== id))
        click()
    }

    // Позиция и размер всегда остаются в пределах экрана
    function place(id, x, y, w, h) {
        const it = find(id)
        if (!it) return
        const s = screenFor(it.screen)
        w = Math.max(80, Math.min(s.width, w))
        h = Math.max(60, Math.min(s.height, h))
        x = Math.max(0, Math.min(s.width - w, x))
        y = Math.max(0, Math.min(s.height - h, y))
        update(id, { x: x, y: y, w: w, h: h })
    }

    function click() { if (soundManager) soundManager.play("click.wav") }
    function toggle() { opened = !opened; click() }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/widgets.json"
        printErrors: false
        onLoaded: {
            try {
                root.commit(JSON.parse(text()).items || [], false)
            } catch (e) {
                // Битый файл не затираем
                root.canSave = false
                console.warn("widgets.json не прочитан:", e)
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: if (root.canSave) file.setText(JSON.stringify({ items: root.items }, null, 2))
    }

    // ===== Виджеты на рабочем столе =====
    Variants {
        model: root.ids

        PanelWindow {
            id: win
            required property var modelData
            readonly property var cfg: root.find(modelData)
            readonly property var def: cfg ? root.defFor(cfg.type) : null

            screen: root.screenFor(cfg ? cfg.screen : "")
            visible: !!(cfg && cfg.enabled && def)
            color: "transparent"
            anchors { top: true; left: true }
            margins { left: win.cfg ? win.cfg.x : 0; top: win.cfg ? win.cfg.y : 0 }
            implicitWidth: cfg ? cfg.w : 1
            implicitHeight: cfg ? cfg.h : 1
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: cfg && cfg.above ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "nyx-widget"

            Rectangle {
                anchors.fill: parent
                radius: win.cfg ? win.cfg.radius : 0
                color: Qt.alpha(root.cBg, win.cfg ? win.cfg.opacity : 0)
            }

            Loader {
                id: content
                anchors.fill: parent
                source: win.def && win.def.source ? Qt.resolvedUrl(win.def.source) : ""
            }
            Binding { target: content.item; property: "theme"; value: root.theme; when: content.item !== null }
            Binding { target: content.item; property: "config"; value: win.cfg; when: content.item !== null }

            Text {
                anchors.centerIn: parent
                visible: !content.item
                text: win.def ? win.def.title : ""
                color: root.cDim
                font.pixelSize: 13
            }
        }
    }

    // ===== Режим расстановки =====
    // Рамки двигаются по неподвижному полноэкранному слою, поэтому перетаскивание не дрожит
    LazyLoader {
        active: root.arranging

        Variants {
            model: Quickshell.screens

            PanelWindow {
                id: editor
                required property var modelData
                screen: modelData
                color: Qt.rgba(0, 0, 0, 0.25)
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "nyx-widget-editor"

                Item {
                    id: canvas
                    anchors.fill: parent

                    MouseArea { anchors.fill: parent; onClicked: root.selectedId = "" }

                    Repeater {
                        model: root.ids

                        Rectangle {
                            id: frame
                            required property var modelData
                            readonly property var cfg: root.find(modelData)
                            readonly property bool current: root.selectedId === modelData

                            visible: !!(cfg && cfg.enabled)
                                     && root.screenFor(cfg.screen).name === editor.modelData.name
                            x: cfg ? cfg.x : 0
                            y: cfg ? cfg.y : 0
                            width: cfg ? cfg.w : 0
                            height: cfg ? cfg.h : 0
                            radius: cfg ? cfg.radius : 0
                            color: Qt.alpha(root.cAccent, current ? 0.14 : 0.05)
                            border.width: current ? 2 : 1
                            border.color: current ? root.cAccent : root.cDim

                            DragArea { anchors.fill: parent; cfg: frame.cfg; scene: canvas }

                            Rectangle {
                                visible: frame.current && !!frame.cfg && !frame.cfg.locked
                                anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                                width: 14; height: 14; radius: 7
                                color: root.cAccent
                                DragArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    resize: true
                                    cfg: frame.cfg
                                    scene: canvas
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Перемещение и изменение размера. Shift отключает привязку к сетке
    component DragArea: MouseArea {
        property var cfg: null
        property Item scene: null
        property bool resize: false
        property point start
        property var origin: null

        cursorShape: cfg && cfg.locked ? Qt.ArrowCursor
                   : resize ? Qt.SizeFDiagCursor : Qt.SizeAllCursor
        preventStealing: true

        onPressed: function(mouse) {
            if (!cfg) return
            root.selectedId = cfg.id
            start = mapToItem(scene, mouse.x, mouse.y)
            origin = { x: cfg.x, y: cfg.y, w: cfg.w, h: cfg.h }
        }
        onPositionChanged: function(mouse) {
            if (!pressed || !origin || cfg.locked) return
            const p = mapToItem(scene, mouse.x, mouse.y)
            const step = mouse.modifiers & Qt.ShiftModifier ? 1 : root.grid
            const snap = v => Math.round(v / step) * step
            const dx = p.x - start.x, dy = p.y - start.y
            if (resize) root.place(cfg.id, origin.x, origin.y, snap(origin.w + dx), snap(origin.h + dy))
            else root.place(cfg.id, snap(origin.x + dx), snap(origin.y + dy), origin.w, origin.h)
        }
    }

    // ===== Элементы панели =====
    component Label: Text {
        color: root.cText
        font.pixelSize: 13
        elide: Text.ElideRight
    }

    component Chip: Rectangle {
        id: chip
        property string text
        property bool on: false
        signal clicked()

        implicitWidth: chipText.implicitWidth + 24
        implicitHeight: 30
        radius: 10
        color: on ? root.cAccent : Qt.alpha(root.cText, hover.containsMouse ? 0.12 : 0.06)

        Label {
            id: chipText
            anchors.centerIn: parent
            text: chip.text
            color: chip.on ? root.cBg : root.cText
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    component Stepper: Item {
        id: st
        property string label
        property real value: 0
        property real step: 1
        property real min: 0
        property real max: 10000
        property string shown: Math.round(value)
        signal moved(real v)

        width: parent ? parent.width : 0
        height: 30
        function bump(d) { moved(Math.max(min, Math.min(max, value + d * step))) }

        Label { anchors.verticalCenter: parent.verticalCenter; text: st.label; color: root.cDim }
        Row {
            anchors.right: parent.right
            spacing: 6
            Chip { text: "−"; onClicked: st.bump(-1) }
            Label {
                width: 48; height: 30
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: st.shown
            }
            Chip { text: "+"; onClicked: st.bump(1) }
        }
    }

    // ===== Панель =====
    LazyLoader {
        active: root.opened

        PanelWindow {
            color: "transparent"
            anchors { top: true; bottom: true; right: true }
            margins { top: 48; bottom: 12; right: 12 }
            implicitWidth: 340
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            WlrLayershell.namespace: "nyx-widget-panel"

            Rectangle {
                anchors.fill: parent
                radius: 24
                color: root.cBg
                border.color: root.cBorder
                focus: true

                Keys.onPressed: function(e) {
                    const it = root.selected
                    const d = e.modifiers & Qt.ShiftModifier ? 1 : root.grid
                    const move = (dx, dy) => {
                        if (it && !it.locked) root.place(it.id, it.x + dx, it.y + dy, it.w, it.h)
                    }
                    if (e.key === Qt.Key_Escape) root.opened = false
                    else if (e.key === Qt.Key_Delete && it) root.remove(it.id)
                    else if (e.key === Qt.Key_Left) move(-d, 0)
                    else if (e.key === Qt.Key_Right) move(d, 0)
                    else if (e.key === Qt.Key_Up) move(0, -d)
                    else if (e.key === Qt.Key_Down) move(0, d)
                    else return
                    e.accepted = true
                }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 18
                    contentHeight: column.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: column
                        width: parent.width
                        spacing: 12

                        Item {
                            width: parent.width
                            height: 30
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Виджеты"
                                font.pixelSize: 18
                                font.weight: Font.DemiBold
                            }
                            Row {
                                anchors.right: parent.right
                                spacing: 6
                                Chip {
                                    text: root.arranging ? "Готово" : "Расставить"
                                    on: root.arranging
                                    onClicked: { root.arranging = !root.arranging; root.click() }
                                }
                                Chip { text: "✕"; onClicked: root.opened = false }
                            }
                        }

                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: root.catalog
                                Chip {
                                    required property var modelData
                                    text: "+ " + modelData.title
                                    onClicked: root.add(modelData.type)
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: root.cBorder }

                        Label {
                            visible: root.ids.length === 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            color: root.cDim
                            text: "На рабочем столе пусто. Добавьте блок кнопкой выше."
                        }

                        Repeater {
                            model: root.ids

                            Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property var cfg: root.find(modelData)
                                readonly property var def: cfg ? root.defFor(cfg.type) : null

                                width: column.width
                                height: 42
                                radius: 12
                                color: Qt.alpha(root.cAccent, root.selectedId === modelData ? 0.18 : 0)

                                MouseArea { anchors.fill: parent; onClicked: root.selectedId = row.modelData }

                                Label {
                                    anchors { left: parent.left; leftMargin: 10; right: actions.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    text: (row.def ? row.def.title : "Неизвестный тип") + " " + (row.index + 1)
                                    opacity: row.cfg && row.cfg.enabled ? 1 : 0.45
                                }
                                Row {
                                    id: actions
                                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                    spacing: 6
                                    Chip {
                                        text: row.cfg && row.cfg.enabled ? "Скрыть" : "Показать"
                                        onClicked: root.update(row.modelData, { enabled: !row.cfg.enabled })
                                    }
                                    Chip { text: "Убрать"; onClicked: root.remove(row.modelData) }
                                }
                            }
                        }

                        // ----- Настройки выбранного -----
                        Column {
                            id: props
                            readonly property var it: root.selected
                            readonly property var def: it ? root.defFor(it.type) : null
                            visible: it !== null
                            width: parent.width
                            spacing: 8

                            function patch(p) { if (it) root.update(it.id, p) }
                            function geom(w, h) { if (it) root.place(it.id, it.x, it.y, w, h) }

                            Rectangle { width: parent.width; height: 1; color: root.cBorder }

                            Stepper {
                                label: "Ширина"; step: 20; min: 80
                                value: props.it ? props.it.w : 0
                                onMoved: v => props.geom(v, props.it.h)
                            }
                            Stepper {
                                label: "Высота"; step: 20; min: 60
                                value: props.it ? props.it.h : 0
                                onMoved: v => props.geom(props.it.w, v)
                            }
                            Stepper {
                                label: "Непрозрачность фона"; step: 0.05; min: 0; max: 1
                                value: props.it ? props.it.opacity : 0
                                shown: Math.round(value * 100) + "%"
                                onMoved: v => props.patch({ opacity: v })
                            }
                            Stepper {
                                label: "Скругление"; step: 2; max: 60
                                value: props.it ? props.it.radius : 0
                                onMoved: v => props.patch({ radius: v })
                            }

                            Flow {
                                width: parent.width
                                spacing: 6
                                Chip {
                                    text: "Закрепить"
                                    on: !!props.it && props.it.locked
                                    onClicked: props.patch({ locked: !props.it.locked })
                                }
                                Chip {
                                    text: "Поверх окон"
                                    on: !!props.it && props.it.above
                                    onClicked: props.patch({ above: !props.it.above })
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
                                        text: modelData.name
                                        on: !!props.it && root.screenFor(props.it.screen).name === modelData.name
                                        onClicked: {
                                            props.patch({ screen: modelData.name })
                                            root.place(props.it.id, props.it.x, props.it.y, props.it.w, props.it.h)
                                        }
                                    }
                                }
                            }

                            // Собственные настройки виджета из каталога
                            Repeater {
                                model: props.def ? props.def.options : []

                                Column {
                                    id: opt
                                    required property var modelData
                                    readonly property var value: props.it ? props.it.options[modelData.key] ?? modelData.def : modelData.def
                                    width: props.width
                                    spacing: 6

                                    Chip {
                                        visible: opt.modelData.type === "bool"
                                        text: opt.modelData.label
                                        on: opt.value === true
                                        onClicked: root.setOption(props.it.id, opt.modelData.key, !opt.value)
                                    }
                                    Stepper {
                                        visible: opt.modelData.type === "number"
                                        label: opt.modelData.label
                                        value: opt.modelData.type === "number" ? opt.value : 0
                                        step: opt.modelData.step ?? 1
                                        min: opt.modelData.min ?? 0
                                        max: opt.modelData.max ?? 100
                                        onMoved: v => root.setOption(props.it.id, opt.modelData.key, v)
                                    }
                                    Label {
                                        visible: opt.modelData.type === "choice"
                                        text: opt.modelData.label
                                        color: root.cDim
                                    }
                                    Flow {
                                        visible: opt.modelData.type === "choice"
                                        width: parent.width
                                        spacing: 6
                                        Repeater {
                                            model: opt.modelData.values || []
                                            Chip {
                                                required property var modelData
                                                text: modelData
                                                on: opt.value === modelData
                                                onClicked: root.setOption(props.it.id, opt.modelData.key, modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
