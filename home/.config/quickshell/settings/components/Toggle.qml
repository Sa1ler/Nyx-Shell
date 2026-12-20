import QtQuick

// Переключатель. Использование: Toggle { ui: page.ui; checked: ...; onToggled: ... }
Rectangle {
    id: tg

    property var ui: null            // Panel (цвета темы)
    property bool checked: false
    signal toggled()

    readonly property color cAccent: tg.ui ? tg.ui.cAccent : "#5B9BFF"
    readonly property color cHover: tg.ui ? tg.ui.cHover : "#252C36"
    readonly property color cBorder: tg.ui ? tg.ui.cBorder : "#2A323D"
    readonly property color cBg: tg.ui ? tg.ui.cBg : "#0E1217"
    readonly property color cText2: tg.ui ? tg.ui.cText2 : "#9AA9B9"

    width: 38
    height: 22
    radius: 11
    color: tg.checked ? tg.cAccent : tg.cHover
    border.width: 1
    border.color: tg.checked ? tg.cAccent : tg.cBorder
    Behavior on color { ColorAnimation { duration: 160 } }

    Rectangle {
        width: 16
        height: 16
        radius: 8
        y: 3
        x: tg.checked ? parent.width - width - 3 : 3
        color: tg.checked ? tg.cBg : tg.cText2
        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tg.toggled()
    }
}
