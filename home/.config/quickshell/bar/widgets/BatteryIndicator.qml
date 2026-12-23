import QtQuick
import QtQuick.Shapes
import Quickshell.Services.UPower

Item {
    id: root

    property var theme: null

    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: dev !== null && dev.isPresent
    readonly property int batteryLevel:
        hasBattery ? Math.max(0, Math.min(100, Math.round(dev.percentage * 100))) : 0
    readonly property bool charging: hasBattery
        && (dev.state === UPowerDeviceState.Charging
            || dev.state === UPowerDeviceState.FullyCharged
            || dev.state === UPowerDeviceState.PendingCharge)
    readonly property bool isLowBattery: hasBattery && batteryLevel < 15 && !charging

    // Цвет берётся из темы и меняется так же плавно, как рамка острова
    property color mainColor: isLowBattery ? "#FF3B3B"
        : theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    Behavior on mainColor { ColorAnimation { duration: 500; easing.type: Easing.OutQuad } }

    visible: hasBattery
    implicitWidth: 18
    implicitHeight: 18

    property real shownLevel: batteryLevel
    Behavior on shownLevel { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

    property bool blinkDim: false
    Timer {
        interval: 600
        repeat: true
        running: root.isLowBattery && root.visible
        onRunningChanged: if (!running) root.blinkDim = false
        onTriggered: root.blinkDim = !root.blinkDim
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: root.blinkDim ? 0.4 : 1
        Behavior on opacity { NumberAnimation { duration: 180 } }

        // Пустое кольцо
        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(root.mainColor.r, root.mainColor.g, root.mainColor.b, 0.28)
            strokeWidth: 3
            PathAngleArc {
                centerX: 9; centerY: 9
                radiusX: 7.5; radiusY: 7.5
                startAngle: 0; sweepAngle: 360
            }
        }

        // Заряд: дуга по часовой стрелке от 12 часов
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.mainColor
            strokeWidth: 3
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: 9; centerY: 9
                radiusX: 7.5; radiusY: 7.5
                startAngle: -90
                sweepAngle: 3.6 * root.shownLevel
            }
        }
    }

    // Молния в центре кольца при подключённом кабеле
    Shape {
        x: 6.5
        y: 5
        width: 5
        height: 8
        preferredRendererType: Shape.CurveRenderer
        opacity: root.charging ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        ShapePath {
            strokeColor: "transparent"
            strokeWidth: 0
            fillColor: root.mainColor
            PathSvg { path: "M3.2 0 L0 4.6 H2 L1.7 8 L5 3.2 H2.9 Z" }
        }
    }
}
