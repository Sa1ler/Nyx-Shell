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

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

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

    // ===== Единые «часы» для круговых волн =====
    // Один таймер анимации на весь виджет. Работает только пока есть что показывать:
    // волны вокруг значка при подключении и радар при поиске сетей.
    property real pulse: 0
    readonly property bool searching: listReady && sorted.length === 0
    readonly property bool connectedNow: listReady && activeNet !== null
    readonly property bool animatePulse: shown && (connectedNow || searching)

    NumberAnimation on pulse {
        from: 0
        to: 1
        duration: 2600
        loops: Animation.Infinite
        running: root.animatePulse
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

    function groupOf(n) {
        if (!n) return ""
        if (n.connected) return "Подключено"
        return n.known ? "Сохранённые" : "Доступные сети"
    }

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
        if (activeNet) return activeNet.name
        return "Не подключено"
    }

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

        width: 46
        height: 26
        radius: 13
        color: checked ? root.accentColor : "#1A1A1A"
        border.width: 1
        border.color: checked ? root.accentColor : root.borderColor
        opacity: allowed ? 1 : 0.4

        Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutQuint } }

        Rectangle {
            y: 3
            x: tg.checked ? tg.width - width - 3 : 3
            width: tgMouse.pressed ? 24 : 20
            height: 20
            radius: 10
            color: tg.checked ? "#000000" : root.textSecondaryColor

            Behavior on x     { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 220; easing.type: Easing.OutQuint } }
        }

        MouseArea {
            id: tgMouse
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

        // Мягкое свечение акцентным цветом сверху: ярче при активном подключении
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 130
            radius: 20
            opacity: root.connectedNow ? 1.0 : 0.45
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

            gradient: Gradient {
                GradientStop { position: 0.0; color: root.alpha(root.accentColor, 0.16) }
                GradientStop { position: 1.0; color: "transparent" }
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

        // Навигация стрелками: тот же выбор, что и при наведении мыши
        Keys.onDownPressed: event => {
            if (root.expandedNet === null && netList.count > 0) {
                netList.currentIndex = Math.min(netList.count - 1, netList.currentIndex + 1)
                netList.positionViewAtIndex(netList.currentIndex, ListView.Contain)
                root.sfx("click.wav")
            }
            event.accepted = true
        }
        Keys.onUpPressed: event => {
            if (root.expandedNet === null && netList.count > 0) {
                netList.currentIndex = Math.max(0, netList.currentIndex - 1)
                netList.positionViewAtIndex(netList.currentIndex, ListView.Contain)
                root.sfx("click.wav")
            }
            event.accepted = true
        }
        Keys.onReturnPressed: event => {
            if (root.expandedNet === null && netList.currentItem) netList.currentItem.activate()
            event.accepted = true
        }
        Keys.onDeletePressed: event => {
            if (root.expandedNet === null && netList.currentItem) netList.currentItem.forgetNet()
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
            height: 52

            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }

            transform: Translate {
                y: root.shown ? 0 : -10
                Behavior on y { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }
            }

            // Значок с волнами при подключении
            Item {
                id: hero
                width: 44
                height: 44
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: 2

                    Rectangle {
                        required property int index
                        readonly property real p: (root.pulse + index * 0.5) % 1

                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: "transparent"
                        border.width: 1.5
                        border.color: root.accentColor
                        visible: root.connectedNow
                        scale: 1 + p * 0.85
                        opacity: root.connectedNow ? (1 - p) * 0.5 : 0
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 22
                    color: root.connectedNow ? root.alpha(root.accentColor, 0.18) : "#111111"
                    border.width: 1
                    border.color: root.connectedNow ? root.alpha(root.accentColor, 0.6) : root.borderColor

                    Behavior on color { ColorAnimation { duration: 400; easing.type: Easing.OutQuint } }
                    Behavior on border.color { ColorAnimation { duration: 400; easing.type: Easing.OutQuint } }

                    Text {
                        anchors.centerIn: parent
                        text: "\uf1eb"
                        font.family: "Font Awesome 6 Free Solid"
                        font.pixelSize: 19
                        color: root.connectedNow ? root.accentColor : root.textSecondaryColor
                        opacity: root.wifiOn ? 1 : 0.5

                        Behavior on color { ColorAnimation { duration: 400; easing.type: Easing.OutQuint } }
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                    }
                }
            }

            Column {
                anchors.left: hero.right
                anchors.leftMargin: 14
                anchors.right: toggle.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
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
                    color: root.connectedNow ? root.accentColor : root.textSecondaryColor
                    font.pixelSize: 11
                    font.family: "Inter"

                    Behavior on color { ColorAnimation { duration: 400; easing.type: Easing.OutQuint } }
                }
            }

            SwitchPill {
                id: toggle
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

        // Тонкий разделитель под шапкой
        Rectangle {
            id: divider
            anchors.top: header.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 1
            color: Qt.rgba(1, 1, 1, 0.06)
        }

        // ===== Список =====
        Item {
            id: listArea
            anchors.top: divider.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 4
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            anchors.bottomMargin: 10

            ListView {
                id: netList
                anchors.fill: parent
                anchors.rightMargin: 6
                clip: true
                spacing: 2
                currentIndex: -1
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                visible: root.listReady
                // ScriptModel сравнивает списки и не пересоздаёт неизменившиеся строки
                model: ScriptModel { values: root.sorted }

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index

                    readonly property var net: modelData
                    readonly property bool isConnected: net ? net.connected : false
                    readonly property bool isKnown: net ? net.known : false
                    readonly property bool isBusy: net ? net.stateChanging : false
                    readonly property int sec: net ? net.security : -1
                    readonly property bool secured: root.isSecured(sec)
                    readonly property bool expanded: net !== null && root.expandedNet === net
                    readonly property bool isCurrent: ListView.isCurrentItem
                    readonly property int bars: net ? root.barsOf(net.signalStrength) : 0
                    readonly property int percent: net ? Math.round(net.signalStrength * 100) : 0

                    readonly property string group: root.groupOf(net)
                    readonly property bool showGroup: index === 0 || root.groupOf(root.sorted[index - 1]) !== group
                    readonly property int groupH: showGroup ? 24 : 0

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
                        parts.push(percent + "%")
                        return parts.join(" · ")
                    }

                    width: netList.width
                    height: groupH + head.height + (expanded ? panel.height + 6 : 0)
                    clip: true

                    Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

                    // Появление строки: плавно снизу, с задержкой по номеру (каскад)
                    property real enter: 0
                    opacity: enter
                    transform: Translate { y: (1 - row.enter) * 14 }

                    SequentialAnimation {
                        id: enterAnim
                        PauseAnimation { duration: Math.min(row.index, 8) * 40 }
                        NumberAnimation {
                            target: row
                            property: "enter"
                            from: 0
                            to: 1
                            duration: 380
                            easing.type: Easing.OutQuint
                        }
                    }

                    Component.onCompleted: enterAnim.start()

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
                            pskShake.restart()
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
                        shakeAnim.restart()
                        if (secured && root.canPrompt(sec)) {
                            root.expandedNet = net
                            pskField.forceActiveFocus()
                            pskField.selectAll()
                            pskShake.restart()
                        }
                    }

                    function connectionChanged() {
                        if (!net) return
                        if (net.connected) {
                            error = ""
                            usedPsk = false
                            if (root.expandedNet === net) root.expandedNet = null
                            flashAnim.restart()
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

                    // ----- заголовок группы -----
                    Text {
                        visible: row.showGroup
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        text: row.group.toUpperCase()
                        color: root.textDisabledColor
                        font.pixelSize: 10
                        font.letterSpacing: 1.2
                        font.weight: Font.DemiBold
                        font.family: "Inter"
                    }

                    // ----- строка сети -----
                    Rectangle {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: row.groupH
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 50
                        radius: 14
                        color: "transparent"

                        // Дрожание при ошибке
                        transform: Translate { id: shakeT }

                        SequentialAnimation {
                            id: shakeAnim
                            NumberAnimation { target: shakeT; property: "x"; to: -7; duration: 50 }
                            NumberAnimation { target: shakeT; property: "x"; to: 6; duration: 70 }
                            NumberAnimation { target: shakeT; property: "x"; to: -4; duration: 60 }
                            NumberAnimation { target: shakeT; property: "x"; to: 2; duration: 50 }
                            NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 }
                        }

                        // Подсветка выбранной (мышь или клавиатура) строки
                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: root.alpha(root.surfaceHoverColor, 0.7)
                            opacity: row.isCurrent && !row.isConnected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                        }

                        // Подключённая сеть: градиентная заливка и контур
                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            opacity: row.isConnected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.alpha(root.accentColor, 0.24) }
                                GradientStop { position: 1.0; color: root.alpha(root.accentColor, 0.06) }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: "transparent"
                                border.width: 1
                                border.color: root.alpha(root.accentColor, 0.55)
                            }
                        }

                        // Вспышка при успешном подключении
                        Rectangle {
                            id: flash
                            anchors.fill: parent
                            radius: 14
                            color: root.accentColor
                            opacity: 0
                        }

                        SequentialAnimation {
                            id: flashAnim
                            NumberAnimation { target: flash; property: "opacity"; from: 0.4; to: 0; duration: 750; easing.type: Easing.OutQuad }
                        }

                        // Акцентная черта слева: растёт у выбранной и подключённой строки
                        Rectangle {
                            x: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            radius: 1.5
                            color: root.accentColor
                            height: (row.isConnected || row.isCurrent) ? 24 : 0
                            opacity: height > 0 ? 1 : 0

                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                        }

                        MouseArea {
                            id: headMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.activate()
                            // Только реальное движение мыши: прокрутка и клавиши не перебивают выбор
                            onPositionChanged: netList.currentIndex = row.index
                        }

                        // Деления сигнала: те же пороги, что в индикаторе
                        Row {
                            id: barsRow
                            anchors.left: parent.left
                            anchors.leftMargin: 18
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

                                    Behavior on color   { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                                    Behavior on opacity { NumberAnimation { duration: 300 } }
                                }
                            }
                        }

                        Column {
                            anchors.left: barsRow.right
                            anchors.leftMargin: 14
                            anchors.right: actions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: row.net ? row.net.name : ""
                                elide: Text.ElideRight
                                color: row.isConnected ? root.accentColor : root.textColor
                                font.pixelSize: 13
                                font.weight: row.isConnected ? Font.DemiBold : Font.Medium
                                font.family: "Inter"

                                Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            }

                            Text {
                                width: parent.width
                                text: row.subText
                                elide: Text.ElideRight
                                color: row.error !== "" ? root.errorColor : root.textSecondaryColor
                                font.pixelSize: 11
                                font.family: "Inter"

                                Behavior on color { ColorAnimation { duration: 200 } }
                            }
                        }

                        Row {
                            id: actions
                            anchors.right: parent.right
                            anchors.rightMargin: 12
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
                                height: 28
                                width: discText.implicitWidth + 24
                                radius: 14
                                color: discMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                                border.width: 1
                                border.color: discMouse.containsMouse ? root.alpha(root.accentColor, 0.7) : root.borderColor
                                scale: discMouse.pressed ? 0.94 : 1.0

                                Behavior on color        { ColorAnimation { duration: 160 } }
                                Behavior on border.color { ColorAnimation { duration: 160 } }
                                Behavior on scale        { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }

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
                                width: 28
                                height: 28
                                radius: 14
                                color: forgetMouse.containsMouse ? Qt.rgba(1, 0.36, 0.36, 0.2) : "transparent"
                                scale: forgetMouse.pressed ? 0.9 : 1.0

                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf1f8"
                                    font.family: "Font Awesome 6 Free Solid"
                                    font.pixelSize: 12
                                    color: forgetMouse.containsMouse ? root.errorColor : root.textSecondaryColor

                                    Behavior on color { ColorAnimation { duration: 160 } }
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

                        // Бегущая полоска внизу строки: только пока идёт подключение
                        Item {
                            id: busyTrack
                            visible: row.isBusy
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            anchors.bottomMargin: 3
                            height: 2
                            clip: true

                            Rectangle {
                                id: chunk
                                width: busyTrack.width * 0.35
                                height: 2
                                radius: 1

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.5; color: root.accentColor }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }

                                NumberAnimation on x {
                                    from: -chunk.width
                                    to: busyTrack.width
                                    duration: 1100
                                    loops: Animation.Infinite
                                    running: row.isBusy && root.shown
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
                        height: 78

                        opacity: row.expanded ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

                        transform: Translate {
                            y: row.expanded ? 0 : -8
                            Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                        }

                        onVisibleChanged: {
                            if (visible) {
                                pskField.forceActiveFocus()
                            } else {
                                pskField.text = ""
                                row.showPsk = false
                                focusScope.forceActiveFocus()
                            }
                        }

                        // Дрожание поля при неверном пароле
                        SequentialAnimation {
                            id: pskShake
                            NumberAnimation { target: pskShakeT; property: "x"; to: -6; duration: 45 }
                            NumberAnimation { target: pskShakeT; property: "x"; to: 5; duration: 60 }
                            NumberAnimation { target: pskShakeT; property: "x"; to: -3; duration: 55 }
                            NumberAnimation { target: pskShakeT; property: "x"; to: 0; duration: 45 }
                        }

                        Rectangle {
                            id: pskBox
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: connectBtn.left
                            anchors.rightMargin: 8
                            height: 42
                            radius: 14
                            color: "#111111"
                            border.width: pskField.activeFocus ? 2 : 1
                            border.color: row.error !== "" ? root.errorColor
                                : (pskField.activeFocus ? root.accentColor : root.borderColor)

                            transform: Translate { id: pskShakeT }

                            Behavior on border.color { ColorAnimation { duration: 220; easing.type: Easing.OutQuint } }

                            // Свечение при фокусе
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -3
                                radius: 17
                                color: "transparent"
                                border.width: 3
                                border.color: row.error !== "" ? root.errorColor : root.accentColor
                                opacity: pskField.activeFocus ? 0.22 : 0
                                Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            }

                            Text {
                                id: keyIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf084"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 13
                                color: pskField.activeFocus ? root.accentColor : root.textDisabledColor

                                Behavior on color { ColorAnimation { duration: 250 } }
                            }

                            TextInput {
                                id: pskField
                                anchors.left: keyIcon.right
                                anchors.leftMargin: 10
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
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.showPsk ? "\uf070" : "\uf06e"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 14
                                color: eyeMouse.containsMouse ? root.textColor : root.textSecondaryColor

                                Behavior on color { ColorAnimation { duration: 160 } }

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
                            width: 116
                            height: 42
                            radius: 14
                            opacity: row.isBusy ? 0.75 : 1.0
                            scale: connectMouse.pressed ? 0.96 : (connectMouse.containsMouse ? 1.03 : 1.0)

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.accentColor }
                                GradientStop { position: 1.0; color: Qt.lighter(root.accentColor, 1.15) }
                            }

                            Behavior on scale   { NumberAnimation { duration: 160; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 160 } }

                            // Блик, как у выбранной строки лаунчера
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: parent.height * 0.55
                                radius: 14
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.22) }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !row.isBusy
                                text: "Подключить"
                                color: "#000000"
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                font.family: "Inter"
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: row.isBusy
                                text: "\uf110"
                                font.family: "Font Awesome 6 Free Solid"
                                font.pixelSize: 15
                                color: "#000000"

                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 900
                                    loops: Animation.Infinite
                                    running: row.isBusy && root.shown
                                }
                            }

                            MouseArea {
                                id: connectMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !row.isBusy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.submit()
                            }
                        }

                        // Подсказка или ошибка под полем
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            text: row.error !== ""
                                ? row.error
                                : (root.secLabel(row.sec) + " · от " + row.minPsk + " симв.")
                            color: row.error !== "" ? root.errorColor : root.textSecondaryColor
                            font.pixelSize: 11
                            font.family: "Inter"

                            Behavior on color { ColorAnimation { duration: 200 } }
                        }

                        Text {
                            visible: row.isKnown
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2
                            text: "Забыть сеть"
                            color: forgetLinkMouse.containsMouse ? root.errorColor : root.textSecondaryColor
                            font.pixelSize: 11
                            font.family: "Inter"

                            Behavior on color { ColorAnimation { duration: 160 } }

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

            // Затемнение краёв списка: подсказывает, что список прокручивается
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: 6
                height: 14
                z: 2
                opacity: root.listReady && netList.contentY > 2 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#000000" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: 6
                height: 18
                z: 2
                opacity: root.listReady && (netList.contentHeight - netList.contentY - netList.height) > 2 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: "#000000" }
                }
            }

            // Полоса прокрутки: простой прямоугольник, без QtQuick.Controls
            Rectangle {
                visible: root.listReady && netList.contentHeight > netList.height
                anchors.right: parent.right
                width: 3
                radius: 1.5
                color: root.alpha(root.accentColor, 0.5)
                y: netList.visibleArea.yPosition * netList.height
                height: Math.max(20, netList.visibleArea.heightRatio * netList.height)
            }

            // ===== Пустое состояние: радар при поиске =====
            Item {
                id: emptyState
                anchors.centerIn: parent
                width: 220
                height: 210
                visible: !root.listReady || root.sorted.length === 0

                Item {
                    id: radar
                    width: 140
                    height: 140
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter

                    Repeater {
                        model: 3

                        Rectangle {
                            required property int index
                            readonly property real p: (root.pulse + index / 3) % 1

                            anchors.centerIn: parent
                            width: 140
                            height: 140
                            radius: 70
                            color: "transparent"
                            border.width: 1.5
                            border.color: root.accentColor
                            visible: root.searching
                            scale: 0.4 + p * 0.6
                            opacity: root.searching ? (1 - p) * 0.55 : 0
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 64
                        height: 64
                        radius: 32
                        color: "#1A1A1A"
                        border.width: 1
                        border.color: root.searching ? root.alpha(root.accentColor, 0.5) : root.borderColor

                        Behavior on border.color { ColorAnimation { duration: 300 } }

                        Text {
                            anchors.centerIn: parent
                            text: root.emptyIcon
                            font.family: "Font Awesome 6 Free Solid"
                            font.pixelSize: 26
                            color: root.searching ? root.accentColor : root.textDisabledColor
                            opacity: root.searching ? 1 : 0.6

                            Behavior on color { ColorAnimation { duration: 300 } }
                        }
                    }
                }

                Column {
                    anchors.top: radar.bottom
                    anchors.topMargin: 6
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
