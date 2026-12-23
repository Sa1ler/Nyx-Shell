import QtQuick
import Quickshell
import Quickshell.Networking

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    // Видимостью управляет остров: панель плавно гаснет вместе с ним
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

    // Производные цвета считаются один раз, а не в каждой строке списка
    readonly property color hoverFillColor: alpha(surfaceHoverColor, 0.7)
    readonly property color connFillColor: alpha(accentColor, 0.15)
    readonly property color dimBarColor: alpha(textSecondaryColor, 0.35)
    readonly property color buttonFillColor: alpha(textColor, 0.1)
    readonly property color buttonHoverColor: alpha(textColor, 0.18)

    // ===== Общие компоненты текста =====
    // PlainText отключает автоопределение HTML: быстрее и безопаснее для SSID
    component Label: Text {
        textFormat: Text.PlainText
        font.family: "Inter"
    }

    component Icon: Text {
        textFormat: Text.PlainText
        font.family: "Font Awesome 6 Free Solid"
    }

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
    onActiveChanged: if (active) rebuild()
    onWifiOnChanged: if (!wifiOn) expandedNet = null

    Component.onCompleted: {
        applyScanner()
        rebuild()
        Qt.callLater(function() { focusScope.forceActiveFocus() })
    }

    Component.onDestruction: {
        try {
            if (root.wifiDevice) root.wifiDevice.scannerEnabled = false
        } catch (e) {}
    }

    // ===== Состояния отображения =====
    readonly property bool searching: listReady && sorted.length === 0
    readonly property bool connectedNow: listReady && activeNet !== null

    // ===== Список сетей =====
    // Порядок: подключённая, сохранённые, затем по уровню сигнала (по 4 делениям,
    // поэтому строки не прыгают от малых колебаний сигнала)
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
        // Пока панель закрыта или вводят пароль, список не трогаем
        if (!root.active || root.expandedNet !== null) return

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
        interval: 300
        onTriggered: root.rebuild()
    }

    // Обновление порядка по уровню сигнала: только пока идёт сканирование
    Timer {
        interval: 5000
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

        width: 44
        height: 24
        radius: 12
        color: checked ? root.accentColor : root.buttonFillColor
        opacity: allowed ? 1 : 0.4
        Behavior on color { ColorAnimation { duration: 220 } }

        Rectangle {
            y: 3
            x: tg.checked ? tg.width - width - 3 : 3
            width: tgMouse.pressed ? 22 : 18
            height: 18
            radius: 9
            color: tg.checked ? "#000000" : root.textSecondaryColor
            Behavior on x     { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
            Behavior on width { NumberAnimation { duration: 120 } }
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

    // ===== Одно деление индикатора сигнала =====
    component Bar: Rectangle {
        property bool lit: false
        y: parent.height - height
        width: 3
        radius: 1.5
        color: lit ? root.accentColor : root.dimBarColor
    }

    // ===== Пустое состояние (создаётся только когда нет списка) =====
    Component {
        id: emptyComp

        Column {
            spacing: 6

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.emptyIcon
                SequentialAnimation on opacity {
                    running: root.searching && root.active
                    loops: Animation.Infinite
                    alwaysRunToEnd: true
                    NumberAnimation { to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1;    duration: 650; easing.type: Easing.InOutSine }
                }
                font.pixelSize: 28
                color: root.searching ? root.accentColor : root.textDisabledColor
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.emptyTitle
                color: root.textColor
                font.pixelSize: 15
                font.bold: true
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.emptySub
                color: root.textSecondaryColor
                font.pixelSize: 12
            }
        }
    }

    // Клик по пустому месту (фон и рамку рисует сам остров)
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.expandedNet !== null) root.expandedNet = null
            else root.close()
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

        // Навигация стрелками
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
            height: 48

            Rectangle {
                id: hero
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 20
                color: root.connectedNow ? root.connFillColor : root.buttonFillColor
                Behavior on color { ColorAnimation { duration: 250 } }

                Icon {
                    anchors.centerIn: parent
                    text: "\uf1eb"
                    font.pixelSize: 17
                    color: root.connectedNow ? root.accentColor
                         : (root.wifiOn ? root.textSecondaryColor : root.textDisabledColor)
                }
            }

            Column {
                anchors.left: hero.right
                anchors.leftMargin: 14
                anchors.right: toggle.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Label {
                    text: "Wi-Fi"
                    color: root.textColor
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }

                Label {
                    width: parent.width
                    text: root.subtitle
                    elide: Text.ElideRight
                    color: root.connectedNow ? root.accentColor : root.textSecondaryColor
                    font.pixelSize: 11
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

        // Разделитель под шапкой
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
                cacheBuffer: 0              // не держим в памяти строки за пределами видимой области
                currentIndex: -1
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                visible: root.listReady
                // ScriptModel сравнивает списки и не пересоздаёт неизменившиеся строки
                model: ScriptModel { values: root.listReady ? root.sorted : [] }

                highlightFollowsCurrentItem: false
                highlight: Rectangle {
                    width: netList.width
                    height: 50
                    radius: 16
                    color: root.hoverFillColor
                    visible: netList.currentItem !== null
                    y: netList.currentItem ? netList.currentItem.y + netList.currentItem.groupH : 0
                    Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                // Строки появляются лесенкой и плавно меняются местами
                add: Transition {
                    id: addTransition
                    SequentialAnimation {
                        PropertyAction { property: "opacity"; value: 0 }
                        PauseAnimation { duration: Math.max(0, Math.min(addTransition.ViewTransition.index, 6)) * 35 }
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; to: 1; duration: 220 }
                            NumberAnimation { property: "x"; from: 28; to: 0; duration: 320; easing.type: Easing.OutCubic }
                        }
                    }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: 140 }
                }
                displaced: Transition {
                    NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
                    NumberAnimation { property: "opacity"; to: 1; duration: 200 }
                }
                move: displaced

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
                    readonly property int bars: net ? root.barsOf(net.signalStrength) : 0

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
                        if (net) parts.push(Math.round(net.signalStrength * 100) + "%")
                        return parts.join(" · ")
                    }

                    readonly property int panelH: 78

                    // 0 = свёрнута, 1 = раскрыта
                    property real reveal: expanded ? 1 : 0
                    Behavior on reveal { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                    width: netList.width
                    height: groupH + head.height + (panelH + 6) * reveal
                    clip: reveal > 0 && reveal < 1

                    onExpandedChanged: {
                        if (expanded) {
                            if (pskLoader.item) pskLoader.item.field.forceActiveFocus()
                        } else {
                            showPsk = false
                            if (root.expandedNet === null) focusScope.forceActiveFocus()
                        }
                    }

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
                        var field = pskLoader.item ? pskLoader.item.field : null
                        if (!net || !field) return
                        if (field.text.length < minPsk) {
                            error = "Минимум " + minPsk + " символов"
                            return
                        }
                        error = ""
                        usedPsk = true
                        root.sfx("click.wav")
                        net.connectWithPsk(field.text)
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
                            if (pskLoader.item) {
                                pskLoader.item.field.forceActiveFocus()
                                pskLoader.item.field.selectAll()
                            }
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

                    // ----- заголовок группы -----
                    Label {
                        visible: row.showGroup
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        text: row.showGroup ? row.group : ""
                        color: root.textDisabledColor
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    // ----- строка сети: один Rectangle вместо нескольких слоёв -----
                    Rectangle {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: row.groupH
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 50
                        radius: 16
                        color: row.isConnected ? root.connFillColor : "transparent"

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.activate()
                            // Только реальное движение мыши: прокрутка и клавиши не перебивают выбор
                            onPositionChanged: netList.currentIndex = row.index
                        }

                        // Деления сигнала
                        Row {
                            id: barsRow
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            height: 18

                            SequentialAnimation on opacity {
                                running: row.isBusy
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                NumberAnimation { to: 0.25; duration: 420; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1;    duration: 420; easing.type: Easing.InOutSine }
                            }

                            Bar { height: 6;  lit: row.bars > 0 }
                            Bar { height: 10; lit: row.bars > 1 }
                            Bar { height: 14; lit: row.bars > 2 }
                            Bar { height: 18; lit: row.bars > 3 }
                        }

                        Column {
                            anchors.left: barsRow.right
                            anchors.leftMargin: 14
                            anchors.right: actions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Label {
                                width: parent.width
                                text: row.net ? row.net.name : ""
                                elide: Text.ElideRight
                                color: row.isConnected ? root.accentColor : root.textColor
                                font.pixelSize: 13
                                font.weight: row.isConnected ? Font.DemiBold : Font.Medium
                            }

                            Label {
                                width: parent.width
                                text: row.subText
                                elide: Text.ElideRight
                                color: row.error !== "" ? root.errorColor : root.textSecondaryColor
                                font.pixelSize: 11
                            }
                        }

                        Row {
                            id: actions
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            // Отключить (есть только у подключённой сети)
                            Loader {
                                anchors.verticalCenter: parent.verticalCenter
                                active: row.isConnected && !row.isBusy
                                visible: active
                                sourceComponent: disconnectComp
                            }

                            // Корзина у сохранённых сетей, замок у защищённых новых
                            Icon {
                                visible: !row.isBusy && (row.isKnown || (row.secured && !row.isConnected))
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.isKnown ? "\uf1f8" : "\uf023"
                                font.pixelSize: 12
                                color: forgetMouse.containsMouse ? root.errorColor
                                     : (row.isKnown ? root.textSecondaryColor : root.textDisabledColor)

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    enabled: row.isKnown
                                    hoverEnabled: row.isKnown
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.forgetNet()
                                }
                            }
                        }
                    }

                    // Кнопка «Отключить» (создаётся только у подключённой сети)
                    Component {
                        id: disconnectComp

                        Rectangle {
                            height: 28
                            width: discText.implicitWidth + 24
                            radius: 14
                            color: discMouse.containsMouse ? root.buttonHoverColor : root.buttonFillColor

                            Label {
                                id: discText
                                anchors.centerIn: parent
                                text: "Отключить"
                                color: root.textColor
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: discMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.disconnectNet()
                            }
                        }
                    }

                    // ----- поле пароля -----
                    // Создаётся только у раскрытой строки
                    Loader {
                        id: pskLoader
                        anchors.top: head.bottom
                        anchors.topMargin: 6
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: row.panelH
                        active: row.expanded || row.reveal > 0
                        opacity: row.reveal
                        sourceComponent: pskPanel
                    }

                    Component {
                        id: pskPanel

                        Item {
                            property alias field: pskField

                            Component.onCompleted: pskField.forceActiveFocus()

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: connectBtn.left
                                anchors.rightMargin: 8
                                height: 42
                                radius: 14
                                color: "#111111"
                                border.width: 1
                                border.color: row.error !== "" ? root.errorColor
                                    : (pskField.activeFocus ? root.accentColor : root.borderColor)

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

                                    Label {
                                        anchors.fill: parent
                                        visible: pskField.text === ""
                                        text: "Пароль"
                                        color: root.textDisabledColor
                                        font.pixelSize: 14
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }

                                Icon {
                                    id: eyeBtn
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.showPsk ? "\uf070" : "\uf06e"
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
                                width: 116
                                height: 42
                                radius: 14
                                color: row.isBusy ? root.alpha(root.accentColor, 0.6) : root.accentColor

                                Label {
                                    anchors.centerIn: parent
                                    text: row.isBusy ? "…" : "Подключить"
                                    color: "#000000"
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !row.isBusy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.submit()
                                }
                            }

                            // Подсказка или ошибка под полем
                            Label {
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                text: row.error !== ""
                                    ? row.error
                                    : (root.secLabel(row.sec) + " · от " + row.minPsk + " симв.")
                                color: row.error !== "" ? root.errorColor : root.textSecondaryColor
                                font.pixelSize: 11
                            }

                            Label {
                                visible: row.isKnown
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                text: "Забыть сеть"
                                color: forgetLinkMouse.containsMouse ? root.errorColor : root.textSecondaryColor
                                font.pixelSize: 11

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
            }

            // Полоса прокрутки: простой прямоугольник
            Rectangle {
                visible: root.listReady && netList.contentHeight > netList.height
                anchors.right: parent.right
                width: 3
                radius: 1.5
                color: root.alpha(root.accentColor, 0.5)
                opacity: netList.moving ? 1 : 0.35
                Behavior on opacity { NumberAnimation { duration: 200 } }
                y: netList.visibleArea.yPosition * netList.height
                height: Math.max(20, netList.visibleArea.heightRatio * netList.height)
            }

            // Пустое состояние: создаётся только когда списка нет
            Loader {
                anchors.centerIn: parent
                active: !root.listReady || root.sorted.length === 0
                sourceComponent: emptyComp
            }
        }
    }
}
