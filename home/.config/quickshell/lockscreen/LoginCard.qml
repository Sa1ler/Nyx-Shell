import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower

// Вход без панели: аватар в кольце из делений, под ним имя и строка пароля
Item {
    id: card

    property var lock: null
    property color accent: "#5B9BFF"
    property bool open: false
    property real u: 1

    property real p: open ? 1 : 0
    Behavior on p {
        NumberAnimation {
            duration: card.open ? 1000 : 750
            easing.type: card.open ? Easing.Linear : Easing.InOutSine
        }
    }
    function stage(a, len) { return Math.max(0, Math.min(1, (p - a) / len)) }
    function out(t) { return 1 - Math.pow(1 - t, 3) }
    function back(t) { var q = t - 1; return 1 + q * q * (1.8 * q + 0.8) }

    readonly property color tint: lock.status === "error" ? "#FF5C6C"
                                : lock.status === "success" ? "#5BE39B" : accent

    width: 460
    height: 580

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!battery && battery.isLaptopBattery
    // При уходе всё меню мягко сжимается и тает
    scale: u * (0.9 + 0.1 * out(p))
    opacity: Math.min(1, p * 2.5)
    visible: p > 0

    MouseArea { anchors.fill: parent; onClicked: card.lock.openMenu() }

    Item {
        id: orbit
        width: 250; height: 250
        anchors.horizontalCenter: parent.horizontalCenter

        // Деления разлетаются веером и загораются по мере ввода
        Item {
            anchors.fill: parent
            rotation: -(1 - card.out(card.p)) * 120
            Repeater {
                model: 48
                Item {
                    anchors.fill: parent
                    rotation: index * 7.5
                    readonly property bool lit: card.lock.status === "checking" || card.lock.status === "success" || card.lock.status === "error"
                                                || index < card.lock.password.length * 2
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: (1 - card.out(card.stage(index / 120, 0.5))) * 70
                        width: 4; radius: 2
                        height: parent.lit ? 18 : 10
                        color: parent.lit ? card.tint : "#E60B0C10"
                        readonly property real trail: ((orbit.spin - index) % 24 + 24) % 24
                        opacity: card.stage(index / 120, 0.3)
                                 * (card.lock.status === "checking" ? Math.max(0.2, 1 - trail / 14) : 1)
                        Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 380 } }
                    }
                }
            }
        }

        // Волна от аватара: на Enter и на успех
        Rectangle {
            id: wave
            property real t: 1
            property real reach: 0.2
            anchors.centerIn: parent
            width: 190 * (1 + reach * t); height: width; radius: width / 2
            color: "transparent"
            border.width: 2; border.color: card.tint
            opacity: (1 - t) * 0.8
        }
        NumberAnimation { id: waveAnim; target: wave; property: "t"; from: 0; to: 1; duration: 850; easing.type: Easing.OutCubic }
        // Пока идёт проверка, по кольцу бежит комета
        property real spin: 0
        NumberAnimation on spin { running: card.lock.status === "checking"; from: 0; to: 48; duration: 1100; loops: Animation.Infinite }

        Rectangle {
            anchors.centerIn: parent
            width: 190; height: 190; radius: 95
            color: "#F20B0C10"
            scale: card.back(card.stage(0, 0.55))

            Image {
                id: avatar
                anchors.fill: parent
                anchors.margins: 8
                source: Qt.resolvedUrl("assets/icons/avatar.png")
                onStatusChanged: if (status === Image.Error) source = Qt.resolvedUrl("assets/icons/Nyx-Logo.png")
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(384, 384)
                visible: false
            }
            Rectangle { id: round; anchors.fill: avatar; radius: width / 2; visible: false; layer.enabled: true }
            MultiEffect { anchors.fill: avatar; source: avatar; maskEnabled: true; maskSource: round }
        }
    }

    // Имя на тёмной ленте, чтобы читалось на любом фоне
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 266 + (1 - card.out(card.stage(0.3, 0.4))) * 24
        width: name.width + 44; height: 44; radius: 22
        color: "#E60B0C10"
        opacity: card.stage(0.3, 0.3)
        Text {
            id: name
            anchors.centerIn: parent
            text: Quickshell.env("USER") || "user"
            color: "white"
            font.family: "Rubik"; font.pixelSize: 22; font.weight: Font.DemiBold
            font.letterSpacing: 1 + (1 - card.out(card.stage(0.3, 0.6))) * 10
        }
    }

    // Строка растягивается из точки
    PasswordField {
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        y: 326
        width: 64 + 326 * card.out(card.stage(0.45, 0.45))
        opacity: card.stage(0.4, 0.15)
        lock: card.lock
        accent: card.accent
        transform: Translate { id: shake }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: card.hasBattery ? 434 : 402
        width: note.width + 24; height: 24; radius: 12
        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        clip: true
        color: "#B30B0C10"
        opacity: card.stage(0.75, 0.25)
        Text {
            id: note
            anchors.centerIn: parent
            readonly property string st: card.lock.status
            text: st === "error" ? "Неверный пароль" + (card.lock.attempts > 1 ? " · попытка " + card.lock.attempts : "")
                : st === "checking" ? "Проверяю…"
                : st === "success" ? "Добро пожаловать"
                : card.lock.caps ? "⇪ Включён Caps Lock"
                : card.lock.cyrillic && card.lock.password.length ? "Русская раскладка"
                : card.lock.fingerStatus === "error" || card.lock.fingerStatus === "retry"
                  || card.lock.fingerStatus === "locked" ? card.lock.fingerText
                : card.lock.fingerStatus === "waiting" && !card.lock.password.length ? "Приложите палец или введите пароль"
                : "Enter — войти  ·  Esc — очистить"
            color: st === "error" || card.lock.fingerStatus === "error" || card.lock.fingerStatus === "locked" ? "#FF5C6C"
                 : st === "success" ? "#5BE39B"
                 : card.lock.caps || (card.lock.cyrillic && card.lock.password.length) ? "#FFC857" : "#C8CBD6"
            Behavior on color { ColorAnimation { duration: 200 } }
            onTextChanged: appear.restart()
            NumberAnimation { id: appear; target: note; property: "opacity"; from: 0; to: 1; duration: 260 }
            font.pixelSize: 12
        }
    }

    // Заряд: значок батарейки и подпись словами
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 400 + (1 - card.out(card.stage(0.65, 0.25))) * 14
        width: row.width + 28; height: 28; radius: 14
        color: "#CC0B0C10"
        visible: card.hasBattery
        opacity: card.stage(0.65, 0.25)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 9
            readonly property real level: card.hasBattery ? card.battery.percentage : 0
            readonly property bool charging: card.hasBattery && card.battery.state === UPowerDeviceState.Charging
            readonly property color tint: charging ? "#5BE39B" : level < 0.2 ? "#FF5C6C" : "white"

            Item {
                width: 27; height: 13
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: 24; height: 13; radius: 4
                    color: "transparent"
                    border.width: 1.5; border.color: "#99FFFFFF"
                    Rectangle {
                        x: 3; y: 3; height: 7; radius: 2
                        width: 18 * row.level
                        Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                        color: row.tint
                    }
                }
                Rectangle { x: 25; y: 4; width: 2; height: 5; radius: 1; color: "#99FFFFFF" }
            }
            Text {
                text: (row.charging ? "Заряжается · " : "Заряд ") + Math.round(row.level * 100) + " %"
                color: "white"; font.pixelSize: 12
            }
        }
    }

    Dock {
        width: parent.width
        y: 466
        lock: card.lock
        accent: card.accent
        p: card.p
    }

    Connections {
        target: card.lock
        function onStatusChanged() {
            if (card.lock.status === "error") shakeAnim.restart()
            if (card.lock.status === "success") { wave.reach = 0.9; waveAnim.restart() }
        }
        function onSubmitted() { wave.reach = 0.35; waveAnim.restart() }
    }
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: shake; property: "x"; to: -12; duration: 90; easing.type: Easing.InOutSine }
        NumberAnimation { target: shake; property: "x"; to: 9; duration: 130; easing.type: Easing.InOutSine }
        NumberAnimation { target: shake; property: "x"; to: -5; duration: 130; easing.type: Easing.InOutSine }
        NumberAnimation { target: shake; property: "x"; to: 2; duration: 120; easing.type: Easing.InOutSine }
        NumberAnimation { target: shake; property: "x"; to: 0; duration: 120; easing.type: Easing.InOutSine }
    }
}
