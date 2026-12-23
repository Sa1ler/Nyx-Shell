import QtQuick
import Quickshell.Hyprland

Item {
    id: root

    property var theme: null
    property var soundManager: null
    readonly property int maxWorkspaces: 5

    readonly property int currentWorkspace: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    Behavior on accentColor { ColorAnimation { duration: 500 } }
    readonly property color inactiveColor: theme && theme.colors ? theme.colors.textSecondary : "#888888"

    implicitWidth: contentRow.implicitWidth
    implicitHeight: 24

    function switchTo(n) {
        if (n === currentWorkspace || n < 1 || n > maxWorkspaces) return
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + n + " })")
    }

    function moveWindowTo(n) {
        Hyprland.dispatch("hl.dsp.window.move({ workspace = " + n + " })")
    }

    // Один обработчик колеса на весь виджет вместо пяти
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        // Тачпад шлёт много мелких событий: копим до одного «щелчка» (120),
        // чтобы не слать Hyprland команду на каждое из них
        property real accumulated: 0
        onWheel: function(event) {
            accumulated += event.angleDelta.y
            if (Math.abs(accumulated) < 120) return
            root.switchTo(root.currentWorkspace + (accumulated > 0 ? -1 : 1))
            accumulated = 0
        }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: root.maxWorkspaces

            Item {
                id: slot
                width: 6
                height: 24

                readonly property int wsId: index + 1
                readonly property bool isActive: wsId === root.currentWorkspace
                readonly property bool isHovered: barMouse.containsMouse

                Rectangle {
                    anchors.centerIn: parent
                    width: 6
                    height: slot.isActive ? 16 : (slot.isHovered ? 12 : 8)
                    radius: width / 2
                    color: slot.isActive ? root.accentColor : root.inactiveColor
                    opacity: slot.isActive ? 1.0 : (slot.isHovered ? 0.9 : 0.4)

                    Behavior on height  { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                MouseArea {
                    id: barMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    onClicked: function(mouse) {
                        if (root.soundManager) root.soundManager.play("click.wav")
                        if (mouse.button === Qt.LeftButton) root.switchTo(slot.wsId)
                        else root.moveWindowTo(slot.wsId)
                    }
                }
            }
        }
    }
}