import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    signal close()

    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"
    readonly property color borderColor: colors ? colors.border : "#2A2A2A"

    // ===== Появление / исчезновение =====
    // Loader создаёт виджет уже активным, поэтому включаем на следующем кадре,
    // чтобы анимация входа отыгралась
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }

    // При anchors.fill свойство y игнорируется, поэтому сдвиг через transform
    transform: Translate {
        y: root.shown ? 0 : -15
        Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
    }

    Component.onCompleted: Qt.callLater(function() {
        root.appeared = true
        root.forceActiveFocus()
    })
    onActiveChanged: if (active) { current = 0; forceActiveFocus() }

    // ===== Выбор и клавиатура =====
    // Общий для мыши и клавиатуры: подсветка всегда только одна
    property int current: 0
    // В низком контейнере подписи скрываются, остаются значки
    readonly property bool compact: height < 120

    implicitWidth: 380
    implicitHeight: 172
    focus: true

    function activate(index) {
        if (index === 0) takeFullScreenshot()
        else takeRegionScreenshot()
    }

    Keys.onPressed: function(event) {
        if (!root.active) return
        switch (event.key) {
        case Qt.Key_Left:    root.current = 0; break
        case Qt.Key_Right:   root.current = 1; break
        case Qt.Key_Tab:
        case Qt.Key_Backtab: root.current = 1 - root.current; break
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:   root.activate(root.current); break
        case Qt.Key_1:       root.activate(0); break
        case Qt.Key_2:       root.activate(1); break
        case Qt.Key_Escape:  root.close(); break
        default: return
        }
        event.accepted = true
    }

    // ===== Скриншоты =====
    // Задержка внутри процесса: он не зависит от жизни виджета.
    // Меню успевает свернуться, затем снимок уходит в буфер обмена.
    function takeFullScreenshot() {
        if (soundManager) soundManager.play("quick_click.wav")
        close()
        Quickshell.execDetached(["sh", "-c",
            "sleep 0.6; grim - | wl-copy && notify-send -h string:category:screenshot 'Скриншот' 'Сохранён в буфер обмена'"])
    }

    function takeRegionScreenshot() {
        if (soundManager) soundManager.play("quick_click.wav")
        close()
        // Если выбор области отменён (Esc), grim не запускается
        Quickshell.execDetached(["sh", "-c",
            "sleep 0.4; g=$(slurp) || exit 0; grim -g \"$g\" - | wl-copy && notify-send -h string:category:screenshot 'Скриншот области' 'Скриншот области скопирован в буфер обмена'"])
    }

    function tone(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ===== Миниатюрный рабочий стол =====
    component MiniDesktop: Rectangle {
        id: desk
        radius: 6
        color: Qt.tint("#101014", root.tone(root.accentColor, 0.22))

        // Панель сверху
        Rectangle {
            x: desk.width * 0.05; y: desk.height * 0.06
            width: desk.width * 0.9; height: desk.height * 0.08
            radius: height / 2
            color: root.tone(root.textColor, 0.22)
        }

        // Большое окно слева
        Rectangle {
            x: desk.width * 0.05; y: desk.height * 0.2
            width: desk.width * 0.52; height: desk.height * 0.73
            radius: 4
            color: root.tone(root.textColor, 0.14)
            border.width: 1
            border.color: root.tone(root.accentColor, 0.9)

            Column {
                x: parent.width * 0.1; y: parent.height * 0.14
                spacing: parent.height * 0.09
                Repeater {
                    model: [0.7, 0.5, 0.6, 0.35]
                    Rectangle {
                        required property real modelData
                        width: desk.width * 0.52 * modelData
                        height: 3
                        radius: 1.5
                        color: root.tone(root.textColor, 0.45)
                    }
                }
            }
        }

        // Два окна справа
        Repeater {
            model: [0.2, 0.585]
            Rectangle {
                required property real modelData
                x: desk.width * 0.6; y: desk.height * modelData
                width: desk.width * 0.35; height: desk.height * 0.345
                radius: 4
                color: root.tone(root.textColor, 0.1)
            }
        }
    }

    // ===== Превью «весь экран»: рамка видоискателя и вспышка =====
    component FullPreview: Item {
        id: full
        property bool selected: false

        // 0..1: насколько уголки подошли к экрану
        property real lock: selected ? 1 : 0
        Behavior on lock { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

        onSelectedChanged: if (selected) shutter.restart(); else { shutter.stop(); flash.opacity = 0 }

        MiniDesktop { anchors.fill: parent }

        Rectangle {
            id: flash
            anchors.fill: parent
            radius: 6
            color: "#FFFFFF"
            opacity: 0
        }

        SequentialAnimation {
            id: shutter
            PauseAnimation  { duration: 220 }
            NumberAnimation { target: flash; property: "opacity"; to: 0.4; duration: 60 }
            NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 320; easing.type: Easing.OutQuad }
        }

        // Четыре уголка
        Repeater {
            model: 4
            Item {
                id: corner
                required property int index
                readonly property bool atRight: index % 2 === 1
                readonly property bool atBottom: index > 1
                readonly property real out: 4 + (1 - full.lock) * 5

                width: 12; height: 12
                x: atRight ? full.width - width + out : -out
                y: atBottom ? full.height - height + out : -out
                opacity: Math.min(1, full.lock)

                Rectangle {
                    y: corner.atBottom ? parent.height - height : 0
                    width: parent.width; height: 2; radius: 1
                    color: root.accentColor
                }
                Rectangle {
                    x: corner.atRight ? parent.width - width : 0
                    width: 2; height: parent.height; radius: 1
                    color: root.accentColor
                }
            }
        }
    }

    // ===== Превью «область»: выделение растягивается, как в slurp =====
    component RegionPreview: Item {
        id: region
        property bool selected: false
        property real progress: 1

        onSelectedChanged: if (selected) drag.restart(); else { drag.stop(); progress = 1 }

        NumberAnimation {
            id: drag
            target: region; property: "progress"
            from: 0; to: 1
            duration: 700
            easing.type: Easing.InOutCubic
        }

        // Всё вне выделения затемнено
        MiniDesktop { anchors.fill: parent; opacity: 0.3 }

        // Яркая копия стола, обрезанная по выделению
        Item {
            id: cut
            x: region.width * 0.2
            y: region.height * 0.24
            width: region.width * 0.6 * region.progress
            height: region.height * 0.58 * region.progress
            clip: true

            MiniDesktop {
                x: -cut.x; y: -cut.y
                width: region.width; height: region.height
            }
        }

        Rectangle {
            x: cut.x; y: cut.y
            width: cut.width; height: cut.height
            color: "transparent"
            border.width: 1.5
            border.color: region.selected ? root.accentColor : root.tone(root.textColor, 0.6)
        }

        // Перекрестие курсора в углу выделения
        Item {
            x: cut.x + cut.width
            y: cut.y + cut.height
            visible: region.selected
            Rectangle { x: -7; y: -0.75; width: 14; height: 1.5; color: root.textColor }
            Rectangle { x: -0.75; y: -7; width: 1.5; height: 14; color: root.textColor }
        }
    }

    // ===== Карточка действия =====
    component ShotCard: Rectangle {
        id: card

        property int index: 0
        property string label: ""
        property bool isRegion: false
        readonly property bool selected: root.current === index

        radius: 14
        color: root.tone(selected ? root.accentColor : root.textColor, selected ? 0.12 : 0.04)
        border.width: 1
        border.color: selected ? root.tone(root.accentColor, 0.6) : "transparent"
        scale: mouse.pressed ? 0.97 : 1

        Behavior on color        { ColorAnimation { duration: 180 } }
        Behavior on border.color { ColorAnimation { duration: 180 } }
        Behavior on scale        { NumberAnimation { duration: 120; easing.type: Easing.OutQuint } }

        // Место под превью: всё, что выше подписи
        Item {
            id: stage
            anchors.fill: parent
            anchors.margins: 12
            anchors.bottomMargin: root.compact ? 12 : 40

            // Пропорции экрана 16:10 при любом размере карточки
            readonly property real fit: Math.max(0, Math.min(width, height * 1.6))

            Loader {
                anchors.centerIn: parent
                width: stage.fit
                height: stage.fit / 1.6
                opacity: card.selected ? 1 : 0.6
                sourceComponent: card.isRegion ? regionView : fullView
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }
        }

        Component { id: fullView;   FullPreview   { selected: card.selected } }
        Component { id: regionView; RegionPreview { selected: card.selected } }

        // Подпись и клавиша
        Item {
            visible: !root.compact
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
            height: 20

            Text {
                anchors { left: parent.left; right: key.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                text: card.label
                elide: Text.ElideRight
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.textColor
                opacity: card.selected ? 1 : 0.65
            }

            Rectangle {
                id: key
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 20; height: 20; radius: 5
                color: "transparent"
                border.width: 1
                border.color: root.tone(card.selected ? root.accentColor : root.textColor, 0.4)

                Text {
                    anchors.centerIn: parent
                    text: card.index + 1
                    font.pixelSize: 11
                    color: card.selected ? root.accentColor : root.textColor
                }
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.current = card.index
            onClicked: root.activate(card.index)
        }
    }

    // ===== Фон с закрытием по клику =====
    Rectangle {
        anchors.fill: parent
        radius: 22
        color: "#000000"
        border.width: 1
        border.color: root.borderColor

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Row {
        id: cards
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        ShotCard {
            index: 0
            label: "Весь экран"
            width: (cards.width - cards.spacing) / 2
            height: cards.height
        }

        ShotCard {
            index: 1
            label: "Область"
            isRegion: true
            width: (cards.width - cards.spacing) / 2
            height: cards.height
        }
    }
}
