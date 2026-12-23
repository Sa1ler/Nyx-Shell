import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var soundManager: null

    implicitWidth: timeText.implicitWidth
    implicitHeight: timeText.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: root.visible
    }

    Text {
        id: timeText
        anchors.centerIn: parent
        text: Qt.formatTime(clock.date, "hh:mm")
        color: root.theme && root.theme.colors ? root.theme.colors.text : "#FFFFFF"
        font.pixelSize: 16
        font.letterSpacing: 0.3
        font.weight: Font.Bold
        font.family: "Inter"
    }
}
