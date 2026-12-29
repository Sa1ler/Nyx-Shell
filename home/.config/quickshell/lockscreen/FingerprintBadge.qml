import QtQuick
import QtQuick.Shapes

// Круглый значок сканера: пульс ожидания, луч, заливка и галочка при успехе
Item {
    id: badge

    property string status: "waiting"
    property color accent: "#5B9BFF"
    property bool active: true
    signal clicked()

    width: 88
    height: 88

    readonly property bool ok: status === "success"
    readonly property bool waiting: status === "waiting"
    readonly property color tint: ok ? "#5BE39B"
                                : status === "error" ? "#FF5C6C"
                                : status === "retry" ? "#FFC857"
                                : status === "locked" || status === "off" ? "#6B6F7C"
                                : accent
    Behavior on tintMix { ColorAnimation { duration: 220 } }
    property color tintMix: tint

    property real fill: ok ? 1 : status === "error" || status === "retry" ? 1 : 0
    Behavior on fill { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    onStatusChanged: {
        if (status === "error" || status === "retry") shake.restart()
        if (ok) burst.restart()
    }

    // Два расходящихся кольца, пока ждём палец
    Repeater {
        model: 2
        Rectangle {
            id: ripple
            required property int index
            property real t: 0
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 2; border.color: badge.tintMix
            scale: 1 + 0.55 * t
            opacity: badge.waiting && badge.active ? (1 - t) * 0.6 : 0
            SequentialAnimation on t {
                running: badge.waiting && badge.active
                PauseAnimation { duration: ripple.index * 1100 }
                NumberAnimation { from: 0; to: 1; duration: 2200; loops: Animation.Infinite; easing.type: Easing.OutSine }
            }
        }
    }

    // Волна при совпадении
    Rectangle {
        id: wave
        property real t: 1
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 3; border.color: "#5BE39B"
        scale: 1 + 1.6 * t
        opacity: 1 - t
        NumberAnimation { id: burst; target: wave; property: "t"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    }

    Item {
        id: body
        width: parent.width; height: parent.height

        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: "#F20B0C10"
            border.width: 2; border.color: Qt.alpha(badge.tintMix, 0.7)
        }

        component Ridges: Shape {
            property color ink: "white"
            width: 48; height: 48
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: ink; strokeWidth: 2.4; fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M8 15 C15 3 33 3 40 15 M6 31 C4 6 44 6 42 27 C42 33 36 33 35 28 C34 13 14 13 13 28 C13 34 15 38 18 42 M11 38 C9 35 7 33 8 27 C9 8 39 8 36 25 M19 28 C19 21 29 21 29 28 C29 37 35 39 40 36 M24 28 C24 38 28 42 34 44 M18 34 C19 39 22 43 26 45" }
            }
        }

        Item {
            id: ridgeBox
            anchors.centerIn: parent
            width: 48; height: 48
            opacity: badge.ok ? 0 : 1
            scale: badge.ok ? 0.6 : 1
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 260 } NumberAnimation { duration: 160 } } }
            Behavior on scale { SequentialAnimation { PauseAnimation { duration: 260 } NumberAnimation { duration: 200 } } }

            Ridges { ink: "#66FFFFFF" }
            // Цветная копия «наливается» снизу вверх
            Item {
                y: 48 * (1 - badge.fill)
                width: 48; height: 48 * badge.fill
                clip: true
                Ridges { y: -parent.y; ink: badge.tintMix }
            }
            // Луч сканера
            Rectangle {
                id: beam
                x: 2; width: 44; height: 2; radius: 1
                color: badge.accent
                visible: badge.waiting && badge.active
                SequentialAnimation on y {
                    running: beam.visible; loops: Animation.Infinite
                    NumberAnimation { from: 4; to: 44; duration: 1300; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 4; duration: 1300; easing.type: Easing.InOutSine }
                }
            }
        }

        Icon {
            anchors.centerIn: parent
            size: 40
            name: "check"
            color: "#5BE39B"
            opacity: badge.ok ? 1 : 0
            scale: badge.ok ? 1 : 0.3
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 320 } NumberAnimation { duration: 180 } } }
            Behavior on scale { SequentialAnimation { PauseAnimation { duration: 320 } NumberAnimation { duration: 340; easing.type: Easing.OutBack } } }
        }

        // Перечёркнутый значок после пяти промахов
        Rectangle {
            anchors.centerIn: parent
            width: badge.status === "locked" ? 58 : 0
            height: 3; radius: 2; rotation: -45
            color: "#FF5C6C"
            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: body; property: "x"; to: -10; duration: 70 }
        NumberAnimation { target: body; property: "x"; to: 8; duration: 100 }
        NumberAnimation { target: body; property: "x"; to: -5; duration: 100 }
        NumberAnimation { target: body; property: "x"; to: 0; duration: 100 }
    }

    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: badge.clicked() }
}
