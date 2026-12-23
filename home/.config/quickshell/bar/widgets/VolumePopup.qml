import QtQuick
import QtQuick.Shapes

// «Монолит»: вся полоса — одна крупная капсула. Заливка перекрашивает значок
// и число, за ней тянется след изменения, за краями капсула упруго тянется.
Item {
    id: root

    property var theme: null
    property var manager: null
    property bool active: false

    readonly property int value: manager ? manager.volume : 0
    readonly property bool muted: manager ? manager.muted : false

    // ===== Цвета =====
    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // контрастный цвет поверх акцента
    readonly property color onAccent:
        0.299 * accentColor.r + 0.587 * accentColor.g + 0.114 * accentColor.b > 0.55 ? "#101014" : "#FFFFFF"

    // ===== Анимация =====
    property real level: Math.max(0, Math.min(1, value / 100))
    Behavior on level { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

    property real trail: Math.max(0, Math.min(1, value / 100))   // медленный след
    Behavior on trail { enabled: root.active; NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }

    property real stretch: 0   // перетяг за край, px (со знаком)
    Behavior on stretch {
        enabled: !seekArea.pressed
        NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 3 }
    }

    // ===== Значок динамика (рисуется кодом, шрифт не нужен) =====
    component SpeakerIcon: Item {
        id: icon
        property color ink: "white"
        width: 23
        height: 23

        Shape {
            width: 24
            height: 24
            anchors.centerIn: parent
            scale: icon.width / 24
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: icon.ink
                strokeColor: icon.ink
                strokeWidth: 1.6
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M2.5 9 H6.5 L12 4.5 V19.5 L6.5 15 H2.5 Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: !root.muted && root.value > 0 ? icon.ink : "transparent"
                strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M15.5 9 Q18 12 15.5 15" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: !root.muted && root.value >= 50 ? icon.ink : "transparent"
                strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M18.5 6 Q23.5 12 18.5 18" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.muted ? icon.ink : "transparent"
                strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M15.5 9 L21.5 15 M21.5 9 L15.5 15" }
            }
        }
    }

    // ===== Содержимое капсулы: рисуется дважды, в двух цветах =====
    component Face: Item {
        id: face
        property color ink: "white"

        SpeakerIcon {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            ink: face.ink
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: [100, 10, 1]

                Item {
                    id: wheel
                    required property int modelData
                    readonly property int digit: Math.floor(root.value / modelData) % 10

                    visible: modelData === 1 || root.value >= modelData
                    width: 11
                    height: 22
                    clip: true

                    Column {
                        y: -wheel.digit * wheel.height
                        Behavior on y {
                            enabled: root.active
                            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                        }

                        Repeater {
                            model: 10
                            Text {
                                required property int index
                                width: wheel.width
                                height: wheel.height
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: index
                                textFormat: Text.PlainText
                                font.family: "Inter"
                                font.pixelSize: 15
                                font.weight: Font.Black
                                color: face.ink
                            }
                        }
                    }
                }
            }
        }
    }

    // ===== Капсула =====
    Item {
        id: track
        readonly property real baseWidth: root.width - 56
        readonly property real baseHeight: Math.min(32, root.height - 10)

        x: 28 + Math.min(0, root.stretch)
        width: baseWidth + Math.abs(root.stretch)
        height: baseHeight - Math.abs(root.stretch) * 0.5
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: root.alpha(root.textColor, 0.1)
        }

        // след изменения
        Item {
            width: track.width * root.trail
            height: track.height
            clip: true
            Rectangle {
                width: track.width
                height: track.height
                radius: height / 2
                color: root.alpha(root.muted ? root.textColor : root.accentColor, root.muted ? 0.08 : 0.35)
            }
        }

        Face {
            anchors.fill: parent
            ink: root.textColor
        }

        // заливка: обрезает и фон, и перекрашенную копию содержимого
        Item {
            width: track.width * root.level
            height: track.height
            clip: true

            Rectangle {
                width: track.width
                height: track.height
                radius: height / 2
                color: root.muted ? "#55555D" : root.accentColor
                Behavior on color { ColorAnimation { duration: 250 } }
            }
            Face {
                width: track.width
                height: track.height
                ink: root.muted ? "#FFFFFF" : root.onAccent
            }
        }
    }

    // ===== Управление =====
    MouseArea {
        id: seekArea
        x: 28
        width: track.baseWidth
        height: parent.height
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        property bool onIcon: false
        property real pressX: 0

        function seek(px) {
            const k = px / width
            if (root.manager) root.manager.setVolume(Math.round(Math.max(0, Math.min(1, k)) * 100))
            const over = k > 1 ? px - width : (k < 0 ? px : 0)
            root.stretch = Math.max(-10, Math.min(10, over * 0.2))
        }

        // клик по значку = mute, протяжка от значка = громкость
        onPressed: mouse => {
            pressX = mouse.x
            onIcon = mouse.x < 40
            if (!onIcon) seek(mouse.x)
        }
        onPositionChanged: mouse => {
            if (onIcon && Math.abs(mouse.x - pressX) < 6) return
            onIcon = false
            seek(mouse.x)
        }
        onReleased: {
            if (onIcon && root.manager) root.manager.toggleMute()
            onIcon = false
        }
        onPressedChanged: if (!pressed) root.stretch = 0
    }

    property real wheelRest: 0
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            root.wheelRest += event.angleDelta.y
            const steps = Math.trunc(root.wheelRest / 120)
            if (steps === 0) return
            root.wheelRest -= steps * 120
            if (root.manager) root.manager.changeVolume(steps * 5)
        }
    }
}
