import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

// Информация по углам: слева батарея и музыка, справа питание
Item {
    id: hud

    property var lock: null
    property color accent: "#5B9BFF"
    property real intro: 0
    property real u: 1
    property string armed: ""

    readonly property var battery: UPower.displayDevice
    readonly property var player: Mpris.players.values.length ? Mpris.players.values[0] : null
    readonly property color dark: "#E60B0C10"

    Timer { id: disarm; interval: 2500; onTriggered: hud.armed = "" }

    Row {
        x: 40 * hud.u - (1 - hud.intro) * 300
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * hud.u
        spacing: 14
        opacity: hud.intro

        // Батарея кольцом
        Rectangle {
            id: cell
            visible: !!hud.battery && hud.battery.isLaptopBattery
            readonly property real level: visible ? hud.battery.percentage : 0
            readonly property bool charging: visible && hud.battery.state === UPowerDeviceState.Charging
            width: 68; height: 68; radius: 34
            color: hud.dark
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: cell.charging ? "#5BE39B" : cell.level < 0.2 ? "#FF5C6C" : hud.accent
                    strokeWidth: 5; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 34; centerY: 34; radiusX: 28; radiusY: 28
                        startAngle: -90; sweepAngle: 360 * cell.level * hud.intro
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                text: Math.round(cell.level * 100)
                color: "white"; font.family: "Rubik"; font.pixelSize: 18; font.weight: Font.DemiBold
            }
        }

        // Трек: круглая кнопка и название
        Rectangle {
            visible: !!hud.player && hud.player.trackTitle !== ""
            width: title.width + 90; height: 68; radius: 34
            color: hud.dark
            Rectangle {
                x: 10; width: 48; height: 48; radius: 24
                anchors.verticalCenter: parent.verticalCenter
                color: hud.accent
                Icon { anchors.centerIn: parent; color: "#0B0C10"; name: hud.player && hud.player.isPlaying ? "pause" : "play" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hud.player.togglePlaying() }
            }
            Text {
                id: title
                x: 70; width: Math.min(implicitWidth, 240)
                anchors.verticalCenter: parent.verticalCenter
                text: hud.player ? hud.player.trackTitle : ""
                elide: Text.ElideRight; color: "white"; font.pixelSize: 14
            }
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 40 * hud.u - (1 - hud.intro) * 300
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40 * hud.u
        spacing: 12
        opacity: hud.intro

        Repeater {
            model: [
                { icon: "sleep",  cmd: "suspend" },
                { icon: "reboot", cmd: "reboot" },
                { icon: "power",  cmd: "poweroff" }
            ]
            Rectangle {
                id: btn
                required property var modelData
                readonly property bool hot: hud.armed === modelData.cmd
                // При взводе кнопка растягивается и спрашивает подтверждение
                width: hot ? 148 : 68
                height: 68; radius: 34
                color: hot ? "#FF5C6C" : area.containsMouse ? "#F2262935" : hud.dark
                clip: true
                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 180 } }
                Icon { x: 23; anchors.verticalCenter: parent.verticalCenter; size: 22; name: btn.modelData.icon }
                Text {
                    x: 56; anchors.verticalCenter: parent.verticalCenter
                    text: "Точно?"; color: "white"; font.pixelSize: 15
                    opacity: btn.hot ? 1 : 0
                }
                MouseArea {
                    id: area
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (btn.hot) { hud.armed = ""; Quickshell.execDetached(["systemctl", btn.modelData.cmd]) }
                        else { hud.armed = btn.modelData.cmd; disarm.restart() }
                    }
                }
            }
        }
    }
}
