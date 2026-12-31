import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.editor
import qs.views

// Хранилище раскладки, каталог и окна виджетов.
// Редактор: editor/, вид виджетов: views/
Scope {
    id: root

    property var theme: null
    property var soundManager: null

    property bool opened: false
    property bool mounted: false       // редактор живёт до конца анимации закрытия
    property bool lifted: false        // виджеты сейчас рисует редактор, а не их окна
    property bool hiddenAll: false
    property string selectedId: ""
    property string draggingId: ""
    property var ghost: null           // куда виджет встанет после отпускания
    property string dockScreen: ""
    property int gridSize: 20          // 0 — без сетки

    onOpenedChanged: {
        if (opened) {
            unmountTimer.stop()
            dockScreen = screenFor(focusedName()).name
            mounted = true
            liftTimer.restart()
        } else {
            liftTimer.stop()
            lifted = false
            draggingId = ""
            ghost = null
            unmountTimer.restart()
        }
        play(opened ? "in.wav" : "out.wav")
    }
    onGridSizeChanged: saveTimer.restart()
    Timer { id: liftTimer; interval: 90; onTriggered: root.lifted = true }
    Timer { id: unmountTimer; interval: 340; onTriggered: root.mounted = false }

    // ===== Каталог =====
    // Категория -> виды. Новый вид часов — ещё одна запись в variants
    readonly property var catalog: [
        { type: "clock", title: "Часы", variants: [
            { id: "digital", title: "Цифры", source: "clock/DigitalClock.qml", w: 360, h: 180, bg: 0, options: [
                { key: "format", label: "Формат", type: "choice", def: "24 ч", values: ["24 ч", "12 ч"] },
                { key: "layout", label: "Расположение", type: "choice", def: "В строку", values: ["В строку", "Столбиком"] },
                { key: "font", label: "Шрифт", type: "choice", def: "Гротеск", values: ["Гротеск", "Антиква", "Моно"] },
                { key: "weight", label: "Толщина", type: "number", def: 600, min: 100, max: 900, step: 100 },
                { key: "size", label: "Размер", type: "number", def: 80, min: 40, max: 100, step: 5 },
                { key: "tall", label: "Высота", type: "number", def: 100, min: 80, max: 180, step: 5 },
                { key: "seconds", label: "Секунды", type: "bool", def: false },
                { key: "date", label: "Дата", type: "bool", def: true },
                { key: "tint", label: "Цветные минуты", type: "bool", def: true }
            ] },
            { id: "dome", title: "Material", source: "clock/DomeClock.qml", w: 260, h: 260, bg: 0, options: [
                { key: "shape", label: "Форма", type: "choice", def: "Печенье", values: ["Печенье", "Цветок", "Круг", "Квадрат"] },
                { key: "tone", label: "Тон", type: "choice", def: "Тональный", values: ["Тональный", "Яркий", "Тёмный"] },
                { key: "marks", label: "Разметка", type: "choice", def: "Цифры", values: ["Цифры", "Точки", "Нет"] },
                { key: "sec", label: "Секунды", type: "choice", def: "Точка", values: ["Точка", "Стрелка", "Нет"] },
                { key: "date", label: "Дата", type: "bool", def: true },
                { key: "digits", label: "Время цифрами", type: "bool", def: false },
                { key: "spin", label: "Вращение формы", type: "bool", def: false },
            ] }
        ] },
        { type: "photo", title: "Фото", variants: [
            { id: "photo", title: "Фото", source: "photo/PhotoView.qml", w: 260, h: 260, bg: 0, options: [
                { key: "path", label: "Выбрать фото", type: "file", def: "" },
                { key: "shape", label: "Форма", type: "choice", def: "Прямоугольник", values: ["Прямоугольник", "Круг", "Печенье", "Цветок", "Сердце", "Соты", "Арка", "Полароид"] },
                { key: "filter", label: "Фильтр", type: "choice", def: "Нет", values: ["Нет", "Ч/Б", "Сепия", "В тон"] },
                { key: "zoom", label: "Приближение", type: "number", def: 100, min: 100, max: 300, step: 5 },
                { key: "posX", label: "Сдвиг по горизонтали", type: "number", def: 0, min: -50, max: 50, step: 1 },
                { key: "posY", label: "Сдвиг по вертикали", type: "number", def: 0, min: -50, max: 50, step: 1 },
                { key: "border", label: "Толщина рамки", type: "number", def: 0, min: 0, max: 24, step: 1 },
                { key: "frameColor", label: "Цвет рамки", type: "choice", def: "Белая", values: ["Белая", "Акцент", "Тёмная"] },
                { key: "tilt", label: "Наклон", type: "number", def: 0, min: -15, max: 15, step: 1 },
                { key: "shadow", label: "Тень", type: "bool", def: true }
            ] }
        ] },
        { type: "music", title: "Музыка", variants: [
            { id: "bars", title: "Полоски", source: "visualizer/VisualizerView.qml", w: 420, h: 160, bg: 0, options: [
                { key: "dir", label: "Направление", type: "choice", def: "Вверх", values: ["Вверх", "Вниз", "Влево", "Вправо", "Центр ↕", "Центр ↔"] },
                { key: "color", label: "Цвет", type: "choice", def: "Акцент", values: ["Акцент", "Белый", "Градиент"] },
                { key: "gain", label: "Чувствительность", type: "number", def: 100, min: 30, max: 200, step: 5 },
                { key: "count", label: "Количество", type: "number", def: 40, min: 8, max: 96, step: 2 },
                { key: "gap", label: "Промежуток", type: "number", def: 35, min: 0, max: 80, step: 5 },
                { key: "round", label: "Скруглённые", type: "bool", def: true },
                { key: "mirror", label: "Симметрия", type: "bool", def: false },
                { key: "reverse", label: "Обратный порядок", type: "bool", def: false }
            ] },
            { id: "wave", title: "Волна", source: "visualizer/VisualizerView.qml", w: 420, h: 160, bg: 0, options: [
                { key: "dir", label: "Направление", type: "choice", def: "Вверх", values: ["Вверх", "Вниз", "Влево", "Вправо", "Центр ↕", "Центр ↔"] },
                { key: "color", label: "Цвет", type: "choice", def: "Акцент", values: ["Акцент", "Белый", "Градиент"] },
                { key: "gain", label: "Чувствительность", type: "number", def: 100, min: 30, max: 200, step: 5 },
                { key: "count", label: "Детализация", type: "number", def: 32, min: 8, max: 96, step: 2 },
                { key: "fill", label: "Заливка", type: "number", def: 70, min: 0, max: 100, step: 5 },
                { key: "line", label: "Толщина линии", type: "number", def: 2, min: 0, max: 8, step: 1 },
                { key: "mirror", label: "Симметрия", type: "bool", def: false },
                { key: "reverse", label: "Обратный порядок", type: "bool", def: false }
            ] }
        ] },
        { type: "media", title: "Плеер", variants: [
            { id: "card", title: "Карточка", source: "player/MediaView.qml", w: 460, h: 180, bg: 0, options: [{ key: "tint", label: "Цвет из обложки", type: "bool", def: true }] },
            { id: "shape", title: "Фигура", source: "player/MediaView.qml", w: 260, h: 340, bg: 0, options: [{ key: "shape", label: "Форма", type: "choice", def: "Печенье", values: ["Печенье", "Цветок", "Круг", "Квадрат"] }, { key: "tint", label: "Цвет из обложки", type: "bool", def: true }] },
            { id: "disc", title: "Винил", source: "player/MediaView.qml", w: 300, h: 300, bg: 0, options: [{ key: "speed", label: "Скорость", type: "choice", def: "33", values: ["33", "45", "Медленно"] }, { key: "tint", label: "Цвет из обложки", type: "bool", def: true }] },
            { id: "aura", title: "Аура", source: "player/MediaView.qml", w: 420, h: 240, bg: 0, options: [{ key: "blur", label: "Размытие", type: "number", def: 80, min: 0, max: 100, step: 5 }, { key: "dim", label: "Затемнение", type: "number", def: 35, min: 0, max: 100, step: 5 }, { key: "tint", label: "Цвет из обложки", type: "bool", def: true }] }
        ] },
        { type: "blank", title: "Блок", variants: [
            { id: "blank", title: "Блок", source: "", w: 240, h: 140, bg: 0.8, options: [] }
        ] }
    ]
    function catFor(type) { return catalog.find(c => c.type === type) || null }
    function defFor(cfg) {
        const c = cfg ? catFor(cfg.type) : null
        return c ? (c.variants.find(v => v.id === cfg.variant) || c.variants[0]) : null
    }
    function defaults(def) {
        const o = {}
        def.options.forEach(x => o[x.key] = x.def)
        return o
    }

    // Смена вида: центр остаётся на месте, настройки прежнего вида запоминаются
    function setVariant(id, variant) {
        const it = find(id)
        if (!it || it.variant === variant) return
        const next = catFor(it.type).variants.find(v => v.id === variant)
        const saved = Object.assign({}, it.saved)
        saved[it.variant] = { options: it.options, w: it.w, h: it.h, opacity: it.opacity }
        const old = saved[variant] || { options: defaults(next), w: next.w, h: next.h, opacity: next.bg }
        update(id, { variant: variant, options: old.options, opacity: old.opacity, saved: saved })
        place(id, Math.round(it.x + (it.w - old.w) / 2), Math.round(it.y + (it.h - old.h) / 2), old.w, old.h)
        click()
    }

    // Раскладки из прошлой версии, где каждый вид был отдельным типом
    function migrate(i) {
        return upgrade(split(i))
    }
    // удалённые виды становятся «Цифрами», у «Купола» новые настройки
    function upgrade(i) {
        const gone = i.variant === "words" || i.variant === "texture" || i.variant === "stack"
        if (!gone && !(i.variant === "dome" && i.options?.tone === undefined)) return i
        const variant = gone ? "digital" : "dome"
        const def = catalog[0].variants.find(v => v.id === variant)
        return Object.assign({}, i, { variant: variant, options: defaults(def) },
                             gone ? { w: def.w, h: def.h } : {})
    }
    function split(i) {
        if (!["digital", "dome", "words", "blank"].includes(i.type) || i.variant) return i
        const options = Object.assign({}, i.options)
        if (options.h24 === false) options.format = "12 ч"
        return Object.assign({}, i, { type: i.type === "blank" ? "blank" : "clock", variant: i.type, options: options })
    }

    // ===== Цвета =====
    function col(key, fallback) {
        return theme && theme.colors && theme.colors[key] ? theme.colors[key] : fallback
    }
    readonly property color cBg: col("background", "#141418")
    readonly property bool light: cBg.hslLightness > 0.5

    // Цвета темы с проверкой контраста: слишком бледные на светлом фоне заменяются
    readonly property color rawText: col("textPrimary", light ? "#1A1B1F" : "#EDEDF0")
    readonly property color rawDim: col("textSecondary", "#888888")
    readonly property color rawAccent: col("accent", "#5B9BFF")
    readonly property color cText: !light || cBg.hslLightness - rawText.hslLightness > 0.45 ? rawText : "#1A1B1F"
    readonly property color cDim: !light || cBg.hslLightness - rawDim.hslLightness > 0.5 ? rawDim : "#5C5F66"
    readonly property color cAccent: !light || rawAccent.hslLightness <= 0.45 ? rawAccent
        : Qt.hsla(Math.max(0, rawAccent.hslHue), rawAccent.hslSaturation, 0.45, 1)
    readonly property color cBorder: col("border", light ? "#D5D6DA" : "#2A2A2A")
    readonly property color cDanger: light ? "#C62828" : "#F87171"

    // Эту тему получают сами виджеты
    readonly property var viewTheme: ({ light: light, colors: {
        background: cBg, textPrimary: cText, textSecondary: cDim, accent: cAccent, border: cBorder
    } })

    // Единая палитра: всё строится из цвета текста. На белом прозрачность нужна плотнее
    readonly property var pal: ({
        accent: cAccent, text: cText, dim: cDim, bg: cBg, danger: cDanger,
        ink: cAccent.hslLightness > 0.55 ? "#0B0B0D" : "#FFFFFF",
        fill: Qt.alpha(cText, light ? 0.07 : 0.05),
        hover: Qt.alpha(cText, light ? 0.14 : 0.11),
        line: Qt.alpha(cText, light ? 0.18 : 0.09)
    })

    // ===== Данные =====
    property var items: []
    property var ids: []               // меняется только при добавлении и удалении
    readonly property alias idModel: idList
    property bool canSave: true
    readonly property var selected: find(selectedId)
    ListModel { id: idList }

    function find(id) { return items.find(i => i.id === id) || null }

    function commit(next, save) {
        items = next
        const n = next.map(i => i.id)
        if (n.join() !== ids.join()) {
            ids = n
            for (let i = idList.count - 1; i >= 0; --i)
                if (!n.includes(idList.get(i).wid)) idList.remove(i)
            const have = []
            for (let j = 0; j < idList.count; ++j) have.push(idList.get(j).wid)
            n.filter(id => !have.includes(id)).forEach(id => idList.append({ wid: id }))
        }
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

    property string pickId: ""
    property string pickKey: ""
    function pickFile(id, key) {
        if (picker.running) return
        pickId = id
        pickKey = key
        opened = false
        picker.running = true
    }
    Process {
        id: picker
        command: ["sh", "-c", "if command -v zenity >/dev/null; then zenity --file-selection --file-filter='Фото | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG'; else kdialog --getopenfilename \"$HOME\" 'image/png image/jpeg image/webp'; fi"]
        stdout: StdioCollector { id: chosen }
        onExited: code => {
            const path = chosen.text.replace(/\n$/, "")
            if (code === 0 && path) root.setOption(root.pickId, root.pickKey, path)
            root.opened = true
            Qt.callLater(() => root.selectedId = root.pickId)
        }
    }

    function focusedName() { return Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "" }
    function screenFor(name) {
        return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
    }

    // name — категория ("clock") или вид ("dome")
    function add(name) {
        const c = catalog.find(x => x.type === name || x.variants.some(v => v.id === name))
        const s = screenFor(opened ? dockScreen : focusedName())
        if (!c || !s) return false
        const d = c.variants.find(v => v.id === name) || c.variants[0]
        const shift = (items.length % 8) * 30
        const it = {
            id: d.id + "-" + Date.now(), type: c.type, variant: d.id, screen: s.name,
            x: Math.round((s.width - d.w) / 2) + shift,
            y: Math.round((s.height - d.h) / 4) + shift,
            w: d.w, h: d.h, opacity: d.bg, radius: 28,
            enabled: true, locked: false, above: false, options: defaults(d)
        }
        commit(items.concat([it]))
        selectedId = it.id
        hiddenAll = false
        opened = true
        click()
        return true
    }

    function duplicate(id) {
        const it = find(id)
        if (!it) return
        const copy = Object.assign({}, it, {
            id: it.type + "-" + Date.now(), options: Object.assign({}, it.options)
        })
        commit(items.concat([copy]))
        place(copy.id, it.x + 40, it.y + 40, it.w, it.h)
        selectedId = copy.id
        click()
    }

    // сначала проигрывается анимация, потом виджет убирается из списка
    property var dying: []
    function remove(id) {
        if (!id || dying.indexOf(id) >= 0) return
        if (selectedId === id) selectedId = ""
        dying = dying.concat([id])
        click()
        reaper.restart()
    }
    Timer {
        id: reaper
        interval: 420
        onTriggered: {
            const gone = dying
            dying = []
            commit(items.filter(i => gone.indexOf(i.id) < 0))
        }
    }

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function place(id, x, y, w, h) {
        const it = find(id)
        if (!it) return
        const s = screenFor(it.screen)
        w = clamp(w, 80, s.width)
        h = clamp(h, 60, s.height)
        update(id, { x: clamp(x, 0, s.width - w), y: clamp(y, 0, s.height - h), w: w, h: h })
    }

    // Прилипание: сначала к краям и центрам (экрана и соседей), иначе к сетке
    // пары [линия, точка виджета, радиус захвата, приоритет]: центр липнет только к центру,
    // край к краю, поэтому случайных прилипаний нет
    function axisMarks(size, total, others) {
        const m = [[total / 2, size / 2, 22, 6], [24, 0, 10, 0], [total - 24, size, 10, 0]]
        others.forEach(o => {
            const start = o[0], end = o[0] + o[1]
            m.push([start + o[1] / 2, size / 2, 14, 3])
            m.push([start, 0, 10, 1], [end, size, 10, 1])
            // встык с отступом 16 px
            m.push([end + 16, 0, 10, 0], [start - 16, size, 10, 0])
        })
        return m
    }
    function snapAxis(pos, size, total, others) {
        let best = null
        for (const [line, off, reach, rank] of axisMarks(size, total, others)) {
            const dist = Math.abs(pos + off - line)
            if (dist < reach && (!best || dist - rank < best.score))
                best = { score: dist - rank, pos: Math.round(line - off), line: line }
        }
        if (best) return best
        const g = gridSize || 1
        return { pos: Math.round(pos / g) * g, line: -1 }
    }
    // при растягивании к тем же линиям липнет правый или нижний край
    function snapEdge(start, size, total, others) {
        const lines = [total / 2, total - 24]
        others.forEach(o => lines.push(o[0], o[0] + o[1] / 2, o[0] + o[1]))
        const end = start + size
        const hit = lines.filter(l => Math.abs(end - l) < 10).sort((p, q) => Math.abs(end - p) - Math.abs(end - q))[0]
        if (hit !== undefined) return { size: hit - start, line: hit }
        // тот же размер, что у соседа
        const same = others.find(o => Math.abs(o[1] - size) < 10)
        if (same) return { size: same[1], line: -1 }
        const g = gridSize || 1
        return { size: Math.round(size / g) * g, line: -1 }
    }

    function neighbours(id, name) {
        return items.filter(i => i.id !== id && i.enabled && screenFor(i.screen).name === name)
    }
    function snap(id, x, y, w, h) {
        const s = screenFor(find(id).screen)
        const near = neighbours(id, s.name)
        const ax = snapAxis(x, w, s.width, near.map(i => [i.x, i.w]))
        const ay = snapAxis(y, h, s.height, near.map(i => [i.y, i.h]))
        return { x: clamp(ax.pos, 0, s.width - w), y: clamp(ay.pos, 0, s.height - h),
                 w: w, h: h, gx: ax.line, gy: ay.line, screen: s.name }
    }
    function snapSize(id, x, y, w, h) {
        const s = screenFor(find(id).screen)
        const near = neighbours(id, s.name)
        const ax = snapEdge(x, w, s.width, near.map(i => [i.x, i.w]))
        const ay = snapEdge(y, h, s.height, near.map(i => [i.y, i.h]))
        return { x: x, y: y, w: clamp(ax.size, 80, s.width - x), h: clamp(ay.size, 60, s.height - y),
                 gx: ax.line, gy: ay.line, screen: s.name }
    }

    function play(name) { if (soundManager) soundManager.play(name) }
    function click() { play("click.wav") }
    function toggle() { opened = !opened }
    function typeList() {
        return catalog.map(c => c.type + "  " + c.title + ": " + c.variants.map(v => v.id).join(", ")).join("\n")
    }
    function itemList() {
        return items.map(i => i.id + "  " + i.screen + "  " + i.x + "," + i.y + "  "
                              + i.w + "x" + i.h + (i.enabled ? "" : "  скрыт")).join("\n")
               || "виджетов нет"
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/widgets.json"
        printErrors: false
        blockLoading: true
        onLoaded: {
            try {
                const data = JSON.parse(text())
                root.commit((data.items || []).map(root.migrate), false)
                root.gridSize = data.grid ?? 20
            } catch (e) {
                root.canSave = false   // битый файл не затираем
                console.warn("widgets.json не прочитан:", e)
            }
        }
    }
    Timer {
        id: saveTimer
        interval: 400
        onTriggered: if (root.canSave)
            file.setText(JSON.stringify({ grid: root.gridSize, items: root.items }, null, 2))
    }

    // ===== Окна на рабочем столе =====
    Variants {
        model: root.ids

        PanelWindow {
            id: win
            required property var modelData
            readonly property var cfg: root.find(modelData)

            screen: root.screenFor(cfg ? cfg.screen : "")
            visible: !!(cfg && cfg.enabled) && !root.hiddenAll
            color: "transparent"
            anchors { top: true; left: true }
            margins { left: win.cfg ? win.cfg.x : 0; top: win.cfg ? win.cfg.y : 0 }
            implicitWidth: cfg ? cfg.w : 1
            implicitHeight: cfg ? cfg.h : 1
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: cfg && cfg.above ? WlrLayer.Top : WlrLayer.Bottom
            WlrLayershell.namespace: "nyx-widget"

            WidgetView {
                anchors.fill: parent
                store: root
                cfg: win.cfg
                opacity: root.lifted ? 0 : 1
            }
        }
    }

    LazyLoader {
        active: root.mounted

        Variants {
            model: Quickshell.screens

            Editor { store: root }
        }
    }
}
