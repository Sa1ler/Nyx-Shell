import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Управление внешними мониторами по HDMI.
// Картинка, звук, вход: ddcutil (DDC/CI). Режим и расположение: hyprctl eval (Lua-конфиг)
Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false
    signal close()

    // Если HDMI-порт виден в системе как DP-*, поменяйте на /^(HDMI|DP)-/
    readonly property var portPattern: /^HDMI/

    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color accent: colors ? colors.accent : "#5B9BFF"
    readonly property color fg: colors && colors.text ? colors.text : "#FFFFFF"
    readonly property color dim: colors ? colors.textSecondary : "#888888"
    readonly property color surface: Qt.rgba(1, 1, 1, 0.07)

    property var all: []
    property string selected: ""
    readonly property var externals: all.filter(m => portPattern.test(m.name))
    readonly property var mon: externals.find(m => m.name === selected) || externals[0] || null
    // Опорный экран: встроенный, а если его нет, любой другой включённый
    readonly property var base: {
        const others = all.filter(m => mon && m.name !== mon.name && !m.disabled)
        return others.find(m => /^(eDP|LVDS)/.test(m.name)) || others[0] || null
    }
    readonly property bool on: mon !== null && !mon.disabled

    property string message: ""
    property int countdown: 0
    property var previousSpec: null

    function click() { if (soundManager) soundManager.play("click.wav") }

    // ================= Hyprland =================
    Process {
        id: query
        command: ["hyprctl", "monitors", "all", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.all = JSON.parse(text) }
                catch (e) { root.message = "hyprctl не вернул список мониторов" }
            }
        }
    }
    Timer { id: refresh; interval: 600; onTriggered: query.running = true }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name.startsWith("monitor")) refresh.restart()
        }
    }

    Process {
        id: evalProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "ok") root.message = text.trim()
                refresh.restart()
            }
        }
    }

    readonly property var scales: {
        if (!on) return []
        return [1, 1.25, 1.333333, 1.5, 1.666667, 2].filter(s =>
            Math.abs(mon.width / s - Math.round(mon.width / s)) < 0.01 &&
            Math.abs(mon.height / s - Math.round(mon.height / s)) < 0.01)
    }
    readonly property var modes: mon && mon.availableModes
        ? mon.availableModes.map(s => {
            const p = s.replace("Hz", "").split("@")
            return { res: p[0], hz: parseFloat(p[1]) }
        }) : []
    readonly property string curRes: on ? mon.width + "x" + mon.height : ""
    readonly property var resolutions: modes.map(m => m.res).filter((r, i, a) => a.indexOf(r) === i)
    readonly property var rates: modes.filter(m => m.res === curRes).map(m => m.hz)
        .filter((r, i, a) => a.findIndex(x => Math.round(x) === Math.round(r)) === i)

    function logical(m, w, h, s, t) {
        return t % 2 ? [Math.round(h / s), Math.round(w / s)] : [Math.round(w / s), Math.round(h / s)]
    }
    function relation() {
        if (!on || !base) return "right"
        if (mon.mirrorOf !== "none") return "mirror"
        const bs = logical(base, base.width, base.height, base.scale, base.transform)
        if (mon.x >= base.x + bs[0]) return "right"
        if (mon.x < base.x) return "left"
        return mon.y < base.y ? "up" : "down"
    }
    function currentSpec() {
        if (mon.disabled) return { output: mon.name, disabled: true }
        const source = all.find(m => String(m.id) === mon.mirrorOf || m.name === mon.mirrorOf)
        const exact = scales.find(s => Math.abs(s - mon.scale) < 0.01)
        return {
            output: mon.name,
            mode: curRes + "@" + mon.refreshRate.toFixed(2),
            position: mon.x + "x" + mon.y,
            scale: exact || mon.scale,
            transform: mon.transform,
            mirror: source ? source.name : "",
            disabled: false
        }
    }
    function positionFor(where, spec) {
        if (!base || !spec.mode || spec.mode === "preferred") return "auto"
        const res = spec.mode.split("@")[0].split("x").map(Number)
        const me = logical(mon, res[0], res[1], spec.scale, spec.transform)
        const bs = logical(base, base.width, base.height, base.scale, base.transform)
        const x = where === "right" ? base.x + bs[0] : where === "left" ? base.x - me[0] : base.x
        const y = where === "down" ? base.y + bs[1] : where === "up" ? base.y - me[1] : base.y
        return x + "x" + y
    }
    function lua(spec) {
        const body = Object.keys(spec).map(k => k + " = " + JSON.stringify(spec[k])).join(", ")
        return "hl.monitor({ " + body + " })"
    }
    function send(spec) {
        evalProc.command = ["hyprctl", "eval", lua(spec)]
        evalProc.running = true
    }
    // Любое изменение экрана откатывается, если его не подтвердить
    function change(patch, where) {
        if (!mon || evalProc.running) return
        click()
        message = ""
        if (countdown === 0) previousSpec = currentSpec()
        let spec = Object.assign(currentSpec(), patch)
        if (mon.disabled) spec = { output: mon.name, mode: "preferred", position: "auto", scale: 1, disabled: false }
        else if (!spec.disabled) {
            const rel = where || relation()
            spec.mirror = rel === "mirror" && base ? base.name : ""
            spec.position = rel === "mirror" ? "auto" : positionFor(rel, spec)
        }
        send(spec)
        countdown = 12
    }
    function revert() {
        countdown = 0
        if (previousSpec) send(previousSpec)
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.countdown > 0
        onTriggered: if (root.countdown === 1) root.revert(); else root.countdown--
    }
    // Виджет закрыли, не подтвердив: тоже откат
    Component.onDestruction: {
        if (countdown > 0 && previousSpec)
            Quickshell.execDetached(["hyprctl", "eval", lua(previousSpec)])
    }

    function remember() {
        click()
        const text = externals.map(m => {
            if (m.disabled) return lua({ output: m.name, disabled: true })
            const source = all.find(x => String(x.id) === m.mirrorOf || x.name === m.mirrorOf)
            return lua({
                output: m.name,
                mode: m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2),
                position: source ? "auto" : m.x + "x" + m.y,
                scale: m.scale, transform: m.transform,
                mirror: source ? source.name : "", disabled: false
            })
        }).join("\n")
        Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" > \"$HOME/.config/hypr/nyx_monitors.lua\"", "sh", text])
        message = "Сохранено в ~/.config/hypr/nyx_monitors.lua"
    }

    // ================= DDC/CI =================
    property string bus: ""
    property var vcp: ({})       // код -> { value, max }
    property var choices: ({})   // код -> [{ code, label }]
    property string ddcState: "Поиск монитора по DDC/CI…"

    // Шина I2C не терпит параллельных команд: всё идёт через одну очередь.
    // Задания с одинаковым ключом заменяют друг друга (важно для ползунков)
    property var queue: []
    property var job: null
    property bool gotText: false
    property bool gotExit: false
    property string output: ""

    function enqueue(key, args, done) {
        queue = queue.filter(j => j.key !== key).concat([{ key: key, args: args, done: done }])
        next()
    }
    function next() {
        if (job || ddc.running || !queue.length) return
        job = queue[0]
        queue = queue.slice(1)
        gotText = false
        gotExit = false
        ddc.command = ["sh", "-c", "ddcutil \"$@\" 2>&1; echo \"rc=$?\"", "sh"].concat(job.args)
        ddc.running = true
    }
    function finish() {
        if (!gotText || !gotExit || !job) return
        const j = job
        job = null
        if (j.done) j.done(output, /rc=0\s*$/.test(output))
        next()
    }
    Process {
        id: ddc
        stdout: StdioCollector {
            onStreamFinished: { root.output = text; root.gotText = true; root.finish() }
        }
        onExited: { root.gotExit = true; Qt.callLater(root.finish) }
    }

    readonly property string monName: on ? mon.name : ""
    onMonNameChanged: probe()

    function probe() {
        bus = ""
        vcp = ({})
        choices = ({})
        queue = []
        if (!monName) return
        ddcState = "Поиск монитора по DDC/CI…"
        const name = monName
        enqueue("detect", ["detect", "--brief"], (out, ok) => {
            if (name !== root.monName) return
            const block = out.split(/\n(?=\S)/).find(b =>
                b.startsWith("Display") && new RegExp("card\\d+-" + name + "\\s").test(b + "\n"))
            const found = block ? block.match(/\/dev\/i2c-(\d+)/) : null
            if (!found) {
                root.ddcState = /rc=127/.test(out)
                    ? "Установите ddcutil: sudo pacman -S ddcutil"
                    : "Нет ответа по DDC/CI. Включите его в меню монитора и проверьте модуль i2c-dev"
                return
            }
            root.bus = found[1]
            root.readValues(name)
            root.readChoices(name)
        })
    }
    function readValues(name) {
        enqueue("get", ["--bus", bus, "getvcp", "10", "12", "62", "14", "60", "--brief"], out => {
            if (name !== root.monName) return
            const result = {}
            out.split("\n").forEach(line => {
                const p = line.trim().split(/\s+/)
                if (p[0] !== "VCP" || p[2] === "ERR") return
                const code = p[1].toUpperCase()
                if (p[2] === "C") result[code] = { value: +p[3], max: +p[4] || 100 }
                else result[code] = { value: parseInt(p[p.length - 1].replace("x", ""), 16) }
            })
            root.vcp = result
            root.ddcState = Object.keys(result).length ? "" : "Монитор не отдаёт настройки по DDC/CI"
        })
    }
    function readChoices(name) {
        enqueue("caps", ["--bus", bus, "capabilities"], out => {
            if (name !== root.monName) return
            const result = {}
            let code = ""
            out.split("\n").forEach(line => {
                const feature = line.match(/Feature:\s*([0-9A-F]{2})/i)
                if (feature) { code = feature[1].toUpperCase(); return }
                const v = line.match(/^\s+([0-9a-f]{2}):\s*(.+)$/i)
                if (v && (code === "14" || code === "60"))
                    (result[code] = result[code] || []).push({ code: parseInt(v[1], 16), label: v[2].trim() })
            })
            root.choices = result
        })
    }
    function setVcp(code, value) {
        if (!bus || !vcp[code]) return
        const copy = Object.assign({}, vcp)
        copy[code] = { value: value, max: copy[code].max }
        vcp = copy
        enqueue("set" + code, ["--bus", bus, "--noverify", "setvcp", code, String(value)], (out, ok) => {
            if (!ok) root.message = "Монитор отклонил команду"
        })
    }

    // Смена входа гасит картинку, поэтому только со второго нажатия
    property int armedInput: -1
    Timer { id: disarm; interval: 3000; onTriggered: root.armedInput = -1 }
    function pickInput(code) {
        click()
        if (armedInput !== code) { armedInput = code; disarm.restart(); return }
        armedInput = -1
        setVcp("60", code)
    }

    // ================= Элементы =================
    component Label: Text {
        color: root.dim
        font.pixelSize: 11
    }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool current: false
        property bool danger: false
        signal picked()
        implicitWidth: chipText.implicitWidth + 18
        implicitHeight: 26
        radius: 9
        color: current ? root.accent : danger ? "#B3404A"
             : area.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : root.surface
        Behavior on color { ColorAnimation { duration: 140 } }
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            font.pixelSize: 11
            font.weight: chip.current ? Font.DemiBold : Font.Normal
            color: chip.current ? "#000000" : root.fg
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.picked()
        }
    }

    // Строка чипов: если не помещаются, листается колесом или перетаскиванием
    component Strip: Flickable {
        id: strip
        default property alias chips: stripRow.data
        width: parent.width
        height: 26
        contentWidth: stripRow.width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Row { id: stripRow; spacing: 5 }
        WheelHandler {
            onWheel: event => strip.contentX = Math.max(0, Math.min(
                strip.contentWidth - strip.width, strip.contentX - event.angleDelta.y / 2))
        }
    }

    component Level: Item {
        id: level
        property string title: ""
        property string code: ""
        readonly property var data_: root.vcp[code]
        readonly property real part: data_ ? data_.value / data_.max : 0
        visible: data_ !== undefined
        width: parent.width
        height: 38
        function setAt(x) {
            const f = Math.max(0, Math.min(1, x / width))
            const v = Math.round(f * data_.max)
            if (v !== data_.value) root.setVcp(code, v)
        }
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: root.surface
            clip: true
            Rectangle {
                width: parent.width * level.part
                height: parent.height
                radius: 12
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.4)
            }
            Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: level.title
                color: root.fg
                font.pixelSize: 12
            }
            Text {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: Math.round(level.part * 100) + "%"
                color: root.fg
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            onPressed: mouse => level.setAt(mouse.x)
            onPositionChanged: mouse => level.setAt(mouse.x)
            onWheel: wheel => level.setAt(level.width * (level.part + (wheel.angleDelta.y > 0 ? 0.05 : -0.05)))
        }
    }

    // ================= Разметка =================
    Text {
        anchors.centerIn: parent
        visible: root.mon === null
        text: "HDMI-монитор не подключён"
        color: root.dim
        font.pixelSize: 14
    }

    Item {
        anchors.fill: parent
        anchors.margins: 4
        visible: root.mon !== null

        // Шапка
        Item {
            id: header
            width: parent.width
            height: 38
            Column {
                width: parent.width - headerButtons.width - 12
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: root.mon ? (root.mon.model || root.mon.description || root.mon.name) : ""
                    color: root.fg
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                Label {
                    text: !root.mon ? "" : root.mon.disabled ? root.mon.name + ", отключён"
                        : root.mon.name + ", " + root.curRes + ", " + Math.round(root.mon.refreshRate) + " Гц"
                }
            }
            Row {
                id: headerButtons
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 5
                Repeater {
                    model: root.externals.length > 1 ? root.externals : []
                    Chip {
                        required property var modelData
                        label: modelData.name
                        current: root.mon && modelData.name === root.mon.name
                        onPicked: if (root.countdown === 0) root.selected = modelData.name
                    }
                }
                Chip {
                    visible: root.on
                    label: root.mon && root.mon.dpmsStatus ? "Погасить" : "Разбудить"
                    onPicked: {
                        root.click()
                        const action = root.mon.dpmsStatus ? "disable" : "enable"
                        Hyprland.dispatch("hl.dsp.dpms({ action = \"" + action + "\", monitor = \"" + root.mon.name + "\" })")
                        refresh.restart()
                    }
                }
                Chip {
                    // Единственный активный экран отключить нельзя
                    visible: !root.on || root.base !== null
                    label: root.on ? "Отключить" : "Включить"
                    onPicked: root.change({ disabled: true })
                }
            }
        }

        // Левая колонка: сам монитор
        Column {
            anchors { top: header.bottom; topMargin: 12; left: parent.left }
            width: (parent.width - 16) / 2
            spacing: 7
            visible: root.on

            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                visible: root.ddcState !== ""
                text: root.ddcState
            }
            Level { title: "Яркость"; code: "10" }
            Level { title: "Контраст"; code: "12" }
            Level { title: "Громкость динамиков"; code: "62" }

            Label { text: "Цветовой режим"; visible: colorStrip.visible }
            Strip {
                id: colorStrip
                visible: root.vcp["14"] !== undefined && (root.choices["14"] || []).length > 0
                Repeater {
                    model: root.choices["14"] || []
                    Chip {
                        required property var modelData
                        label: modelData.label
                        current: root.vcp["14"] !== undefined && root.vcp["14"].value === modelData.code
                        onPicked: { root.click(); root.setVcp("14", modelData.code) }
                    }
                }
            }

            Label { text: "Вход монитора"; visible: inputStrip.visible }
            Strip {
                id: inputStrip
                visible: root.vcp["60"] !== undefined && (root.choices["60"] || []).length > 0
                Repeater {
                    model: root.choices["60"] || []
                    Chip {
                        required property var modelData
                        danger: root.armedInput === modelData.code
                        label: danger ? "Переключить?" : modelData.label
                        current: root.vcp["60"] !== undefined && root.vcp["60"].value === modelData.code
                        onPicked: if (!current) root.pickInput(modelData.code)
                    }
                }
            }
        }

        // Правая колонка: вывод из Hyprland
        Column {
            anchors { top: header.bottom; topMargin: 12; right: parent.right }
            width: (parent.width - 16) / 2
            spacing: 5
            visible: root.on

            Label { text: "Расположение"; visible: root.base !== null }
            Strip {
                visible: root.base !== null
                Repeater {
                    model: [["left", "Слева"], ["right", "Справа"], ["up", "Сверху"], ["down", "Снизу"], ["mirror", "Дубль"]]
                    Chip {
                        required property var modelData
                        label: modelData[1]
                        current: root.on && root.relation() === modelData[0]
                        onPicked: if (!current) root.change({}, modelData[0])
                    }
                }
            }
            Label { text: "Разрешение" }
            Strip {
                Repeater {
                    model: root.resolutions
                    Chip {
                        required property string modelData
                        label: modelData.replace("x", "×")
                        current: modelData === root.curRes
                        onPicked: {
                            if (current) return
                            const best = Math.max(...root.modes.filter(m => m.res === modelData).map(m => m.hz))
                            root.change({ mode: modelData + "@" + best.toFixed(2), scale: 1 })
                        }
                    }
                }
            }
            Label { text: "Частота" }
            Strip {
                Repeater {
                    model: root.rates
                    Chip {
                        required property real modelData
                        label: Math.round(modelData) + " Гц"
                        current: root.on && Math.round(root.mon.refreshRate) === Math.round(modelData)
                        onPicked: if (!current) root.change({ mode: root.curRes + "@" + modelData.toFixed(2) })
                    }
                }
            }
            Label { text: "Масштаб" }
            Strip {
                Repeater {
                    model: root.scales
                    Chip {
                        required property real modelData
                        label: Math.round(modelData * 100) + "%"
                        current: root.on && Math.abs(root.mon.scale - modelData) < 0.01
                        onPicked: if (!current) root.change({ scale: modelData })
                    }
                }
            }
            Label { text: "Поворот" }
            Strip {
                Repeater {
                    model: ["0°", "90°", "180°", "270°"]
                    Chip {
                        required property int index
                        required property string modelData
                        label: modelData
                        current: root.on && root.mon.transform === index
                        onPicked: if (!current) root.change({ transform: index })
                    }
                }
            }
        }

        // Низ: подтверждение или сохранение
        Item {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 26
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - footer.width - 10
                elide: Text.ElideRight
                color: root.countdown > 0 ? root.fg : root.dim
                text: root.countdown > 0 ? "Оставить изменения? Откат через " + root.countdown + " с" : root.message
            }
            Row {
                id: footer
                anchors.right: parent.right
                spacing: 5
                Chip {
                    visible: root.countdown > 0
                    label: "Вернуть"
                    onPicked: { root.click(); root.revert() }
                }
                Chip {
                    visible: root.countdown > 0
                    current: true
                    label: "Оставить"
                    onPicked: { root.click(); root.countdown = 0 }
                }
                Chip {
                    visible: root.countdown === 0 && root.mon !== null
                    label: "Запомнить"
                    onPicked: root.remember()
                }
            }
        }
    }
}
