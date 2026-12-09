import QtQuick
import Quickshell
import Quickshell.Bluetooth

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    // ===== Появление / исчезновение =====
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

    // ===== Цвета =====
    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    readonly property color textSecondaryColor: colors ? colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: colors ? colors.textDisabled : "#666666"
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"
    readonly property color borderColor: colors ? colors.border : "#333333"
    readonly property color surfaceHoverColor: colors ? colors.surfaceHover : "#1A1A1A"
    readonly property color errorColor: "#FF5C5C"

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ===== Адаптер и состояние =====
    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property bool btOn: adapter ? adapter.enabled : false
    readonly property bool hwBlocked: adapter ? adapter.state === BluetoothAdapterState.Blocked : false
    readonly property bool listReady: adapter !== null && btOn && !hwBlocked

    readonly property var activeDev: {
        var devs = sorted
        for (var i = 0; i < devs.length; i++)
            if (devs[i].connected) return devs[i]
        return null
    }

    // Поиск устройств идёт только пока панель открыта
    readonly property bool scanning: active && listReady

    function applyScanner() {
        if (adapter && adapter.discovering !== scanning)
            adapter.discovering = scanning
    }

    onScanningChanged: applyScanner()
    onAdapterChanged: { applyScanner(); rebuildTimer.restart() }
    onActiveDevChanged: rebuildTimer.restart()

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
            if (root.adapter) root.adapter.discovering = false
        } catch (e) {}
    }

    // ===== Единые «часы» для круговых волн =====
    property real pulse: 0
    readonly property bool searching: listReady && sorted.length === 0
    readonly property bool connectedNow: listReady && activeDev !== null
    readonly property bool animatePulse: shown && (connectedNow || searching)

    NumberAnimation on pulse {
        from: 0
        to: 1
        duration: 2600
        loops: Animation.Infinite
        running: root.animatePulse
    }

    // ===== Список устройств =====
    // Порядок: подключённые, сохранённые (paired), затем по имени
    property var sorted: []

    function sameList(a, b) {
        if (a.length !== b.length) return false
        for (var i = 0; i < a.length; i++)
            if (a[i] !== b[i]) return false
        return true
    }

    function rebuild() {
        var src = root.adapter ? Bluetooth.devices.values : []
        var arr = []
        for (var i = 0; i < src.length; i++) {
            var d = src[i]
            if (d && d.name && d.name.length > 0) arr.push(d)
        }
        arr.sort(function (a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0)
        })
        if (!root.sameList(arr, root.sorted)) root.sorted = arr
    }

    Connections {
        target: Bluetooth.devices
        function onValuesChanged() { rebuildTimer.restart() }
    }

    Timer {
        id: rebuildTimer
        interval: 250
        onTriggered: root.rebuild()
    }

    // ===== Вспомогательное =====
    function sfx(name) { if (soundManager) soundManager.play(name) }

    function groupOf(d) {
        if (!d) return ""
        if (d.connected) return "Подключено"
        return d.paired ? "Сохранённые" : "Доступные устройства"
    }

    // Иконка по типу устройства (поле icon приходит из BlueZ)
    function iconOf(d) {
        var i = d && d.icon ? d.icon : ""
        if (i.indexOf("headphone") >= 0 || i.indexOf("headset") >= 0) return "\uf025"
        if (i.indexOf("keyboard") >= 0) return "\uf11c"
        if (i.indexOf("mouse") >= 0) return "\uf8cc"
        if (i.indexOf("phone") >= 0) return "\uf3cd"
        if (i.indexOf("gaming") >= 0) return "\uf11b"
        if (i.indexOf("audio") >= 0) return "\uf028"
        if (i.indexOf("computer") >= 0) return "\uf109"
        return "\uf293"
    }

    readonly property string subtitle: {
        if (!adapter) return "Адаптер не найден"
        if (hwBlocked) return "Заблокировано (rfkill)"
        if (!btOn) return "Выключено"
        if (activeDev) return activeDev.name
        return "Не подключено"
    }

    readonly property string emptyTitle: !adapter ? "Нет Bluetooth адаптера"
        : (hwBlocked ? "Bluetooth заблокирован" : (!btOn ? "Bluetooth выключен" : "Поиск устройств"))
    readonly property string emptySub: !adapter ? "BlueZ не видит устройство"
        : (hwBlocked ? "Снимите блокировку (rfkill)" : (!btOn ? "Включите переключателем сверху" : "Подождите пару секунд"))
    readonly property string emptyIcon: !adapter ? "\uf071" : (hwBlocked ? "\uf05e" : "\uf293")
    readonly property string emptyFont: (!adapter || hwBlocked) ? "Font Awesome 6 Free Solid" : "Font Awesome 6 Brands"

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
            onClicked: root.close()
        }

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
            root.close()
            event.accepted = true
        }

        Keys.onDownPressed: event => {
            if (devList.count > 0) {
                devList.currentIndex = Math.min(devList.count - 1, devList.currentIndex + 1)
                devList.positionViewAtIndex(devList.currentIndex, ListView.Contain)
                root.sfx("click.wav")
            }
            event.accepted = true
        }
        Keys.onUpPressed: event => {
            if (devList.count > 0) {
                devList.currentIndex = Math.max(0, devList.currentIndex - 1)
                devList.positionViewAtIndex(devList.currentIndex, ListView.Contain)
                root.sfx("click.wav")
            }
            event.accepted = true
        }
        Keys.onReturnPressed: event => {
            if (devList.currentItem) devList.currentItem.activate()
            event.accepted = true
        }
        Keys.onDeletePressed: event => {
            if (devList.currentItem) devList.currentItem.forgetDev()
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
                        text: "\uf293"
                        font.family: "Font Awesome 6 Brands"
                        font.pixelSize: 19
                        color: root.connectedNow ? root.accentColor : root.textSecondaryColor
                        opacity: root.btOn ? 1 : 0.5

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
                    text: "Bluetooth"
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
                checked: root.btOn
                allowed: !root.hwBlocked && root.adapter !== null
                onToggled: {
                    root.sfx("switch.wav")
                    root.adapter.enabled = !root.adapter.enabled
                }
            }
        }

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
                id: devList
                anchors.fill: parent
                anchors.rightMargin: 6
                clip: true
                spacing: 2
                currentIndex: -1
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                visible: root.listReady
                model: ScriptModel { values: root.sorted }

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index

                    readonly property var dev: modelData
                    readonly property bool isConnected: dev ? dev.connected : false
                    readonly property bool isPaired: dev ? dev.paired : false
                    readonly property bool isPairing: dev ? dev.pairing : false
                    readonly property bool isBusy: dev
                        ? (isPairing
                           || dev.state === BluetoothDeviceState.Connecting
                           || dev.state === BluetoothDeviceState.Disconnecting)
                        : false
                    readonly property bool isCurrent: ListView.isCurrentItem
                    readonly property bool hasBattery: dev ? dev.batteryAvailable : false
                    readonly property int batteryPct: dev ? Math.round(dev.battery * 100) : 0

                    readonly property string group: root.groupOf(dev)
                    readonly property bool showGroup: index === 0 || root.groupOf(root.sorted[index - 1]) !== group
                    readonly property int groupH: showGroup ? 24 : 0

                    property string error: ""
                    property bool wasBusy: false
                    property bool pendingConnect: false   // после успешного pair сразу подключаемся

                    readonly property string subText: {
                        if (error !== "") return error
                        if (isPairing) return "Сопряжение…"
                        if (isBusy) return isConnected ? "Отключение…" : "Подключение…"
                        var parts = []
                        if (isConnected) parts.push("Подключено")
                        else if (isPaired) parts.push("Сохранено")
                        if (hasBattery) parts.push(batteryPct + "%")
                        return parts.length > 0 ? parts.join(" · ") : "Нажмите, чтобы подключить"
                    }

                    width: devList.width
                    height: groupH + head.height
                    clip: true

                    // Появление строки каскадом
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
                        if (!dev || isBusy || isConnected) return
                        root.sfx("click.wav")
                        error = ""
                        if (isPaired) {
                            dev.connect()
                        } else {
                            pendingConnect = true
                            dev.pair()
                        }
                    }

                    function disconnectDev() {
                        if (!dev) return
                        root.sfx("click.wav")
                        dev.disconnect()
                    }

                    function forgetDev() {
                        if (!dev) return
                        root.sfx("click.wav")
                        error = ""
                        pendingConnect = false
                        dev.forget()
                    }

                    function fail(text) {
                        pendingConnect = false
                        error = text
                        shakeAnim.restart()
                    }

                    // Нет сигнала ошибки у устройства: считаем неудачей
                    // переход busy -> не busy без подключения
                    onIsBusyChanged: {
                        if (isBusy) { wasBusy = true; return }
                        if (wasBusy && !isConnected && !pendingConnect)
                            fail(isPaired ? "Не удалось подключиться" : "Не удалось выполнить сопряжение")
                        wasBusy = false
                    }

                    onIsPairedChanged: {
                        if (isPaired && pendingConnect && dev) {
                            pendingConnect = false
                            dev.trusted = true
                            dev.connect()
                        } else if (!isPaired && pendingConnect && !isBusy) {
                            fail("Не удалось выполнить сопряжение")
                        }
                    }

                    onIsConnectedChanged: {
                        rebuildTimer.restart()
                        if (isConnected) {
                            error = ""
                            flashAnim.restart()
                            root.sfx("connect.wav")
                        } else {
                            root.sfx("disconnect.wav")
                        }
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

                    // ----- строка устройства -----
                    Rectangle {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: row.groupH
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 50
                        radius: 14
                        color: "transparent"

                        transform: Translate { id: shakeT }

                        SequentialAnimation {
                            id: shakeAnim
                            NumberAnimation { target: shakeT; property: "x"; to: -7; duration: 50 }
                            NumberAnimation { target: shakeT; property: "x"; to: 6; duration: 70 }
                            NumberAnimation { target: shakeT; property: "x"; to: -4; duration: 60 }
                            NumberAnimation { target: shakeT; property: "x"; to: 2; duration: 50 }
                            NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: root.alpha(root.surfaceHoverColor, 0.7)
                            opacity: row.isCurrent && !row.isConnected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                        }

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
                            onPositionChanged: devList.currentIndex = row.index
                        }

                        // Иконка типа устройства
                        Item {
                            id: devIcon
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            width: 28
                            height: 28

                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: row.isConnected ? root.alpha(root.accentColor, 0.2) : "#111111"
                                border.width: 1
                                border.color: row.isConnected ? root.alpha(root.accentColor, 0.6) : root.borderColor

                                Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                                Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: root.iconOf(row.dev)
                                font.family: text === "\uf293" ? "Font Awesome 6 Brands" : "Font Awesome 6 Free Solid"
                                font.pixelSize: 12
                                color: row.isConnected ? root.accentColor : root.textSecondaryColor

                                Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            }
                        }

                        Column {
                            anchors.left: devIcon.right
                            anchors.leftMargin: 12
                            anchors.right: actions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: row.dev ? row.dev.name : ""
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
                                    onClicked: row.disconnectDev()
                                }
                            }

                            // Забыть устройство
                            Rectangle {
                                visible: row.isPaired && !row.isBusy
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
                                    onClicked: row.forgetDev()
                                }
                            }
                        }

                        // Бегущая полоска внизу строки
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
                }
            }

            // Затемнение краёв списка
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.rightMargin: 6
                height: 14
                z: 2
                opacity: root.listReady && devList.contentY > 2 ? 1 : 0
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
                opacity: root.listReady && (devList.contentHeight - devList.contentY - devList.height) > 2 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: "#000000" }
                }
            }

            Rectangle {
                visible: root.listReady && devList.contentHeight > devList.height
                anchors.right: parent.right
                width: 3
                radius: 1.5
                color: root.alpha(root.accentColor, 0.5)
                y: devList.visibleArea.yPosition * devList.height
                height: Math.max(20, devList.visibleArea.heightRatio * devList.height)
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
                            font.family: root.emptyFont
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