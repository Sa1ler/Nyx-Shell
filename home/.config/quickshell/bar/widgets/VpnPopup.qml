import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: menu

    property var theme: null
    property var soundManager: null
    property bool active: false
    property var servers: []
    property var pings: []
    property int selected: 0
    property string vpnState: "inactive"
    property string error: ""
    property string ip: ""
    property string query: ""
    property bool adding: false
    signal close()

    readonly property bool on: vpnState === "active"
    readonly property bool busy: proc.running && proc.action !== "status"
    readonly property color accent: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color dim: theme && theme.colors ? theme.colors.textSecondary : "#8a8a93"
    readonly property color dangerColor: "#F87171"
    property bool byPing: false
    property bool hideIp: false
    readonly property var shown: {
        const l = servers.map((s, i) => ({ i: i, name: s.name, label: s.label }))
            .filter(s => s.name.toLowerCase().includes(query.toLowerCase()))
        const rank = s => pings[s.i] >= 0 ? pings[s.i] : 100000
        return byPing ? l.sort((a, b) => rank(a) - rank(b)) : l
    }

    readonly property var current: servers[selected]
    readonly property color faint: Qt.rgba(1, 1, 1, 0.05)
    function play(name) { if (soundManager) soundManager.play(name) }
    function connectTo(i) { play("click.wav"); run(["up", String(i)]) }
    function toggle() { play("switch.wav"); run([on ? "down" : "up"]) }
    function fastest() {
        let best = -1
        pings.forEach((ms, i) => { if (ms >= 0 && (best < 0 || ms < pings[best])) best = i })
        if (best >= 0) connectTo(best)
        else { error = "Сначала нажмите «Пинг»"; play("tip.wav") }
    }
    function script(args) { return ["python3", Quickshell.shellDir + "/../vpn/vpn.py"].concat(args) }
    function run(args, url) {
        if (proc.running) return
        if (args[0] !== "status") error = ""
        proc.action = args[0]
        proc.environment = url ? ({ NYX_SUB: url }) : ({})
        proc.command = script(args)
        proc.running = true
    }
    function probe(what) {
        if (extra.running) return
        extra.command = script([what])
        extra.running = true
    }
    function flag(name) {
        const m = name.match(/(\ud83c[\udde6-\uddff]){2}/)
        return m ? m[0] : name.charAt(0).toUpperCase()
    }

    onOnChanged: { ip = ""; if (on) ipDelay.restart() }
    onActiveChanged: if (active) search.forceActiveFocus()
    Component.onCompleted: { run(["status"]); if (active) search.forceActiveFocus() }
    Keys.onEscapePressed: close()

    Process {
        id: proc
        property string action: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)
                    if (r.error) { menu.error = r.error; return }
                    // список меняем только при изменениях, чтобы не сбивать прокрутку
                    if (JSON.stringify(r.servers) !== JSON.stringify(menu.servers)) { menu.servers = r.servers; menu.pings = [] }
                    menu.selected = r.active
                    menu.vpnState = r.state
                    if (proc.action === "add") menu.adding = false
                } catch (e) { menu.error = "нет ответа от vpn.py" }
            }
        }
    }
    Process {
        id: extra
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)
                    if (r.pings) menu.pings = r.pings
                    if (r.ip) menu.ip = r.ip
                } catch (e) {}
            }
        }
    }
    Timer { interval: 3000; repeat: true; running: menu.active; onTriggered: menu.run(["status"]) }
    Timer { id: ipDelay; interval: 1500; onTriggered: menu.probe("ip") }

    component Label: Text {
        color: "#FFFFFF"
        font.pixelSize: 11
        elide: Text.ElideRight
        textFormat: Text.PlainText
        renderType: Text.NativeRendering    // цветные эмодзи
    }

    component Tile: Rectangle {
        id: tile
        property string icon
        property string label
        property bool highlighted: false
        signal clicked()
        width: 99; height: 38; radius: 12
        color: highlighted ? menu.accent : Qt.rgba(1, 1, 1, area.containsMouse ? 0.13 : 0.06)
        scale: area.pressed ? 0.93 : 1
        Behavior on color { ColorAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        Row {
            anchors.centerIn: parent
            spacing: 7
            Label { text: tile.icon; font.family: "CaskaydiaCove Nerd Font"; font.pixelSize: 13; color: tile.highlighted ? "#0B0B0F" : menu.accent }
            Label { text: tile.label; font.weight: Font.DemiBold; color: tile.highlighted ? "#0B0B0F" : "#FFFFFF" }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { menu.play("click.wav"); tile.clicked() } }
    }

    component Toggle: Item {
        id: tg
        property string label
        property bool checked: false
        signal toggled()
        width: 204; height: 24
        Label { x: 4; anchors.verticalCenter: parent.verticalCenter; text: tg.label; color: tg.checked ? "#FFFFFF" : menu.dim }
        Rectangle {
            anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
            width: 34; height: 18; radius: 9
            color: tg.checked ? menu.accent : Qt.rgba(1, 1, 1, 0.14)
            Behavior on color { ColorAnimation { duration: 200 } }
            Rectangle {
                width: 12; height: 12; radius: 6; y: 3
                x: tg.checked ? 19 : 3
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { menu.play("switch.wav"); tg.toggled() } }
    }

    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "#000000"
        border { width: 1; color: Qt.rgba(1, 1, 1, 0.08) }
    }

    // ----- Левая колонка: управление -----
    Column {
        id: side
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 204
        spacing: 8

        Item {
            width: parent.width; height: 140

            // волны, пока VPN включён
            Repeater {
                model: 3
                Rectangle {
                    id: ring
                    required property int index
                    anchors.centerIn: parent
                    width: 96; height: 96; radius: 48
                    color: "transparent"
                    border { width: 1.5; color: menu.accent }
                    visible: menu.on
                    opacity: 0
                    SequentialAnimation {
                        running: menu.on && menu.active
                        PauseAnimation { duration: ring.index * 800 }
                        SequentialAnimation {
                            loops: Animation.Infinite
                            ParallelAnimation {
                                NumberAnimation { target: ring; property: "scale"; from: 1; to: 1.5; duration: 2400; easing.type: Easing.OutCubic }
                                NumberAnimation { target: ring; property: "opacity"; from: 0.6; to: 0; duration: 2400 }
                            }
                        }
                    }
                }
            }
            // крутящаяся дуга во время операции
            Canvas {
                anchors.centerIn: parent
                width: 114; height: 114
                opacity: menu.busy ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                readonly property color tint: menu.accent
                onTintChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    c.strokeStyle = tint; c.lineWidth = 3; c.lineCap = "round"
                    c.beginPath(); c.arc(57, 57, 54, 0, Math.PI * 0.7); c.stroke()
                }
                RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: menu.busy }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 96; height: 96; radius: 48
                color: menu.on ? menu.accent : power.containsMouse ? "#222228" : "#141418"
                border { width: 2; color: menu.on ? menu.accent : Qt.rgba(1, 1, 1, 0.16) }
                scale: power.pressed ? 0.9 : power.containsMouse ? 1.05 : 1
                Behavior on color { ColorAnimation { duration: 400 } }
                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
                Label {
                    anchors.centerIn: parent
                    text: "\uf011"
                    font { family: "CaskaydiaCove Nerd Font"; pixelSize: 34 }
                    elide: Text.ElideNone
                    color: menu.on ? "#0B0B0F" : "#FFFFFF"
                }
                MouseArea { id: power; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.toggle() }
            }
        }

        Column {
            width: parent.width; spacing: 2
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; font { pixelSize: 15; weight: Font.Bold } text: menu.busy ? "Подождите…" : menu.on ? "Подключено" : "Отключено" }
            Label {
                width: parent.width; height: 28
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap; maximumLineCount: 2
                color: menu.error ? menu.dangerColor : menu.dim
                text: menu.error || (!menu.on ? "Трафик идёт напрямую" : !menu.ip ? "Проверяю IP…" : menu.hideIp ? "IP скрыт" : "IP " + menu.ip)
            }
        }

        Grid {
            columns: 2; spacing: 6
            Tile { icon: "\uf0e4"; label: extra.running ? "Замер…" : "Пинг"; enabled: !menu.on; opacity: enabled ? 1 : 0.35; onClicked: menu.probe("ping") }
            Tile { icon: "\uf0e7"; label: "Быстрый"; onClicked: menu.fastest() }
            Tile { icon: "\uf021"; label: "Обновить"; onClicked: menu.run(["update"]) }
            Tile { icon: "\uf067"; label: "Подписка"; highlighted: menu.adding; onClicked: { menu.adding = !menu.adding; search.clear(); menu.query = ""; search.forceActiveFocus() } }
        }

        Column {
            Toggle { label: "Сортировать по пингу"; checked: menu.byPing; onToggled: menu.byPing = !menu.byPing }
            Toggle { label: "Скрыть IP"; checked: menu.hideIp; onToggled: menu.hideIp = !menu.hideIp }
        }
    }

    // ----- Правая колонка: серверы -----
    Item {
        anchors { left: side.right; leftMargin: 12; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 8; bottom: parent.bottom; bottomMargin: 8 }

        Rectangle {
            id: field
            width: parent.width; height: 34; radius: 12
            color: menu.faint
            border { width: 1; color: menu.adding || search.text ? menu.accent : "transparent" }
            Behavior on border.color { ColorAnimation { duration: 200 } }
            TextInput {
                id: search
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                focus: true; clip: true
                color: "#FFFFFF"
                font.pixelSize: 11
                echoMode: menu.adding ? TextInput.Password : TextInput.Normal
                onTextChanged: if (!menu.adding) menu.query = text
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()
                onAccepted: {
                    if (menu.adding) { menu.run(["add"], text.trim()); clear() }
                    else if (menu.shown[list.currentIndex]) menu.connectTo(menu.shown[list.currentIndex].i)
                }
                Label { anchors.verticalCenter: parent.verticalCenter; visible: !search.text; color: menu.dim; text: menu.adding ? "Вставьте ссылку и нажмите Enter" : "Поиск сервера" }
            }
        }

        ListView {
            id: list
            anchors { top: field.bottom; topMargin: 8; bottom: parent.bottom; left: parent.left; right: parent.right; rightMargin: 8 }
            clip: true
            spacing: 6
            model: menu.shown
            boundsBehavior: Flickable.DragAndOvershootBounds
            highlightMoveDuration: 180
            populate: Transition {
                id: enter
                SequentialAnimation {
                    PropertyAction { property: "opacity"; value: 0 }
                    PauseAnimation { duration: Math.min(enter.ViewTransition.index, 8) * 35 }
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; to: 1; duration: 200 }
                        NumberAnimation { property: "x"; from: 36; to: 0; duration: 320; easing.type: Easing.OutCubic }
                    }
                }
            }

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool chosen: modelData.i === menu.selected
                readonly property var ping: menu.pings[modelData.i]
                readonly property color tone: ping === undefined ? menu.dim : ping < 0 ? menu.dangerColor : ping < 150 ? "#63d88a" : "#ffb454"
                width: ListView.view.width
                height: 48; radius: 13
                color: chosen ? Qt.alpha(menu.accent, 0.22) : Qt.rgba(1, 1, 1, hover.containsMouse || ListView.isCurrentItem ? 0.11 : 0.045)
                border { width: 1; color: chosen ? menu.accent : "transparent" }
                scale: hover.pressed ? 0.97 : 1
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                Rectangle {
                    x: 8; width: 32; height: 32; radius: 16
                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.rgba(1, 1, 1, 0.08)
                    Label { anchors.centerIn: parent; text: menu.flag(row.modelData.name); font.pixelSize: 16; elide: Text.ElideNone }
                }
                Column {
                    x: hover.containsMouse ? 54 : 50
                    width: parent.width - 134
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Label { width: parent.width; text: row.modelData.name; font { pixelSize: 12; weight: Font.DemiBold } }
                    Label { width: parent.width; text: row.modelData.label; color: menu.dim; font.pixelSize: 9 }
                }
                Label {
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: row.ping === undefined ? (row.chosen ? "✓" : "") : row.ping < 0 ? "нет ответа" : row.ping + " мс"
                    color: row.ping === undefined ? menu.accent : row.tone
                }
                MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.connectTo(row.modelData.i) }
            }
        }

        // полоса прокрутки
        Rectangle {
            anchors.right: parent.right
            width: 3; radius: 1.5
            y: list.y + Math.max(0, list.visibleArea.yPosition) * list.height
            height: Math.min(1, list.visibleArea.heightRatio) * list.height
            visible: list.visibleArea.heightRatio < 1
            color: menu.accent
            opacity: list.moving ? 1 : 0.35
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Label {
            anchors.centerIn: list
            visible: list.count === 0
            color: menu.dim
            text: menu.servers.length ? "Ничего не найдено" : "Нажмите «Подписка» и вставьте ссылку"
        }
    }
}
