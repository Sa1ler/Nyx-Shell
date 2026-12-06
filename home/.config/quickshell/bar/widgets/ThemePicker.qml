import QtQuick

Item {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property bool active: false

    signal close()

    // ===== Появление =====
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

    // ===== Цвета =====
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"

    // ===== Данные: берём из ThemeManager, без процессов =====
    // ThemeManager уже отдаёт список, отсортированный по имени файла, поэтому
    // копия и повторная сортировка не нужны
    readonly property var themesList: themeManager && themeManager.themes ? themeManager.themes : []

    property int currentIndex: 0
    property bool isFirstChange: true

    function syncCurrent() {
        if (!themeManager || !themeManager.currentTheme) return
        for (var i = 0; i < themesList.length; i++) {
            if (themesList[i].file === themeManager.currentTheme) {
                isFirstChange = true
                pathView.currentIndex = i
                currentIndex = i
                return
            }
        }
    }

    onThemesListChanged: Qt.callLater(syncCurrent)

    Component.onCompleted: {
        Qt.callLater(function() {
            root.appeared = true
            root.syncCurrent()
            focusScope.forceActiveFocus()
        })
    }

    function applyCurrent() {
        if (!themeManager || themesList.length === 0) return
        themeManager.loadTheme(themesList[currentIndex].file)
        if (soundManager) soundManager.play("out.wav")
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
            text: "Themes"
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
            model: root.themesList
            pathItemCount: 5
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

                // Объект темы приходит сразу, без поиска по списку
                readonly property var colors: modelData.colors ? modelData.colors : null
                readonly property color bgColor: colors ? colors.background : "#181818"
                readonly property color surfColor: colors ? colors.surface : "#1A1F26"
                readonly property color tAccentColor: colors ? colors.accent : "#5B9BFF"
                readonly property color tTextColor: colors ? colors.text : "#FFFFFF"
                readonly property color tTextSecColor: colors ? colors.textSecondary : "#AAAAAA"
                readonly property string themeName: modelData.name ? modelData.name : modelData.file

                scale: PathView.itemScale !== undefined ? PathView.itemScale : 0.6
                opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 0.35
                z: PathView.itemZ !== undefined ? PathView.itemZ : 0

                rotation: isHovered && !isCurrent ? (cardMouse.mouseX - width / 2) * 0.02 : 0
                Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                Rectangle {
                    id: card
                    anchors.fill: parent
                    radius: 18
                    color: delegateItem.surfColor
                    border.width: delegateItem.isCurrent ? 2 : 0
                    border.color: delegateItem.tAccentColor
                    clip: true

                    Behavior on border.width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                    Behavior on border.color { ColorAnimation { duration: 280; easing.type: Easing.OutQuint } }

                    // Масштаб = нажатие * пульсация: два независимых свойства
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

                    // ----- Превью -----
                    Rectangle {
                        id: previewArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        height: parent.height * 0.48
                        radius: 12
                        color: delegateItem.bgColor
                        clip: true

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 26
                            color: delegateItem.surfColor

                            // Три точки появляются одной анимацией на весь ряд
                            Row {
                                id: dots
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                property bool shownDots: false
                                Component.onCompleted: shownDots = true

                                opacity: shownDots ? 1 : 0
                                scale: shownDots ? 1 : 0.5
                                transformOrigin: Item.Left

                                Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
                                Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }

                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    color: delegateItem.tAccentColor
                                }
                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    color: Qt.rgba(1, 1, 1, 0.15)
                                }
                                Rectangle {
                                    width: 8; height: 8; radius: 4
                                    color: Qt.rgba(1, 1, 1, 0.15)
                                }
                            }
                        }

                        Column {
                            anchors.top: parent.top
                            anchors.topMargin: 38
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 12
                            spacing: 8

                            Rectangle {
                                width: parent.width * 0.7
                                height: 10
                                radius: 5
                                color: delegateItem.tTextColor
                                opacity: 0.9
                            }

                            Rectangle {
                                width: parent.width * 0.5
                                height: 8
                                radius: 4
                                color: delegateItem.tTextSecColor
                                opacity: 0.5
                            }

                            Rectangle {
                                id: buttonPreview
                                width: 60
                                height: 22
                                radius: 11
                                color: delegateItem.tAccentColor

                                property real pulse: 1.0
                                scale: pulse

                                SequentialAnimation {
                                    running: delegateItem.isCurrent && root.shown
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) buttonPreview.pulse = 1.0

                                    NumberAnimation { target: buttonPreview; property: "pulse"; from: 1.0; to: 1.05; duration: 1400; easing.type: Easing.InOutSine }
                                    NumberAnimation { target: buttonPreview; property: "pulse"; from: 1.05; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Button"
                                    color: "#000000"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 3
                            color: delegateItem.tAccentColor
                            opacity: 0.8
                        }
                    }

                    Text {
                        id: themeNameText
                        anchors.top: previewArea.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.topMargin: 5
                        text: delegateItem.themeName
                        color: delegateItem.tTextColor
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.family: "JetBrains Mono"

                        opacity: delegateItem.isCurrent ? 1 : 0.7
                        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    }

                    Row {
                        anchors.top: themeNameText.bottom
                        anchors.topMargin: 5
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Repeater {
                            model: delegateItem.colors
                                ? [delegateItem.bgColor, delegateItem.surfColor, delegateItem.tAccentColor, delegateItem.tTextColor]
                                : []

                            Rectangle {
                                required property color modelData

                                width: 14
                                height: 14
                                radius: 7
                                color: modelData
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.12)

                                scale: delegateItem.isHovered ? 1.1 : 1.0
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                            }
                        }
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

        // Стрелки: один компонент вместо двух копий
        component Arrow: Text {
            id: arrow

            property int dir: -1   // -1 влево, 1 вправо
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
                model: Math.min(root.themesList.length, 10)

                Rectangle {
                    required property int index
                    readonly property bool isActive: index === root.currentIndex

                    width: isActive ? 18 : 6
                    height: 6
                    radius: 3
                    color: isActive ? root.accentColor : Qt.rgba(1, 1, 1, 0.25)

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