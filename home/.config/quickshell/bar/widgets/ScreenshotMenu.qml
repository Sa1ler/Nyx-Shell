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

    Component.onCompleted: Qt.callLater(function() { root.appeared = true })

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

    // ===== Кнопка: один компонент вместо двух копий =====
    component ShotButton: Rectangle {
        id: btn

        property string icon: ""
        signal triggered()

        readonly property bool hovered: mouse.containsMouse

        width: 56
        height: 56
        radius: 14
        color: hovered ? "#1A1A1A" : "#111111"
        border.width: hovered ? 2 : 1
        border.color: hovered ? root.accentColor : root.borderColor
        scale: mouse.pressed ? 0.95 : (hovered ? 1.08 : 1.0)

        Behavior on color        { ColorAnimation  { duration: 200; easing.type: Easing.OutQuint } }
        Behavior on border.color { ColorAnimation  { duration: 200; easing.type: Easing.OutQuint } }
        Behavior on border.width { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
        Behavior on scale        { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }

        // Свечение при hover
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 17
            color: "transparent"
            border.width: 2
            border.color: root.accentColor
            opacity: btn.hovered ? 0.35 : 0
            visible: opacity > 0.001
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        }

        Text {
            anchors.centerIn: parent
            text: btn.icon
            font.family: "Font Awesome 6 Free Solid"
            font.pixelSize: 24
            font.weight: Font.Black
            color: btn.hovered ? root.accentColor : root.textColor
            scale: btn.hovered ? 1.15 : 1.0

            Behavior on color { ColorAnimation  { duration: 200; easing.type: Easing.OutQuint } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.triggered()
        }
    }

    // ===== ЧЁРНЫЙ ФОН с закрытием по клику =====
    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "#000000"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // ===== Кнопки =====
    Row {
        anchors.centerIn: parent
        spacing: 16

        ShotButton {
            icon: "\uf030"   // fa-camera
            onTriggered: root.takeFullScreenshot()
        }

        ShotButton {
            icon: "\uf125"   // fa-crop
            onTriggered: root.takeRegionScreenshot()
        }
    }
}