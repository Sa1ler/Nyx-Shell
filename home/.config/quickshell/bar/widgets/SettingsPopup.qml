import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// Настройки демона обоев iriswall: вкл/выкл, копирование пути, перечитать конфиг, эффект.
Item {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null
    property bool active: false

    signal close()

    readonly property string iriswallBin: Quickshell.env("HOME") + "/.local/bin/iriswall"
    readonly property var effects: ["random", "iris", "sweep", "ripple", "mosaic", "zoom", "ink"]

    // ===== Цвета темы =====
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textSecondaryColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: theme && theme.colors ? theme.colors.textDisabled : "#666666"

    // ===== Состояние демона =====
    property bool daemonRunning: false
    property bool busy: false          // идёт запуск/остановка демона
    property bool copied: false        // кратковременная отметка «скопировано»
    property string currentPath: ""
    property string currentEffect: ""  // пусто, пока демон не сообщил эффект

    // служебное для разбора status
    property bool _exitOk: false
    property string _statusText: ""

    readonly property string currentName: currentPath !== "" ? currentPath.split("/").pop() : "—"

    function play(name) { if (soundManager) soundManager.play(name) }

    function expandHome(p) {
        var home = Quickshell.env("HOME")
        if (p === "~") return home
        if (p.indexOf("~/") === 0) return home + p.substring(1)
        return p
    }

    function refresh() {
        _exitOk = false
        _statusText = ""
        statusProc.running = true
    }

    // Демон считается запущенным, если status завершился с кодом 0
    // и не сообщил, что демона нет
    function evaluateStatus() {
        var t = _statusText
        root.daemonRunning = _exitOk && !/not running|stopped|offline/i.test(t)

        var cur = ""
        var eff = ""
        var lines = t.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i].trim()
            if (l.indexOf("current=") === 0) cur = l.substring(8).trim()
            var m = l.match(/^effect\s*[=:]\s*(\S+)/i)
            if (m) eff = m[1].toLowerCase()
        }
        if (cur !== "") root.currentPath = expandHome(cur)
        if (eff !== "" && root.effects.indexOf(eff) !== -1) root.currentEffect = eff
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

    function setEffect(name) {
        if (!daemonRunning) return
        currentEffect = name
        play("click.wav")
        Quickshell.execDetached([iriswallBin, "effect", name])
    }

    function copyPath() {
        play("tip.wav")
        copyProc.running = true
        copied = true
        copiedTimer.restart()
    }

    function reloadDaemon() {
        if (!daemonRunning) return
        play("click2.wav")
        Quickshell.execDetached([iriswallBin, "reload"])
        reloadTimer.restart()
    }

    Process {
        id: statusProc
        command: [root.iriswallBin, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._statusText = text
                Qt.callLater(root.evaluateStatus)
            }
        }
        onExited: function(exitCode, exitStatus) {
            root._exitOk = exitCode === 0
            Qt.callLater(root.evaluateStatus)
        }
    }

    // Путь копируется в буфер обмена через wl-copy (нужен пакет wl-clipboard)
    Process {
        id: copyProc
        command: ["sh", "-c", "\"$1\" current | tr -d '\\n' | wl-copy", "sh", root.iriswallBin]
    }

    Timer { id: busyTimer;   onTriggered: { root.busy = false; root.refresh() } }
    Timer { id: reloadTimer; interval: 400; onTriggered: root.refresh() }
    Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = false }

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

    Keys.onEscapePressed: function(event) {
        root.close()
        event.accepted = true
    }

    // ===== Кнопка-«таблетка» =====
    component PillButton: Rectangle {
        id: pill

        property string icon: ""
        property string label: ""
        property bool highlighted: false
        property color accent: "#5B9BFF"
        property color fgNormal: "#AAAAAA"
        property color fgHover: "#FFFFFF"
        property real iconRotation: 0

        signal clicked()

        implicitHeight: 26
        implicitWidth: row.implicitWidth + 22
        radius: height / 2
        color: highlighted ? Qt.rgba(accent.r, accent.g, accent.b, 0.16)
             : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: pill.label !== "" ? 7 : 0

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pill.icon
                font.pixelSize: 11
                font.family: "CaskaydiaCove Nerd Font"
                color: pill.highlighted ? pill.accent : (ma.containsMouse ? pill.fgHover : pill.fgNormal)
                rotation: pill.iconRotation
                Behavior on color    { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }
                Behavior on rotation { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            }
            Text {
                visible: pill.label !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: pill.label
                font.pixelSize: 11
                font.weight: Font.Medium
                color: pill.highlighted ? pill.accent : (ma.containsMouse ? pill.fgHover : pill.fgNormal)
                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.clicked()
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
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            enabled: root.daemonRunning
            opacity: root.daemonRunning ? 1 : 0.35
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }

            // Карточка текущих обоев
            Rectangle {
                id: card
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 84
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                ClippingRectangle {
                    id: thumb
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 107
                    height: 60
                    radius: 10
                    color: "#111111"

                    Image {
                        anchors.fill: parent
                        source: root.currentPath !== "" ? "file://" + encodeURI(root.currentPath) : ""
                        sourceSize.width: 240
                        sourceSize.height: 135
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    }
                }

                Column {
                    anchors.left: thumb.right
                    anchors.leftMargin: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Text {
                        text: "CURRENT WALLPAPER"
                        color: root.textDisabledColor
                        font.pixelSize: 9
                        font.letterSpacing: 1.2
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        text: root.currentName
                        elide: Text.ElideMiddle
                        color: root.textColor
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Row {
                        spacing: 6

                        PillButton {
                            icon: root.copied ? "\uf00c" : "\uf0c5"
                            label: root.copied ? "Copied" : "Copy path"
                            highlighted: root.copied
                            accent: root.accentColor
                            fgNormal: root.textSecondaryColor
                            fgHover: root.textColor
                            onClicked: root.copyPath()
                        }

                        PillButton {
                            id: reloadBtn
                            icon: "\uf021"
                            label: "Reload"
                            accent: root.accentColor
                            fgNormal: root.textSecondaryColor
                            fgHover: root.textColor
                            onClicked: {
                                iconRotation += 360
                                root.reloadDaemon()
                            }
                        }
                    }
                }
            }

            // Эффекты
            Text {
                id: effectLabel
                anchors.top: card.bottom
                anchors.topMargin: 16
                anchors.left: parent.left
                anchors.leftMargin: 2
                text: "EFFECT"
                color: root.textDisabledColor
                font.pixelSize: 9
                font.letterSpacing: 1.2
                font.weight: Font.DemiBold
            }

            // Сегментированный переключатель со скользящим выделением
            Rectangle {
                id: segment
                anchors.top: effectLabel.bottom
                anchors.topMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                height: 36
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                readonly property int pad: 3
                readonly property real cellW: (width - pad * 2) / root.effects.length
                readonly property int selIndex: root.effects.indexOf(root.currentEffect)

                Rectangle {
                    x: segment.pad + Math.max(0, segment.selIndex) * segment.cellW
                    y: segment.pad
                    width: segment.cellW
                    height: segment.height - segment.pad * 2
                    radius: 9
                    opacity: segment.selIndex >= 0 ? 1 : 0
                    color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.20)
                    border.width: 1
                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.35)

                    Behavior on x       { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                }

                Repeater {
                    model: root.effects

                    delegate: Item {
                        id: cell

                        required property string modelData
                        required property int index

                        readonly property bool selected: index === segment.selIndex

                        x: segment.pad + index * segment.cellW
                        y: segment.pad
                        width: segment.cellW
                        height: segment.height - segment.pad * 2

                        Text {
                            anchors.centerIn: parent
                            text: cell.modelData.charAt(0).toUpperCase() + cell.modelData.slice(1)
                            font.pixelSize: 11
                            font.weight: cell.selected ? Font.DemiBold : Font.Medium
                            color: cell.selected ? root.accentColor
                                 : (cellMouse.containsMouse ? root.textColor : root.textSecondaryColor)
                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setEffect(cell.modelData)
                        }
                    }
                }
            }
        }
    }
}
