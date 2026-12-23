import QtQuick
import Quickshell.Networking

Item {
    id: root

    property var theme: null

    // Клик по индикатору: остров открывает панель Wi-Fi
    signal clicked()

    // Первое Wi-Fi устройство
    readonly property var wifiDevice: {
        var devs = Networking.devices.values
        for (var i = 0; i < devs.length; i++)
            if (devs[i].type === DeviceType.Wifi) return devs[i]
        return null
    }

    // Подключённая сеть
    readonly property var activeNet: {
        if (!wifiDevice) return null
        var nets = wifiDevice.networks.values
        for (var i = 0; i < nets.length; i++)
            if (nets[i].connected) return nets[i]
        return null
    }

    // 0..4 полоски (пороги как раньше: 20/40/60/80%)
    readonly property int signalStrength:
        activeNet ? Math.min(4, Math.floor(activeNet.signalStrength * 5)) : 0

    property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    Behavior on accentColor { ColorAnimation { duration: 500 } }
    readonly property color inactiveColor: theme && theme.colors ? theme.colors.textSecondary : "#666666"

    implicitWidth: wifiBars.implicitWidth
    implicitHeight: 15

    Row {
        id: wifiBars
        anchors.centerIn: parent
        spacing: 2

        Repeater {
            model: 4

            Rectangle {
                readonly property bool isActive: root.signalStrength > index

                anchors.bottom: parent.bottom
                width: 3
                height: 6 + index * 3
                radius: width / 2
                color: isActive ? root.accentColor : root.inactiveColor
                opacity: isActive ? 1.0 : 0.35
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -8
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
