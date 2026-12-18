import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    // ===== Появление =====
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.94
    Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    // ===== Цвета =====
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color textSecColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"

    // ===== Действия =====
    // cmd запускается через sh -c с задержкой: остров успевает закрыться
    // и отдать клавиатурный фокус (важно для hyprlock)
    readonly property var actions: [
        { name: "Shutdown", icon: "\uf011", tint: "#FF5C5C", cmd: "systemctl poweroff" },
        { name: "Reboot",   icon: "\uf021", tint: "#FFB454", cmd: "systemctl reboot" },
        { name: "Sleep",    icon: "\uf186", tint: "#B58CFF", cmd: "systemctl suspend" },
        { name: "Lock",     icon: "\uf023", tint: "#5B9BFF", cmd: "hyprlock" }
        
    ]

    property int currentIndex: 0
    readonly property color currentTint: actions[currentIndex].tint

    function select(i) {
        if (i === currentIndex) return
        currentIndex = i
        if (soundManager) soundManager.play("click.wav")
    }

    function step(delta) {
        select((currentIndex + delta + actions.length) % actions.length)
    }

    function applyCurrent() {
        var a = actions[currentIndex]
        if (soundManager) soundManager.play("out.wav")
        Quickshell.execDetached(["sh", "-c", "sleep 0.35; exec " + a.cmd])
        close()
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            root.appeared = true
            focusScope.forceActiveFocus()
        })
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

    FocusScope {
        id: focusScope
        anchors.fill: parent

        Keys.onEscapePressed: event => { root.close(); event.accepted = true }
        Keys.onLeftPressed: event => { root.step(-1); event.accepted = true }
        Keys.onRightPressed: event => { root.step(1); event.accepted = true }
        Keys.onTabPressed: event => { root.step(1); event.accepted = true }
        Keys.onReturnPressed: event => { root.applyCurrent(); event.accepted = true }
        Keys.onEnterPressed: event => { root.applyCurrent(); event.accepted = true }

        // ===== Ряд плиток =====
        Row {
            id: tiles
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: label.top
            anchors.topMargin: 22
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            anchors.bottomMargin: 10
            spacing: 12

            Repeater {
                model: root.actions

                delegate: Item {
                    id: tile

                    required property var modelData
                    required property int index

                    readonly property bool isCurrent: index === root.currentIndex
                    readonly property color tint: modelData.tint

                    width: (tiles.width - tiles.spacing * (root.actions.length - 1)) / root.actions.length
                    height: tiles.height

                    // Каскадное появление: каждая плитка чуть позже предыдущей
                    property bool entered: false
                    Timer {
                        interval: 70 * tile.index
                        running: root.shown
                        onTriggered: tile.entered = true
                    }
                    Connections {
                        target: root
                        function onShownChanged() { if (!root.shown) tile.entered = false }
                    }

                    opacity: entered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }

                    transform: Translate {
                        y: tile.entered ? 0 : 14
                        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
                    }

                    // Выбранная плитка чуть растёт, при нажатии сжимается
                    scale: mouse.pressed ? 0.95 : (isCurrent ? 1.05 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }

                    // ----- Тело плитки -----
                    Rectangle {
                        id: body
                        anchors.fill: parent
                        radius: 18
                        clip: true

                        color: Qt.rgba(1, 1, 1, tile.isCurrent ? 0.0 : (mouse.containsMouse ? 0.07 : 0.04))
                        border.width: 1
                        border.color: tile.isCurrent
                            ? Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, 0.55)
                            : Qt.rgba(1, 1, 1, 0.06)

                        Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        Behavior on border.color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }

                        // Цветное свечение выбранной плитки: градиент сверху вниз
                        Rectangle {
                            anchors.fill: parent
                            radius: body.radius
                            opacity: tile.isCurrent ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }

                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, 0.04) }
                                GradientStop { position: 1.0; color: Qt.rgba(tile.tint.r, tile.tint.g, tile.tint.b, 0.26) }
                            }
                        }

                        // Яркая линия снизу: «выросла» из центра
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 3
                            radius: 1.5
                            color: tile.tint
                            width: tile.isCurrent ? parent.width * 0.5 : 0
                            opacity: tile.isCurrent ? 1 : 0
                            Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                        }

                        // ----- Иконка -----
                        Text {
                            id: icon
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: tile.isCurrent ? -2 : 0
                            text: tile.modelData.icon
                            font.family: "CaskaydiaCove Nerd Font"
                            font.pixelSize: Math.min(tile.width, tile.height) * 0.40
                            color: tile.isCurrent ? tile.tint : root.textSecColor
                            opacity: tile.isCurrent ? 1 : 0.6

                            Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }

                            // Лёгкое «дыхание» иконки выбранной плитки
                            property real pulse: 1.0
                            scale: pulse

                            SequentialAnimation {
                                running: tile.isCurrent && root.shown
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) icon.pulse = 1.0

                                NumberAnimation { target: icon; property: "pulse"; from: 1.0; to: 1.08; duration: 1300; easing.type: Easing.InOutSine }
                                NumberAnimation { target: icon; property: "pulse"; from: 1.08; to: 1.0; duration: 1300; easing.type: Easing.InOutSine }
                            }
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onEntered: root.select(tile.index)
                        onClicked: {
                            root.select(tile.index)
                            root.applyCurrent()
                        }
                    }
                }
            }
        }

        // ===== Название выбранного действия =====
        Text {
            id: label
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 18

            text: root.actions[root.currentIndex].name
            color: root.currentTint
            font.family: "JetBrains Mono"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            font.letterSpacing: 1.5

            opacity: root.shown ? 1 : 0
            Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
        }
    }
}
