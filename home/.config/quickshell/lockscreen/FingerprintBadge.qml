import QtQuick
import QtQuick.Shapes

// Сканер: кольцо с бегущими дугами, свет проходит по гребням, при успехе кольцо замыкается
Item {
    id: badge

    property string status: "waiting"
    property color accent: "#5B9BFF"
    property bool active: true
    signal clicked()

    width: 88
    height: 88

    readonly property bool ok: status === "success"
    readonly property bool bad: status === "error" || status === "locked"
    readonly property bool waiting: status === "waiting" && active
    property color tint: ok ? "#5BE39B" : bad ? "#FF5C6C" : status === "retry" ? "#FFC857"
                       : status === "off" ? "#6B6F7C" : accent
    Behavior on tint { ColorAnimation { duration: 240 } }

    property real closed: ok || bad || status === "retry" ? 1 : 0
    Behavior on closed { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }

    onStatusChanged: {
        if (status === "error" || status === "retry") shake.restart()
        if (ok) burst.restart()
    }

    component Ridges: Shape {
        property color ink: "white"
        width: 48; height: 48
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: ink; strokeWidth: 2; fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M20.5 25.0 A3.5 4.5 0 0 1 27.5 25.0 Q27.5 30.4 26.0 34.0 M18.3 30.8 A7.5 9 0 1 1 31.5 25.3 Q31.5 31.3 30.0 35.3 M14.0 31.8 A11.5 13.5 0 0 1 27.0 12.0 M30.6 13.9 A11.5 13.5 0 0 1 34.4 30.7 M10.0 32.6 A15.5 18 0 0 1 11.3 14.7 M14.5 10.8 A15.5 18 0 0 1 39.3 28.1 Q39.3 30.5 37.8 32.1 M5.7 17.5 A19.5 22 0 0 1 30.7 4.3 M36.0 7.7 A19.5 22 0 0 1 43.2 21.2" }
        }
    }
    component Arc: Shape {
        property real from: 0
        property real sweep: 90
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"; strokeColor: badge.tint; strokeWidth: 3
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 44; centerY: 44; radiusX: 42; radiusY: 42; startAngle: from; sweepAngle: sweep }
        }
    }

    // Мягкое дыхание вокруг
    Rectangle {
        id: halo
        anchors.centerIn: parent
        width: 104; height: 104; radius: 52
        color: Qt.alpha(badge.tint, 0.14)
        SequentialAnimation on scale {
            running: badge.waiting; loops: Animation.Infinite
            NumberAnimation { to: 1.12; duration: 1600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.96; duration: 1600; easing.type: Easing.InOutSine }
        }
    }
    // Волна при совпадении
    Rectangle {
        id: wave
        property real t: 1
        anchors.fill: parent; radius: width / 2
        color: "transparent"
        border.width: 2; border.color: "#5BE39B"
        scale: 1 + 1.4 * t
        opacity: 1 - t
        NumberAnimation { id: burst; target: wave; property: "t"; from: 0; to: 1; duration: 750; easing.type: Easing.OutCubic }
    }

    Item {
        id: body
        width: 88; height: 88
        scale: press.pressed ? 0.92 : press.containsMouse ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent; anchors.margins: 6; radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#F21A1D29" }
                GradientStop { position: 1; color: "#F20B0C10" }
            }
            border.width: 1; border.color: "#24FFFFFF"
        }

        // Две дуги крутятся в ожидании и смыкаются в кольцо по результату
        Item {
            anchors.fill: parent
            NumberAnimation on rotation { running: badge.waiting; from: 0; to: 360; duration: 4200; loops: Animation.Infinite }
            Arc { from: -90; sweep: 64 + 116 * badge.closed }
            Arc { from: 90; sweep: 64 + 116 * badge.closed }
        }

        Item {
            anchors.centerIn: parent
            width: 48; height: 48
            opacity: badge.ok ? 0 : 1
            scale: badge.ok ? 0.5 : 1
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.InBack } }

            Ridges { ink: badge.waiting ? "#59FFFFFF" : badge.tint }

            // Полоса света: цветная копия гребней видна только внутри неё
            Item {
                id: band
                width: 48; height: 14
                clip: true
                visible: badge.waiting
                Ridges { y: -band.y; ink: Qt.lighter(badge.tint, 1.25) }
                SequentialAnimation on y {
                    running: badge.waiting; loops: Animation.Infinite
                    NumberAnimation { from: -14; to: 48; duration: 1500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -14; duration: 1500; easing.type: Easing.InOutSine }
                }
            }
        }

        Icon {
            anchors.centerIn: parent
            size: 42; name: "check"; color: "#5BE39B"
            opacity: badge.ok ? 1 : 0
            scale: badge.ok ? 1 : 0.3
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 240 } NumberAnimation { duration: 180 } } }
            Behavior on scale { SequentialAnimation { PauseAnimation { duration: 240 } NumberAnimation { duration: 380; easing.type: Easing.OutBack } } }
        }

        // Перечёркнутый значок после пяти промахов
        Rectangle {
            anchors.centerIn: parent
            width: badge.status === "locked" ? 56 : 0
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

    MouseArea { id: press; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: badge.clicked() }
}
