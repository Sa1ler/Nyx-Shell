import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// Настройки демона обоев iriswall: монитор, эффект, автосмена, избранное и бан.
Item {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null
    property bool active: false

    signal close()

    readonly property string iriswallBin: Quickshell.env("HOME") + "/.local/bin/iriswall"
    readonly property string configDir:
        (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/iriswall"

    readonly property var effects: ["iris", "sweep", "ripple", "mosaic", "zoom",
                                    "ink", "blinds", "hex", "glitch", "pixel"]
    readonly property var intervals: [
        { label: "Off",    secs: 0 },
        { label: "5 min",  secs: 300 },
        { label: "15 min", secs: 900 },
        { label: "30 min", secs: 1800 },
        { label: "1 hour", secs: 3600 },
        { label: "3 hours", secs: 10800 }
    ]

    // ===== Цвета темы =====
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textSecondaryColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: theme && theme.colors ? theme.colors.textDisabled : "#666666"
    readonly property color dangerColor: "#F87171"
    readonly property var pal: ({
        accent: accentColor, text: textColor,
        dim: textSecondaryColor, faint: textDisabledColor
    })

    // ===== Состояние демона =====
    property bool daemonRunning: false
    property bool busy: false          // идёт запуск/остановка демона
    property bool copied: false
    property string currentPath: ""    // общие обои
    property string currentEffect: ""
    property int interval: 0
    property bool paused: false
    property bool randomOrder: false
    property bool favoritesOnly: false
    property bool recursive: false
    property var monitors: []          // [{ name, path }]
    property var monitorNames: []      // меняется только при подключении/отключении
    // содержимое файлов iriswall
    property string configText: ""
    property string favText: ""
    property string banText: ""
    property var pinned: []            // имена мониторов со своими обоями
    property var favorites: []
    property var banned: []
    property string notice: ""         // ответ демона, если это не «ok»

    property string monitor: ""        // "" — все мониторы
    property int tab: 0
    property var _queue: []

    readonly property string shownPath: {
        for (var i = 0; i < monitors.length; i++)
            if (monitors[i].name === monitor) return monitors[i].path
        return currentPath
    }
    readonly property string currentName: shownPath !== "" ? baseName(shownPath) : "No wallpaper"
    readonly property bool isFavorite: favorites.indexOf(shownPath) !== -1
    readonly property bool monitorPinned: pinned.indexOf(monitor) !== -1

    function play(name) { if (soundManager) soundManager.play(name) }
    function baseName(p) { return p.split("/").pop() }
    function fileUrl(p) {
        return p !== "" ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""
    }

    function expandHome(p) {
        var home = Quickshell.env("HOME")
        if (p === "~") return home
        if (p.indexOf("~/") === 0) return home + p.substring(1)
        return p
    }

    // ===== Чтение состояния =====
    function refresh() {
        if (!stateProc.running) stateProc.running = true
        configFile.reload()
        favFile.reload()
        banFile.reload()
    }

    function lines(block) {
        return block.split("\n").filter(function(l) { return l !== "" })
    }

    function parseState(status) {
        if (busy) return
        daemonRunning = /^current=/m.test(status)
        if (!daemonRunning) return

        var values = {}
        var mons = []
        lines(status).forEach(function(l) {
            var m = l.match(/^monitor=(\S*) \d+x\d+ ?(.*)$/)
            if (m) {
                if (m[1] !== "") mons.push({ name: m[1], path: m[2] })
                return
            }
            var eq = l.indexOf("=")
            if (eq > 0) values[l.substring(0, eq)] = l.substring(eq + 1).trim()
        })

        currentPath = expandHome(values.current || "")
        currentEffect = values.effect || ""
        interval = parseInt(values.interval) || 0
        paused = values.paused === "true"
        randomOrder = values.random === "true"

        setIfChanged("monitors", mons)
        setIfChanged("monitorNames", mons.map(function(m) { return m.name }))
        applyFiles()

        if (monitor !== "" && !mons.some(function(m) { return m.name === monitor }))
            monitor = ""
    }

    function applyFiles() {
        if (busy || !daemonRunning) return
        var config = configText
        favoritesOnly = /^favorites_only\s*=\s*true/m.test(config)
        recursive = /^recursive\s*=\s*true/m.test(config)

        var pins = []
        var table = config.match(/^monitors\s*=\s*\{(.*)\}/m)
        if (table) {
            var re = /["']?([A-Za-z0-9_-]+)["']?\s*=\s*("(?:\\.|[^"\\])*"|'[^']*')/g
            var hit
            while ((hit = re.exec(table[1])) !== null) pins.push(hit[1])
        }

        // списки меняем только при отличиях, чтобы не сбрасывать прокрутку
        setIfChanged("pinned", pins)
        setIfChanged("favorites", lines(favText))
        setIfChanged("banned", lines(banText))
    }

    function setIfChanged(name, value) {
        if (JSON.stringify(root[name]) !== JSON.stringify(value)) root[name] = value
    }

    // ===== Действия: выполняются строго по очереди =====
    function run(command) {
        _queue.push(command)
        pump()
    }

    function pump() {
        if (actionProc.running || _queue.length === 0) return
        actionProc.command = _queue.shift()
        actionProc.running = true
    }

    // Команда демону; с учётом выбранного монитора, если scoped
    function send(args, scoped) {
        if (!daemonRunning) return
        var cmd = [iriswallBin]
        if (scoped && monitor !== "") cmd.push("-o", monitor)
        run(cmd.concat(args))
    }

    // Ключи без отдельной команды пишем в конфиг и просим демон перечитать его.
    // Значения здесь только числа и true/false.
    function setConfig(key, value) {
        if (!daemonRunning) return
        run(["sh", "-c",
             'f="$1/config.toml"; if grep -q "^$2[[:space:]]*=" "$f"; '
             + 'then sed -i --follow-symlinks "s/^\\($2[[:space:]]*=[[:space:]]*\\)[^#]*/\\1$3 /" "$f"; '
             + 'else sed -i --follow-symlinks "1i $2 = $3" "$f"; fi',
             "sh", configDir, key, String(value)])
        send(["reload"], false)
    }

    function removeFromList(file, path) {
        play("click.wav")
        run(["sh", "-c",
             'f="$1"; t="$f.tmp"; grep -vxF -- "$2" "$f" > "$t"; cat "$t" > "$f"; rm -f "$t"',
             "sh", configDir + "/" + file, path])
    }

    function setDaemon(on) {
        if (busy) return
        busy = true
        daemonRunning = on
        play("switch.wav")
        Quickshell.execDetached([iriswallBin, on ? "daemon" : "quit"])
        busyTimer.interval = on ? 1200 : 700
        busyTimer.restart()
    }

    function action(args) {
        play("click.wav")
        send(args, true)
    }

    function setEffect(name) {
        if (!daemonRunning) return
        currentEffect = name
        play("click.wav")
        send(["effect", name], false)
    }

    function chooseInterval(secs) {
        play("click.wav")
        interval = secs
        paused = false
        setConfig("interval", secs)
        send(["resume"], false)
    }

    function copyPath() {
        if (shownPath === "") return
        play("tip.wav")
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", shownPath])
        copied = true
        copiedTimer.restart()
    }

    Process {
        id: stateProc
        command: [root.iriswallBin, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.parseState(text)
        }
    }

    FileView {
        id: configFile
        path: root.configDir + "/config.toml"
        printErrors: false
        onLoaded: { root.configText = text(); root.applyFiles() }
        onLoadFailed: { root.configText = ""; root.applyFiles() }
    }
    FileView {
        id: favFile
        path: root.configDir + "/favorites.txt"
        printErrors: false
        onLoaded: { root.favText = text(); root.applyFiles() }
        onLoadFailed: { root.favText = ""; root.applyFiles() }
    }
    FileView {
        id: banFile
        path: root.configDir + "/banned.txt"
        printErrors: false
        onLoaded: { root.banText = text(); root.applyFiles() }
        onLoadFailed: { root.banText = ""; root.applyFiles() }
    }

    Process {
        id: actionProc
        stdout: StdioCollector {
            onStreamFinished: {
                var reply = text.trim()
                if (reply !== "" && reply.indexOf("ok") !== 0) {
                    root.notice = reply
                    noticeTimer.restart()
                }
            }
        }
        onExited: Qt.callLater(function() {
            root.pump()
            if (!actionProc.running) {
                root.refresh()
                settleTimer.restart()   // демону нужно время на декодирование
            }
        })
    }

    Timer { id: busyTimer;   onTriggered: { root.busy = false; root.refresh() } }
    Timer { id: settleTimer; interval: 900;  onTriggered: root.refresh() }
    Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = false }
    Timer { id: noticeTimer; interval: 4000; onTriggered: root.notice = "" }
    Timer { interval: 4000; repeat: true; running: root.active; onTriggered: root.refresh() }

    // ===== Появление =====
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    transform: Translate {
        y: root.shown ? 0 : -25
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
    }

    Component.onCompleted: {
        refresh()
        Qt.callLater(function() {
            root.appeared = true
            root.forceActiveFocus()
        })
    }

    // Открыли снова, пока панель ещё не успела выгрузиться
    onActiveChanged: if (active) { refresh(); Qt.callLater(root.forceActiveFocus) }

    Keys.onEscapePressed: function(event) {
        root.close()
        event.accepted = true
    }

    // ===== Кнопка =====
    component Chip: Rectangle {
        id: chip

        property var pal
        property string icon: ""
        property string label: ""
        property bool highlighted: false
        property color tint: pal.accent

        signal clicked()

        implicitHeight: 28
        implicitWidth: row.implicitWidth + 22
        radius: 9
        color: highlighted ? Qt.rgba(tint.r, tint.g, tint.b, 0.20)
             : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
        border.width: 1
        border.color: highlighted ? Qt.rgba(tint.r, tint.g, tint.b, 0.35)
                    : (activeFocus ? pal.accent : "transparent")
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Behavior on color { ColorAnimation { duration: 160 } }

        readonly property color fg: highlighted ? tint : (ma.containsMouse ? pal.text : pal.dim)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: chip.icon !== "" && chip.label !== "" ? 7 : 0

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.icon
                color: chip.fg
                font.pixelSize: 11
                font.family: "CaskaydiaCove Nerd Font"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                color: chip.fg
                font.pixelSize: 11
                font.weight: chip.highlighted ? Font.DemiBold : Font.Medium
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // ===== Тумблер =====
    component Switch: Rectangle {
        id: sw

        property var pal
        property bool checked: false

        signal clicked()

        implicitWidth: 36
        implicitHeight: 20
        radius: 10
        color: checked ? pal.accent : Qt.rgba(1, 1, 1, 0.14)
        border.width: activeFocus ? 1 : 0
        border.color: pal.text
        activeFocusOnTab: true
        Keys.onSpacePressed: clicked()
        Behavior on color { ColorAnimation { duration: 220 } }

        Rectangle {
            width: 14
            height: 14
            radius: 7
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? "#000000" : "#FFFFFF"
            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.clicked()
        }
    }

    // ===== Строка настройки с тумблером =====
    component SwitchRow: Item {
        id: line

        property var pal
        property string label: ""
        property bool checked: false

        signal clicked()

        height: 26

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: line.label
            color: line.pal.text
            font.pixelSize: 12
        }
        Switch {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            pal: line.pal
            checked: line.checked
            onClicked: line.clicked()
        }
    }

    // ===== Фон =====
    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "#000000"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            color: "transparent"
        }
    }

    // ===== Контент =====
    Item {
        id: content
        anchors.fill: parent
        anchors.margins: 18

        // ----- Заголовок + переключатель -----
        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 36

            Rectangle {
                id: tile
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: 11
                color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)

                Text {
                    anchors.centerIn: parent
                    text: "\uf03e"
                    color: root.accentColor
                    font.pixelSize: 15
                    font.family: "CaskaydiaCove Nerd Font"
                }
            }

            Column {
                anchors.left: tile.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Text {
                    text: "Iriswall settings"
                    color: root.textColor
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Row {
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: root.daemonRunning ? "#4ADE80" : root.textDisabledColor
                        Behavior on color { ColorAnimation { duration: 250 } }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.daemonRunning ? "Daemon running" : "Daemon stopped"
                        color: root.textSecondaryColor
                        font.pixelSize: 10
                    }
                }
            }

            // Переключатель
            Rectangle {
                id: toggle
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 24
                radius: 12
                color: root.daemonRunning ? root.accentColor : Qt.rgba(1, 1, 1, 0.14)
                opacity: root.busy ? 0.6 : 1
                Behavior on color   { ColorAnimation { duration: 220; easing.type: Easing.OutQuad } }
                Behavior on opacity { NumberAnimation { duration: 160 } }

                Rectangle {
                    width: 18
                    height: 18
                    radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.daemonRunning ? parent.width - width - 3 : 3
                    color: root.daemonRunning ? "#000000" : "#FFFFFF"
                    Behavior on x     { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setDaemon(!root.daemonRunning)
                }
            }
        }

        Rectangle {
            id: divider
            anchors.top: header.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Qt.rgba(1, 1, 1, 0.07)
        }

        // ----- Тело: гаснет и блокируется, пока демон выключен -----
        Item {
            id: body
            anchors.top: divider.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            enabled: root.daemonRunning
            opacity: root.daemonRunning ? 1 : 0.35
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }

            // ----- К какому монитору относятся действия -----
            Flickable {
                id: monitorBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: unpinChip.visible ? unpinChip.left : parent.right
                anchors.rightMargin: unpinChip.visible ? 8 : 0
                height: 28
                clip: true
                contentWidth: monitorRow.width
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: monitorRow
                    spacing: 6

                    Chip {
                        pal: root.pal
                        icon: "\uf108"
                        label: "All monitors"
                        highlighted: root.monitor === ""
                        onClicked: root.monitor = ""
                    }

                    Repeater {
                        model: root.monitorNames

                        delegate: Chip {
                            required property string modelData

                            pal: root.pal
                            icon: root.pinned.indexOf(modelData) !== -1 ? "\uf08d" : ""
                            label: modelData
                            highlighted: root.monitor === modelData
                            onClicked: root.monitor = modelData
                        }
                    }
                }
            }

            Chip {
                id: unpinChip
                anchors.top: parent.top
                anchors.right: parent.right
                visible: root.monitor !== "" && root.monitorPinned
                pal: root.pal
                icon: "\uf0e2"
                label: "Use shared wallpaper"
                onClicked: root.action(["unpin"])
            }

            // ----- Левая колонка: что сейчас на экране -----
            Column {
                id: leftCol
                anchors.top: monitorBar.bottom
                anchors.topMargin: 12
                anchors.left: parent.left
                width: 220
                spacing: 8

                ClippingRectangle {
                    width: parent.width
                    height: 124
                    radius: 12
                    color: "#111111"

                    Image {
                        anchors.fill: parent
                        source: root.fileUrl(root.shownPath)
                        sourceSize.width: 440
                        sourceSize.height: 248
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                }

                Text {
                    width: parent.width
                    height: 16
                    text: root.notice !== "" ? root.notice : root.currentName
                    elide: Text.ElideMiddle
                    horizontalAlignment: Text.AlignHCenter
                    color: root.notice !== "" ? root.dangerColor : root.textColor
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                Row {
                    spacing: 6
                    Chip {
                        width: 52
                        pal: root.pal
                        icon: "\uf048"
                        onClicked: root.action(["prev"])
                    }
                    Chip {
                        width: 104
                        pal: root.pal
                        icon: "\uf074"
                        label: "Shuffle"
                        onClicked: root.action(["random"])
                    }
                    Chip {
                        width: 52
                        pal: root.pal
                        icon: "\uf051"
                        onClicked: root.action(["next"])
                    }
                }

                Row {
                    spacing: 6
                    Chip {
                        width: 107
                        pal: root.pal
                        icon: root.isFavorite ? "\uf004" : "\uf08a"
                        label: root.isFavorite ? "Favorite" : "Add favorite"
                        highlighted: root.isFavorite
                        onClicked: root.action([root.isFavorite ? "unfav" : "fav"])
                    }
                    Chip {
                        width: 107
                        pal: root.pal
                        tint: root.dangerColor
                        icon: "\uf05e"
                        label: "Ban"
                        onClicked: root.action(["ban"])
                    }
                }

                Row {
                    spacing: 6
                    Chip {
                        width: 107
                        pal: root.pal
                        icon: root.copied ? "\uf00c" : "\uf0c5"
                        label: root.copied ? "Copied" : "Copy path"
                        highlighted: root.copied
                        onClicked: root.copyPath()
                    }
                    Chip {
                        width: 107
                        pal: root.pal
                        icon: "\uf021"
                        label: "Reload"
                        onClicked: {
                            root.play("click2.wav")
                            root.send(["reload"], false)
                        }
                    }
                }
            }

            // ----- Правая колонка: вкладки -----
            Item {
                id: rightCol
                anchors.top: leftCol.top
                anchors.left: leftCol.right
                anchors.leftMargin: 16
                anchors.right: parent.right
                anchors.bottom: parent.bottom

                Rectangle {
                    id: tabs
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 32
                    radius: 11
                    color: Qt.rgba(1, 1, 1, 0.05)

                    readonly property real cellW: (width - 6) / 4

                    Rectangle {
                        x: 3 + root.tab * tabs.cellW
                        y: 3
                        width: tabs.cellW
                        height: parent.height - 6
                        radius: 8
                        color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.20)
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    }

                    Repeater {
                        model: ["Effects", "Auto", "Favorites", "Banned"]

                        delegate: Item {
                            id: tabCell

                            required property string modelData
                            required property int index

                            x: 3 + index * tabs.cellW
                            width: tabs.cellW
                            height: tabs.height

                            Text {
                                anchors.centerIn: parent
                                text: tabCell.modelData
                                font.pixelSize: 11
                                font.weight: root.tab === tabCell.index ? Font.DemiBold : Font.Medium
                                color: root.tab === tabCell.index ? root.accentColor
                                     : (tabMouse.containsMouse ? root.textColor : root.textSecondaryColor)
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.play("click.wav")
                                    root.tab = tabCell.index
                                }
                            }
                        }
                    }
                }

                Item {
                    id: panel
                    anchors.top: tabs.bottom
                    anchors.topMargin: 12
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    // ----- Эффекты -----
                    Loader {
                        anchors.fill: parent
                        active: root.tab === 0
                        sourceComponent: Column {
                            anchors.fill: parent
                            spacing: 8

                            Chip {
                                width: parent.width
                                height: 34
                                pal: root.pal
                                icon: "\uf074"
                                label: "Random effect each time"
                                highlighted: root.currentEffect === "random"
                                onClicked: root.setEffect("random")
                            }

                            Grid {
                                id: effectGrid
                                width: parent.width
                                columns: 2
                                spacing: 6

                                Repeater {
                                    model: root.effects

                                    delegate: Chip {
                                        required property string modelData

                                        width: (effectGrid.width - 6) / 2
                                        pal: root.pal
                                        label: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                        highlighted: root.currentEffect === modelData
                                        onClicked: root.setEffect(modelData)
                                    }
                                }
                            }
                        }
                    }

                    // ----- Автосмена -----
                    Loader {
                        anchors.fill: parent
                        active: root.tab === 1
                        sourceComponent: Column {
                            anchors.fill: parent
                            spacing: 6

                            Text {
                                text: root.interval === 0 ? "Change wallpaper automatically"
                                    : (root.paused ? "Auto-change is paused" : "Change wallpaper every")
                                color: root.textSecondaryColor
                                font.pixelSize: 11
                            }

                            Grid {
                                id: intervalGrid
                                width: parent.width
                                columns: 3
                                spacing: 6

                                Repeater {
                                    model: root.intervals

                                    delegate: Chip {
                                        required property var modelData

                                        width: (intervalGrid.width - 12) / 3
                                        pal: root.pal
                                        label: modelData.label
                                        highlighted: root.interval === modelData.secs
                                        onClicked: root.chooseInterval(modelData.secs)
                                    }
                                }
                            }

                            SwitchRow {
                                width: parent.width
                                pal: root.pal
                                label: "Pause"
                                enabled: root.interval > 0
                                opacity: enabled ? 1 : 0.4
                                checked: root.paused
                                onClicked: {
                                    root.play("switch.wav")
                                    root.send([root.paused ? "resume" : "pause"], false)
                                }
                            }
                            SwitchRow {
                                width: parent.width
                                pal: root.pal
                                label: "Random order"
                                checked: root.randomOrder
                                onClicked: {
                                    root.play("switch.wav")
                                    root.setConfig("random", !root.randomOrder)
                                }
                            }
                            SwitchRow {
                                width: parent.width
                                pal: root.pal
                                label: "Only favorites"
                                checked: root.favoritesOnly
                                onClicked: {
                                    root.play("switch.wav")
                                    root.setConfig("favorites_only", !root.favoritesOnly)
                                }
                            }
                            SwitchRow {
                                width: parent.width
                                pal: root.pal
                                label: "Include subfolders"
                                checked: root.recursive
                                onClicked: {
                                    root.play("switch.wav")
                                    root.setConfig("recursive", !root.recursive)
                                }
                            }
                        }
                    }

                    // ----- Избранное и бан: один список на две вкладки -----
                    ListView {
                        id: list

                        readonly property bool bans: root.tab === 3

                        anchors.fill: parent
                        visible: root.tab >= 2
                        clip: true
                        spacing: 6
                        boundsBehavior: Flickable.StopAtBounds
                        // удаление одной записи не пересоздаёт остальные и не сбрасывает прокрутку
                        model: ScriptModel {
                            values: root.tab === 2 ? root.favorites : (list.bans ? root.banned : [])
                        }

                        delegate: Rectangle {
                            id: entry

                            required property var modelData

                            width: list.width
                            height: 44
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.05)

                            ClippingRectangle {
                                id: mini
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 57
                                height: 32
                                radius: 6
                                color: "#111111"

                                Image {
                                    anchors.fill: parent
                                    source: root.fileUrl(entry.modelData)
                                    sourceSize.width: 114
                                    sourceSize.height: 64
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                }
                            }

                            Text {
                                anchors.left: mini.right
                                anchors.leftMargin: 10
                                anchors.right: buttons.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.baseName(entry.modelData)
                                elide: Text.ElideMiddle
                                color: root.textColor
                                font.pixelSize: 11
                            }

                            Row {
                                id: buttons
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Chip {
                                    visible: !list.bans
                                    pal: root.pal
                                    label: "Set"
                                    onClicked: root.action(["set", entry.modelData])
                                }
                                Chip {
                                    pal: root.pal
                                    label: list.bans ? "Unban" : "Remove"
                                    onClicked: root.removeFromList(
                                        list.bans ? "banned.txt" : "favorites.txt",
                                        entry.modelData)
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 24
                        visible: list.visible && list.count === 0
                        text: list.bans
                              ? "Nothing banned. Ban hides a wallpaper from Next and Shuffle."
                              : "No favorites yet. Use “Add favorite” under the preview."
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        color: root.textSecondaryColor
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
