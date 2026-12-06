import QtQuick
import Quickshell.Services.UPower

Item {
    id: root

    property var theme: null

    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: dev && dev.isPresent
    readonly property int batteryLevel: hasBattery ? Math.round(dev.percentage * 100) : 0
    readonly property bool charging: hasBattery
        && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
    readonly property bool isLowBattery: hasBattery && batteryLevel < 15 && !charging

    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color mainColor: isLowBattery ? "#FF3B3B" : accentColor

    visible: hasBattery
    implicitWidth: 22
    implicitHeight: 14

    // Мигание через Timer: срабатывает 2 раза в секунду, кадры не гоняет
    property bool blinkDim: false
    Timer {
        interval: 500
        repeat: true
        running: root.isLowBattery && root.visible
        onRunningChanged: if (!running) root.blinkDim = false
        onTriggered: root.blinkDim = !root.blinkDim
    }

    // Корпус
    Rectangle {
        id: body
        width: 18
        height: 14
        radius: 2
        color: "transparent"
        border.width: 2
        border.color: root.mainColor
        opacity: root.blinkDim ? 0.4 : 1.0
    }

    // Выступ
    Rectangle {
        x: 19
        anchors.verticalCenter: body.verticalCenter
        width: 3
        height: 6
        radius: 1
        color: root.mainColor
    }

    // Заполнение
    Rectangle {
        x: 2
        anchors.verticalCenter: body.verticalCenter
        width: Math.max(0, 14 * root.batteryLevel / 100)
        height: 10
        radius: 1
        color: root.mainColor
    }

    // Зарядка: создаётся только когда нужна
    Loader {
        anchors.centerIn: body
        active: root.charging
        sourceComponent: Text {
            text: "⚡"
            font.pixelSize: 12
            font.weight: Font.Black
            color: root.accentColor
        }
    }
}