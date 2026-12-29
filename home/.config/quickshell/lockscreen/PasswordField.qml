import QtQuick

// Строка пароля: замок, чёрные скруглённые прямоугольники, курсор и кнопка ввода
Rectangle {
    id: root

    property var lock: null
    property color accent: "#5B9BFF"
    readonly property int count: lock.password.length
    readonly property string status: lock.status
    readonly property color tint: status === "error" ? "#FF5C6C"
                                : status === "success" ? "#5BE39B"
                                : accent.hslLightness < 0.6 ? Qt.hsla(accent.hslHue, accent.hslSaturation, 0.68, 1) : accent
    readonly property color ink: "#0B0C10"

    height: 64
    radius: 32
    color: tint
    Behavior on color { ColorAnimation { duration: 220 } }

    // Мягкое свечение по Enter
    property real flash: 0
    NumberAnimation { id: flashAnim; target: root; property: "flash"; from: 1; to: 0; duration: 800; easing.type: Easing.OutCubic }
    NumberAnimation { id: nudge; target: root; property: "scale"; from: 0.98; to: 1; duration: 400; easing.type: Easing.OutCubic }
    Connections {
        target: root.lock
        function onSubmitted() { flashAnim.restart() }
        function onRefused() { nudge.restart() }
    }
    Rectangle {
        z: -1
        anchors.fill: parent
        anchors.margins: -(3 + 7 * (1 - root.flash))
        radius: height / 2
        color: "transparent"
        border.width: 2; border.color: root.tint
        opacity: root.flash * 0.7
    }

    Icon {
        x: 22
        anchors.verticalCenter: parent.verticalCenter
        name: root.status === "success" ? "unlock" : "lock"
        color: root.ink
        size: 22
    }

    Item {
        id: area
        x: 56
        width: Math.max(0, parent.width - 116)
        height: parent.height
        clip: true

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Введите пароль"
            color: "#B30B0C10"
            font.pixelSize: 15
            opacity: root.count === 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        Row {
            SequentialAnimation on opacity {
                running: root.status === "checking"; loops: Animation.Infinite; alwaysRunToEnd: true
                NumberAnimation { to: 0.5; duration: 180 }
                NumberAnimation { to: 1; duration: 180 }
            }
            // Длинный пароль уезжает влево, курсор всегда виден
            x: Math.min(0, area.width - width - 6)
            anchors.verticalCenter: parent.verticalCenter
            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Repeater {
                model: 128
                Item {
                    id: slot
                    readonly property bool on: index < root.count
                    width: on ? 19 : 0
                    height: 24
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 13
                        radius: 4
                        height: slot.on ? 18 : 0
                        opacity: slot.on ? 1 : 0
                        color: "#000000"
                        Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }
            }
            Rectangle {
                width: 2; height: 22; radius: 1
                color: root.ink
                opacity: root.count > 0 && root.status === "idle" ? 1 : 0
                SequentialAnimation on scale {
                    loops: Animation.Infinite
                    running: root.lock.menu
                    NumberAnimation { to: 0.5; duration: 500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 48; height: 48; radius: 24
        color: root.ink
        opacity: root.count > 0 ? 1 : 0.55
        scale: press.pressed ? 0.9 : 1
        Behavior on opacity { NumberAnimation { duration: 220 } }
        Behavior on scale { NumberAnimation { duration: 100 } }
        Icon { anchors.centerIn: parent; name: "enter" }
        MouseArea { id: press; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.lock.submit() }
    }
}
