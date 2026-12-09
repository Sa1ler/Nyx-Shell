import QtQuick
import Quickshell
import Quickshell.Networking

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    // ===== Появление / исчезновение =====
    // Loader создаёт виджет уже активным, поэтому включаем на следующем кадре
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    // При anchors.fill свойство y игнорируется, поэтому сдвиг через transform
    transform: Translate {
        y: root.shown ? 0 : -25
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
    }

    // ===== Цвета (всё из общей темы) =====
    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    readonly property color textSecondaryColor: colors ? colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: colors ? colors.textDisabled : "#666666"
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"
    readonly property color borderColor: colors ? colors.border : "#333333"
    readonly property color surfaceHoverColor: colors ? colors.surfaceHover : "#1A1A1A"
    readonly property color errorColor: "#FF5C5C"

    // ===== Устройство и состояние Wi-Fi =====
    readonly property var wifiDevice: {
        var devs = Networking.devices.values
        for (var i = 0; i < devs.length; i++)
            if (devs[i].type === DeviceType.Wifi) return devs[i]
        return null
    }

    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool hwBlocked: !Networking.wifiHardwareEnabled
    readonly property bool listReady: wifiDevice !== null && wifiOn && !hwBlocked

    readonly property var activeNet: {
        if (!wifiDevice) return null
        var nets = wifiDevice.networks.values
        for (var i = 0; i < nets.length; i++)
            if (nets[i].connected) return nets[i]
        return null
    }

    // Сканирование идёт только пока панель открыта
    readonly property bool scanning: active && listReady

    function applyScanner() {
        if (wifiDevice && wifiDevice.scannerEnabled !== scanning)
            wifiDevice.scannerEnabled = scanning
    }

    onScanningChanged: applyScanner()
    onWifiDeviceChanged: { applyScanner(); rebuildTimer.restart() }
    onActiveNetChanged: rebuildTimer.restart()
    onWifiOnChanged: if (!wifiOn) expandedNet = null

    Component.onCompleted: {
        applyScanner()
        rebuild()
        Qt.callLater(function() {
            root.appeared = true
            focusScope.forceActiveFocus()
        })
    }

    Component.onDestruction: {
        try {
            if (root.wifiDevice) root.wifiDevice.scannerEnabled = false
        } catch (e) {}
    }

    // ===== Список сетей =====
    // Порядок: подключённая, сохранённые, затем по уровню сигнала (по тем же 4 делениям,
    // что и в индикаторе, поэтому строки не прыгают от малых колебаний сигнала)
    property var sorted: []
    property var expandedNet: null      // сеть с открытым полем пароля

    onExpandedNetChanged: if (expandedNet === null) rebuild()

    function barsOf(s) { return Math.min(4, Math.floor(s * 5)) }

    function sameList(a, b) {
        if (a.length !== b.length) return false
        for (var i = 0; i < a.length; i++)
            if (a[i] !== b[i]) return false
        return true
    }

    function rebuild() {
        // Пока вводят пароль, строки не двигаем
        if (root.expandedNet !== null) return

        var src = root.wifiDevice ? root.wifiDevice.networks.values : []
        var arr = []
        for (var i = 0; i < src.length; i++) {
            var n = src[i]
            if (n && n.name && n.name.length > 0) arr.push(n)
        }
        arr.sort(function (a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.known !== b.known) return a.known ? -1 : 1
            var ba = root.barsOf(a.signalStrength)
            var bb = root.barsOf(b.signalStrength)
            if (ba !== bb) return bb - ba
            return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0)
        })
        if (!root.sameList(arr, root.sorted)) root.sorted = arr
    }

    Connections {
        target: root.wifiDevice ? root.wifiDevice.networks : null
        function onValuesChanged() { rebuildTimer.restart() }
    }

    Timer {
        id: rebuildTimer
        interval: 250
        onTriggered: root.rebuild()
    }

    // Обновление порядка по уровню сигнала: только пока открыта панель и идёт сканирование
    Timer {
        interval: 3000
        repeat: true
        running: root.scanning
        onTriggered: root.rebuild()
    }

    // ===== Вспомогательное =====
    function sfx(name) { if (soundManager) soundManager.play(name) }

    function isSecured(sec) {
        return sec !== WifiSecurityType.Open
            && sec !== WifiSecurityType.Owe
            && sec !== WifiSecurityType.Unknown
    }

    // connectWithPsk() применим только к этим типам защиты
    function canPrompt(sec) {
        return sec === WifiSecurityType.WpaPsk
            || sec === WifiSecurityType.Wpa2Psk
            || sec === WifiSecurityType.Sae
    }

    function secLabel(sec) {
        switch (sec) {
        case WifiSecurityType.Open:          return "Открытая"
        case WifiSecurityType.Owe:           return "Открытая (OWE)"
        case WifiSecurityType.WpaPsk:        return "WPA"
        case WifiSecurityType.Wpa2Psk:       return "WPA2"
        case WifiSecurityType.Sae:           return "WPA3"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:    return "WEP"
        case WifiSecurityType.WpaEap:
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.Wpa3SuiteB192:
        case WifiSecurityType.Leap:          return "Enterprise"
        }
        return ""
    }

    function failText(reason, usedPsk) {
        try {
            switch (reason) {
            case ConnectionFailReason.NoSecrets:
                return usedPsk ? "Неверный пароль" : "Нужен пароль"
            case ConnectionFailReason.WifiAuthTimeout:
                return usedPsk ? "Неверный пароль или сеть не отвечает" : "Сеть не отвечает"
            case ConnectionFailReason.WifiNetworkLost:
                return "Сеть недоступна"
            case ConnectionFailReason.WifiClientDisconnected:
                return "Соединение прервано"
            case ConnectionFailReason.WifiClientFailed:
                return "Ошибка Wi-Fi адаптера"
            }
        } catch (e) {}
        return "Не удалось подключиться"
    }

    readonly property string subtitle: {
        if (!wifiDevice) return "Адаптер не найден"
        if (hwBlocked) return "Заблокировано (rfkill)"
        if (!wifiOn) return "Выключено"
        if (activeNet) return "Подключено к " + activeNet.name
        return "Не подключено"
    }

    readonly property bool searching: listReady && sorted.length === 0
    readonly property string emptyTitle: !wifiDevice ? "Нет Wi-Fi адаптера"
        : (hwBlocked ? "Wi-Fi заблокирован" : (!wifiOn ? "Wi-Fi выключен" : "Поиск сетей"))
    readonly property string emptySub: !wifiDevice ? "NetworkManager не видит устройство"
        : (hwBlocked ? "Снимите аппаратную блокировку" : (!wifiOn ? "Включите переключателем сверху" : "Подождите пару секунд"))
    readonly property string emptyIcon: !wifiDevice ? "\uf071" : (hwBlocked ? "\uf05e" : "\uf1eb")

    // ===== Переключатель =====
    component SwitchPill: Rectangle {
        id: tg

        property bool checked: false
        property bool allowed: true
        signal toggled()

        width: 42
        height: 24
        radius: 12
        color: checked ? root.accentColor : "#1A1A1A"
        border.width: 1
        border.color: checked ? root.accentColor : root.borderColor
        opacity: allowed ? 1 : 0.4

        Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutQuint } }

        Rectangle {
            y: 3
            x: tg.checked ? tg.width - width - 3 : 3
            width: 18
            height: 18
            radius: 9
            color: tg.checked ? "#000000" : root.textSecondaryColor

            Behavior on x     { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutQuint } }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            enabled: tg.allowed
            cursorShape: Qt.PointingHandCursor
            onClicked: tg.toggled()
        }
    }

    // ===== Фон =====
    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "#000000"

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.expandedNet !== null) root.expandedNet = null
                else root.close()
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            color: "transparent"
        }
    }

    FocusScope {
        id: focusScope
        anchors.fill: parent

        Keys.onEscapePressed: event => {
            if (root.expandedNet !== null) root.expandedNet = null
            else root.close()
            event.accepted = true
        }

        // ===== Шапка =====
        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 14
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 40

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 70
                spacing: 2

                Text {
                    text: "Wi-Fi"
                    color: root.textColor
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    font.family: "CaskaydiaCove Nerd Font"
                }

                Text {
                    width: parent.width
                    text: root.subtitle
                    elide: Text.ElideRight
                    color: root.activeNet ? root.accentColor : root.textSecondaryColor
                    font.pixelSize: 11
                    font.family: "Inter"
                }
            }

            SwitchPill {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.wifiOn
                allowed: !root.hwBlocked && root.wifiDevice !== null
                onToggled: {
                    root.sfx("switch.wav")
                    Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }
        }

        // ===== Список =====
        Item {
            id: listArea
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 8
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.bottomMargin: 10

            ListView {
                id: netList
                anchors.fill: parent
                anchors.rightMargin: 6
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                visible: root.listReady
                // ScriptModel сравнивает списки и не пересоздаёт неизменившиеся строки
                model: ScriptModel { values: root.sorted }

                delegate: Item {
                    id: row

                    required property var modelData

                    readonly property var net: modelData
                    readonly property bool isConnected: net ? net.connected : false
                    readonly property bool isKnown: net ? net.known : false
                    readonly property bool isBusy: net ? net.stateChanging : false
                    readonly property int sec: net ? net.security : -1
                    readonly property bool secured: root.isSecured(sec)
                    readonly property bool expanded: net !== null && root.expandedNet === net
                    readonly property int bars: net ? root.barsOf(net.signalStrength) : 0

                    property string error: ""
                    property bool usedPsk: false
                    property bool showPsk: false

                    readonly property int minPsk: sec === WifiSecurityType.Sae ? 1 : 8

                    readonly property string subText: {
                        if (error !== "") return error
                        if (isBusy) return isConnected ? "Отключение…" : "Подключение…"
                        var parts = []
                        if (isConnected) parts.push("Подключено")
                        else if (isKnown) parts.push("Сохранена")
                        var s = root.secLabel(sec)
                        if (s !== "") parts.push(s)
                        return parts.join(" · ")
                    }

                    width: netList.width
                    height: head.height + (expanded ? panel.height + 6 : 0)
                    clip: true

                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

                    // ----- действия -----
                    function activate() {
                        if (!net || isBusy || isConnected) return
                        root.sfx("click.wav")
                        error = ""
                        if (secured && !isKnown && root.canPrompt(sec)) {
                            root.expandedNet = expanded ? null : net
                        } else {
                            usedPsk = false
                            root.expandedNet = null
                            net.connect()
                        }
                    }

                    function submit() {
                        if (!net) return
                        if (pskField.text.length < minPsk) {
                            error = "Минимум " + minPsk + " символов"
                            return
                        }
                        error = ""
                        usedPsk = true
                        root.sfx("click.wav")
                        net.connectWithPsk(pskField.text)
                    }

                    function disconnectNet() {
                        if (!net) return
                        root.sfx("click.wav")
                        net.disconnect()
                    }

                    function forgetNet() {
                        if (!net) return
                        root.sfx("click.wav")
                        if (root.expandedNet === net) root.expandedNet = null
                        error = ""
                        net.forget()
                    }

                    function fail(reason) {
                        error = root.failText(reason, usedPsk)
                        if (secured && root.canPrompt(sec)) {
                            root.expandedNet = net
                            pskField.forceActiveFocus()
                            pskField.selectAll()
                        }
                    }

                    function connectionChanged() {
                        if (!net) return
                        if (net.connected) {
                            error = ""
                            usedPsk = false
                            if (root.expandedNet === net) root.expandedNet = null
                            root.sfx("connect.wav")
                        } else {
                            root.sfx("disconnect.wav")
                        }
                    }

                    Connections {
                        target: row.net
                        ignoreUnknownSignals: true
                        function onConnectionFailed(reason) { row.fail(reason) }
                        function onConnectedChanged() { row.connectionChanged() }
                    }

                    // ----- строка сети -----
                    Rectangle {
                        id: head
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 46
                        radius: 12
                        color: row.isConnected
                            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14)
                            : (headMouse.containsMouse
                                ? Qt.rgba(root.surfaceHoverColor.r, root.surfaceHoverColor.g, root.surfaceHoverColor.b, 0.6)
                                : "transparent")
                        border.width: row.isConnected ? 1 : 0
                        border.color: root.accentColor

                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutQuint } }

                        MouseArea {
                            id: headMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.activate()
                        }

                        // Деления сигнала: те же пороги, что в индикаторе
                        Row {
                            id: barsRow
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            height: 18

                            Repeater {
                                model: 4

                                Rectangle {
                                    required property int index
                                    readonly property bool lit: row.bars > index

                                    anchors.bottom: parent.bottom
                                    width: 3
                                    height: 6 + index * 4
                                    radius: 1
                                    color: lit ? root.accentColor : root.textSecondaryColor
                                    opacity: lit ? 1.0 : 0.3
                                }
                            }
                        }

                        Column {
                            anchors.left: barsRow.right
                            anchors.leftMargin: 14
                            anchors.right: actions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: row.net ? row.net.name : ""
                                elide: Text.ElideRight
                                color: row.isConnected ? root.accentColor : root.textColor
                                font.pixelSize: 13
                                font.weight: row.isConnected ? Font.DemiBold : Font.Medium
                                font.family: "Inter"
                            }

                            Text {
                                width: parent.width
                                text: row.subText
                                elide: Text.ElideRight
                                color: row.error !== "" ? root.errorColor : root.textSecondaryColor
                                font.pixelSize: 11
                                font.family: "Inter"
                            }
                        }

                        Row {
                            id: actions
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            // Спиннер: крутится только пока идёт подключение
                            Text {
                                visible: row.isBusy
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf110"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 14
                                color: root.accentColor

                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 900
                                    loops: Animation.Infinite
                                    running: row.isBusy && root.shown
                                }
                            }

                            // Замок у защищённых сетей
                            Text {
                                visible: row.secured && !row.isConnected && !row.isBusy
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf023"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 12
                                color: root.textDisabledColor
                            }

                            // Отключить
                            Rectangle {
                                visible: row.isConnected && !row.isBusy
                                anchors.verticalCenter: parent.verticalCenter
                                height: 26
                                width: discText.implicitWidth + 22
                                radius: 13
                                color: discMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: root.borderColor

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    id: discText
                                    anchors.centerIn: parent
                                    text: "Отключить"
                                    color: root.textColor
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    font.family: "Inter"
                                }

                                MouseArea {
                                    id: discMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.disconnectNet()
                                }
                            }

                            // Забыть сеть
                            Rectangle {
                                visible: row.isKnown && !row.isBusy
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26
                                height: 26
                                radius: 13
                                color: forgetMouse.containsMouse ? Qt.rgba(1, 0.36, 0.36, 0.18) : "transparent"

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf1f8"
                                    font.family: "Font Awesome 6 Free Solid"
                                    font.pixelSize: 12
                                    color: forgetMouse.containsMouse ? root.errorColor : root.textSecondaryColor
                                }

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.forgetNet()
                                }
                            }
                        }
                    }

                    // ----- поле пароля -----
                    Item {
                        id: panel
                        anchors.top: head.bottom
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 72

                        opacity: row.expanded ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

                        onVisibleChanged: {
                            if (visible) {
                                pskField.forceActiveFocus()
                            } else {
                                pskField.text = ""
                                row.showPsk = false
                            }
                        }

                        Rectangle {
                            id: pskBox
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: connectBtn.left
                            anchors.rightMargin: 8
                            height: 40
                            radius: 12
                            color: "#111111"
                            border.width: pskField.activeFocus ? 2 : 1
                            border.color: row.error !== "" ? root.errorColor
                                : (pskField.activeFocus ? root.accentColor : root.borderColor)

                            Behavior on border.color { ColorAnimation { duration: 200; easing.type: Easing.OutQuint } }

                            TextInput {
                                id: pskField
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.right: eyeBtn.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.textColor
                                font.pixelSize: 14
                                font.family: "Inter"
                                echoMode: row.showPsk ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "•"
                                maximumLength: 64
                                clip: true
                                selectByMouse: true

                                onTextChanged: if (row.error !== "") row.error = ""
                                onAccepted: row.submit()

                                Keys.onEscapePressed: function(event) {
                                    root.expandedNet = null
                                    event.accepted = true
                                }

                                Text {
                                    anchors.fill: parent
                                    visible: pskField.text === ""
                                    text: "Пароль"
                                    color: root.textDisabledColor
                                    font.pixelSize: 14
                                    font.family: "Inter"
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            Text {
                                id: eyeBtn
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.showPsk ? "\uf070" : "\uf06e"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 14
                                color: eyeMouse.containsMouse ? root.textColor : root.textSecondaryColor

                                MouseArea {
                                    id: eyeMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.showPsk = !row.showPsk
                                }
                            }
                        }

                        Rectangle {
                            id: connectBtn
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: 112
                            height: 40
                            radius: 12
                            opacity: row.isBusy ? 0.5 : 1.0
                            scale: connectMouse.pressed ? 0.96 : 1.0

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.accentColor }
                                GradientStop { position: 1.0; color: Qt.lighter(root.accentColor, 1.15) }
                            }

                            Behavior on scale   { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: "Подключить"
                                color: "#000000"
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                font.family: "Inter"
                            }

                            MouseArea {
                                id: connectMouse
                                anchors.fill: parent
                                enabled: !row.isBusy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.submit()
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.bottom: parent.bottom
                            text: root.secLabel(row.sec) + " · от " + row.minPsk + " симв."
                            color: root.textSecondaryColor
                            font.pixelSize: 11
                            font.family: "Inter"
                        }

                        Text {
                            visible: row.isKnown
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.bottom: parent.bottom
                            text: "Забыть сеть"
                            color: forgetLinkMouse.containsMouse ? root.errorColor : root.textSecondaryColor
                            font.pixelSize: 11
                            font.family: "Inter"

                            MouseArea {
                                id: forgetLinkMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.forgetNet()
                            }
                        }
                    }
                }
            }

            // Полоса прокрутки: простой прямоугольник, без QtQuick.Controls
            Rectangle {
                visible: root.listReady && netList.contentHeight > netList.height
                anchors.right: parent.right
                width: 3
                radius: 1.5
                color: root.surfaceHoverColor
                y: netList.visibleArea.yPosition * netList.height
                height: Math.max(20, netList.visibleArea.heightRatio * netList.height)
            }

            // ===== Пустое состояние =====
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: !root.listReady || root.sorted.length === 0

                Rectangle {
                    width: 64
                    height: 64
                    radius: 32
                    color: "#1A1A1A"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        anchors.centerIn: parent
                        visible: !root.searching
                        text: root.emptyIcon
                        font.family: "Font Awesome 6 Free Solid"
                        font.pixelSize: 26
                        color: root.textDisabledColor
                        opacity: 0.6
                    }

                    // Крутится только пока идёт поиск и список пуст
                    Text {
                        anchors.centerIn: parent
                        visible: root.searching
                        text: "\uf110"
                        font.family: "Font Awesome 6 Free Solid"
                        font.pixelSize: 26
                        color: root.accentColor

                        RotationAnimator on rotation {
                            from: 0
                            to: 360
                            duration: 1100
                            loops: Animation.Infinite
                            running: root.searching && root.shown
                        }
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.emptyTitle
                        color: root.textColor
                        font.pixelSize: 15
                        font.bold: true
                        font.family: "Inter"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.emptySub
                        color: root.textSecondaryColor
                        font.pixelSize: 12
                        font.family: "Inter"
                    }
                }
            }
        }
    }
}
