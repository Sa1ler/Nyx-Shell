import QtQuick
import Quickshell
import Quickshell.Bluetooth

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    // Видимостью управляет остров: панель плавно гаснет вместе с ним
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

    // Производные цвета считаются один раз, а не в каждой строке списка
    readonly property color hoverFillColor: alpha(surfaceHoverColor, 0.7)
    readonly property color connFillColor: alpha(accentColor, 0.15)
    readonly property color buttonFillColor: alpha(textColor, 0.1)
    readonly property color buttonHoverColor: alpha(textColor, 0.18)

    // ===== Общие компоненты текста =====
    // PlainText отключает автоопределение HTML: быстрее и безопаснее для имён устройств
    component Label: Text {
        textFormat: Text.PlainText
        font.family: "Inter"
    }

    component Icon: Text {
        textFormat: Text.PlainText
        font.family: "Font Awesome 6 Free Solid"
    }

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
    onActiveChanged: if (active) rebuild()

    Component.onCompleted: {
        applyScanner()
        rebuild()
        Qt.callLater(function() { focusScope.forceActiveFocus() })
    }

    Component.onDestruction: {
        try {
            if (root.adapter) root.adapter.discovering = false
        } catch (e) {}
    }

    readonly property bool searching: listReady && sorted.length === 0
    readonly property bool connectedNow: listReady && activeDev !== null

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
        // Пока панель закрыта, список не трогаем
        if (!root.active) return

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
        interval: 300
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
                font.family: root.emptyFont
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
                    text: "\uf293"
                    font.family: "Font Awesome 6 Brands"
                    font.pixelSize: 18
                    color: root.connectedNow ? root.accentColor
                         : (root.btOn ? root.textSecondaryColor : root.textDisabledColor)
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
                    text: "Bluetooth"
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
                cacheBuffer: 0              // не держим в памяти строки за пределами видимой области
                currentIndex: -1
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                visible: root.listReady
                model: ScriptModel { values: root.listReady ? root.sorted : [] }

                highlightFollowsCurrentItem: false
                highlight: Rectangle {
                    width: devList.width
                    height: 50
                    radius: 16
                    color: root.hoverFillColor
                    visible: devList.currentItem !== null
                    y: devList.currentItem ? devList.currentItem.y + devList.currentItem.groupH : 0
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

                    readonly property var dev: modelData
                    readonly property bool isConnected: dev ? dev.connected : false
                    readonly property bool isPaired: dev ? dev.paired : false
                    readonly property bool isPairing: dev ? dev.pairing : false
                    readonly property bool isBusy: dev
                        ? (isPairing
                           || dev.state === BluetoothDeviceState.Connecting
                           || dev.state === BluetoothDeviceState.Disconnecting)
                        : false
                    readonly property bool hasBattery: dev ? dev.batteryAvailable : false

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
                        if (hasBattery) parts.push(Math.round(dev.battery * 100) + "%")
                        return parts.length > 0 ? parts.join(" · ") : "Нажмите, чтобы подключить"
                    }

                    width: devList.width
                    height: groupH + head.height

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
                            root.sfx("connect.wav")
                        } else {
                            root.sfx("disconnect.wav")
                        }
                    }

                    // Кнопка «Отключить» (создаётся только у подключённого устройства)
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
                                onClicked: row.disconnectDev()
                            }
                        }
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

                    // ----- строка устройства: один Rectangle вместо нескольких слоёв -----
                    Rectangle {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: row.groupH
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 50
                        radius: 16
                        color: row.isConnected ? root.connFillColor : "transparent"
                        Behavior on color { ColorAnimation { duration: 220 } }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.activate()
                            // Только реальное движение мыши: прокрутка и клавиши не перебивают выбор
                            onPositionChanged: devList.currentIndex = row.index
                        }

                        // Иконка типа устройства
                        Icon {
                            id: devIcon
                            SequentialAnimation on opacity {
                                running: row.isBusy && root.active
                                loops: Animation.Infinite
                                alwaysRunToEnd: true
                                NumberAnimation { to: 0.25; duration: 420; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1;    duration: 420; easing.type: Easing.InOutSine }
                            }
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            horizontalAlignment: Text.AlignHCenter
                            text: root.iconOf(row.dev)
                            font.family: text === "\uf293" ? "Font Awesome 6 Brands" : "Font Awesome 6 Free Solid"
                            font.pixelSize: 15
                            color: row.isConnected ? root.accentColor : root.textSecondaryColor
                        }

                        Column {
                            anchors.left: devIcon.right
                            anchors.leftMargin: 12
                            anchors.right: actions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Label {
                                width: parent.width
                                text: row.dev ? row.dev.name : ""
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

                            // Отключить (есть только у подключённого устройства)
                            Loader {
                                anchors.verticalCenter: parent.verticalCenter
                                active: row.isConnected && !row.isBusy
                                visible: active
                                sourceComponent: disconnectComp
                            }

                            // Забыть устройство
                            Icon {
                                visible: row.isPaired && !row.isBusy
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf1f8"
                                font.pixelSize: 12
                                color: forgetMouse.containsMouse ? root.errorColor : root.textSecondaryColor

                                MouseArea {
                                    id: forgetMouse
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: row.forgetDev()
                                }
                            }
                        }
                    }
                }
            }

            // Полоса прокрутки: простой прямоугольник
            Rectangle {
                visible: root.listReady && devList.contentHeight > devList.height
                anchors.right: parent.right
                width: 3
                radius: 1.5
                color: root.alpha(root.accentColor, 0.5)
                opacity: devList.moving ? 1 : 0.35
                Behavior on opacity { NumberAnimation { duration: 200 } }
                y: devList.visibleArea.yPosition * devList.height
                height: Math.max(20, devList.visibleArea.heightRatio * devList.height)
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
