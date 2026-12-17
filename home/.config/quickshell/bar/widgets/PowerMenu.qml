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
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    transform: Translate {
        y: root.shown ? 0 : -25
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
    }

    // ===== Цвета =====
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color textSecColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color surfaceColor: theme && theme.colors ? theme.colors.surface : "#1A1F26"

    // ===== Действия =====
    // cmd выполняется через sh -c после небольшой задержки: остров успевает
    // закрыться и отдать клавиатурный фокус (важно для hyprlock)
    readonly property var actions: [
        { name: "Lock",     hint: "hyprlock",  icon: "\uf023", tint: "#5B9BFF", cmd: "hyprlock" },
        { name: "Sleep",    hint: "suspend",   icon: "\uf186", tint: "#B58CFF", cmd: "systemctl suspend" },
        { name: "Reboot",   hint: "restart",   icon: "\uf021", tint: "#FFB454", cmd: "systemctl reboot" },
        { name: "Shutdown", hint: "power off", icon: "\uf011", tint: "#FF5C5C", cmd: "systemctl poweroff" }
    ]

    property int currentIndex: 0
    property bool isFirstChange: true

    Component.onCompleted: {
        Qt.callLater(function() {
            root.appeared = true
            focusScope.forceActiveFocus()
        })
    }

    function applyCurrent() {
        var a = actions[currentIndex]
        if (soundManager) soundManager.play("out.wav")
        Quickshell.execDetached(["sh", "-c", "sleep 0.35; exec " + a.cmd])
        close()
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
        Keys.onLeftPressed: event => { pathView.decrementCurrentIndex(); event.accepted = true }
        Keys.onRightPressed: event => { pathView.incrementCurrentIndex(); event.accepted = true }
        Keys.onReturnPressed: event => { root.applyCurrent(); event.accepted = true }

        Text {
            id: title
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 26
            text: "Power"
            color: root.textColor
            font.pixelSize: 16
            font.weight: Font.DemiBold
            font.family: "CaskaydiaCove Nerd Font"

            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            transform: Translate {
                y: root.shown ? 0 : -10
                Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
            }
        }

        PathView {
            id: pathView
            anchors.top: title.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 22
            anchors.bottomMargin: 58
            anchors.leftMargin: 80
            anchors.rightMargin: 80

            clip: true
            model: root.actions
            pathItemCount: Math.min(5, root.actions.length)
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightMoveDuration: 500
            snapMode: PathView.SnapToItem

            path: Path {
                startX: -pathView.width * 0.35
                startY: pathView.height / 2

                PathAttribute { name: "itemScale"; value: 0.6 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 0 }

                PathLine { x: pathView.width / 2; y: pathView.height / 2 }

                PathAttribute { name: "itemScale"; value: 1.0 }
                PathAttribute { name: "itemOpacity"; value: 1.0 }
                PathAttribute { name: "itemZ"; value: 10 }

                PathLine { x: pathView.width * 1.35; y: pathView.height / 2 }

                PathAttribute { name: "itemScale"; value: 0.6 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 0 }
            }

            delegate: Item {
                id: delegateItem

                required property var modelData
                required property int index

                width: pathView.width * 0.38
                height: pathView.height * 0.82

                readonly property bool isCurrent: PathView.isCurrentItem
                readonly property bool isHovered: cardMouse.containsMouse
                readonly property color tint: modelData.tint

                scale: PathView.itemScale !== undefined ? PathView.itemScale : 0.6
                opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 0.35
                z: PathView.itemZ !== undefined ? PathView.itemZ : 0

                rotation: isHovered && !isCurrent ? (cardMouse.mouseX - width / 2) * 0.02 : 0
                Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                Rectangle {
                    id: card
                    anchors.fill: parent
                    radius: 18
                    color: root.surfaceColor
                    border.width: delegateItem.isCurrent ? 2 : 0
                    border.color: delegateItem.tint
                    clip: true

                    Behavior on border.width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                    Behavior on border.color { ColorAnimation { duration: 280; easing.type: Easing.OutQuint } }

                    property real pressScale: cardMouse.pressed && delegateItem.isCurrent ? 0.98 : 1.0
                    property real pulse: 1.0
                    scale: pressScale * pulse

                    Behavior on pressScale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

                    SequentialAnimation {
                        running: delegateItem.isCurrent && root.shown
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) card.pulse = 1.0

                        NumberAnimation { target: card; property: "pulse"; from: 1.0; to: 1.015; duration: 2000; easing.type: Easing.InOutSine }
                        NumberAnimation { target: card; property: "pulse"; from: 1.015; to: 1.0; duration: 2000; easing.type: Easing.InOutSine }
                    }

                    // ----- Превью с иконкой -----
                    Rectangle {
                        id: previewArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        height: parent.height * 0.56
                        radius: 12
                        color: "#0A0A0A"
                        clip: true

                        Rectangle {
                            id: iconCircle
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) * 0.62
                            height: width
                            radius: width / 2
                            color: Qt.rgba(delegateItem.tint.r, delegateItem.tint.g, delegateItem.tint.b,
                                           delegateItem.isCurrent ? 0.22 : 0.12)
                            Behavior on color { ColorAnimation { duration: 280; easing.type: Easing.OutQuint } }

                            property real pulse: 1.0
                            scale: pulse

                            SequentialAnimation {
                                running: delegateItem.isCurrent && root.shown
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) iconCircle.pulse = 1.0

                                NumberAnimation { target: iconCircle; property: "pulse"; from: 1.0; to: 1.06; duration: 1400; easing.type: Easing.InOutSine }
                                NumberAnimation { target: iconCircle; property: "pulse"; from: 1.06; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: delegateItem.modelData.icon
                                color: delegateItem.tint
                                font.pixelSize: parent.width * 0.46
                                font.family: "CaskaydiaCove Nerd Font"
                            }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 3
                            color: delegateItem.tint
                            opacity: 0.8
                        }
                    }

                    Text {
                        id: nameText
                        anchors.top: previewArea.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.topMargin: 8
                        text: delegateItem.modelData.name
                        color: root.textColor
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.family: "JetBrains Mono"

                        opacity: delegateItem.isCurrent ? 1 : 0.7
                        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    }

                    Text {
                        anchors.top: nameText.bottom
                        anchors.topMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: delegateItem.modelData.hint
                        color: root.textSecColor
                        font.pixelSize: 10
                        font.family: "JetBrains Mono"
                        opacity: 0.7
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            if (delegateItem.isCurrent)
                                root.applyCurrent()
                            else
                                pathView.currentIndex = delegateItem.index
                        }
                    }
                }
            }

            onCurrentIndexChanged: {
                root.currentIndex = currentIndex
                if (root.isFirstChange) {
                    root.isFirstChange = false
                    return
                }
                if (root.soundManager) root.soundManager.play("click.wav")
            }
        }

        // Затемнение краёв
        Rectangle {
            anchors.left: parent.left
            anchors.top: pathView.top
            anchors.bottom: pathView.bottom
            width: 80
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#000000" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: pathView.top
            anchors.bottom: pathView.bottom
            width: 80
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: "#000000" }
            }
        }

        // Стрелки
        component Arrow: Text {
            id: arrow

            property int dir: -1
            signal clicked()

            anchors.verticalCenter: parent.verticalCenter
            color: root.textColor
            font.pixelSize: 22
            font.family: "CaskaydiaCove Nerd Font"
            opacity: mouse.containsMouse ? 1 : 0.4
            scale: mouse.pressed ? 0.9 : 1.0

            transform: Translate {
                x: mouse.containsMouse ? arrow.dir * 3 : 0
                Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            }

            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

            MouseArea {
                id: mouse
                anchors.fill: parent
                anchors.margins: -12
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: arrow.clicked()
            }
        }

        Arrow {
            anchors.left: parent.left
            anchors.leftMargin: 28
            dir: -1
            text: "\uf060"
            onClicked: pathView.decrementCurrentIndex()
        }

        Arrow {
            anchors.right: parent.right
            anchors.rightMargin: 28
            dir: 1
            text: "\uf061"
            onClicked: pathView.incrementCurrentIndex()
        }

        // Точки-индикаторы
        Row {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 26
            spacing: 8

            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            Repeater {
                model: root.actions.length

                Rectangle {
                    required property int index
                    readonly property bool isActive: index === root.currentIndex

                    width: isActive ? 18 : 6
                    height: 6
                    radius: 3
                    color: isActive ? root.actions[index].tint : Qt.rgba(1, 1, 1, 0.25)

                    Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                    Behavior on color { ColorAnimation { duration: 320; easing.type: Easing.OutQuint } }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pathView.currentIndex = parent.index
                    }
                }
            }
        }
    }
}
