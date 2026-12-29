import QtQuick
import QtQuick.Shapes
import Quickshell

// Питание: при наведении кнопка приподнимается, обводится кольцом и значок оживает.
// Первый клик взводит (кольцо отсчитывает время), второй выполняет
Item {
    id: dock

    property color accent: "#5B9BFF"
    property real p: 0
    property string armed: ""
    property var lock: null
    onPChanged: if (p === 0) armed = ""

    height: 112

    Timer { id: disarm; interval: 2500; onTriggered: dock.armed = "" }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 26

        Repeater {
            model: [
                { cmd: "suspend",  icon: "sleep",  label: "Сон" },
                { cmd: "reboot",   icon: "reboot", label: "Перезагрузка" },
                { cmd: "poweroff", icon: "power",  label: "Выключение" }
            ]
            Item {
                id: btn
                required property var modelData
                required property int index
                readonly property bool hot: dock.armed === modelData.cmd
                readonly property bool over: area.containsMouse
                readonly property color tint: modelData.cmd === "poweroff" || hot ? "#FF5C6C" : dock.accent
                readonly property real t: Math.max(0, Math.min(1, (dock.p - 0.6 - index * 0.07) / 0.26))
                property real ring: 0     // доля кольца 0..1

                width: 64
                height: 112
                opacity: t

                onOverChanged: {
                    if (hot) return
                    ringAnim.to = over ? 1 : 0
                    ringAnim.duration = 420
                    ringAnim.restart()
                    if (over) wiggle.restart()
                }
                onHotChanged: {
                    ringAnim.stop()
                    if (hot) { ring = 1; ringAnim.to = 0; ringAnim.duration = 2500 }
                    else { ringAnim.to = over ? 1 : 0; ringAnim.duration = 300 }
                    ringAnim.start()
                }
                NumberAnimation {
                    id: ringAnim
                    target: btn; property: "ring"
                    easing.type: btn.hot ? Easing.Linear : Easing.OutCubic
                }

                Item {
                    id: face
                    width: 64; height: 64
                    y: 10 + (1 - btn.t) * 30 - (btn.over ? 8 : 0)
                    scale: area.pressed ? 0.88 : btn.over ? 1.08 : 1
                    Behavior on y { enabled: btn.t === 1; NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                    // Расходящийся импульс, пока кнопка взведена
                    Rectangle {
                        anchors.fill: parent; radius: 32
                        color: "transparent"
                        border.width: 2; border.color: btn.tint
                        visible: btn.hot
                        NumberAnimation on scale { running: btn.hot; from: 1; to: 1.6; duration: 800; loops: Animation.Infinite }
                        NumberAnimation on opacity { running: btn.hot; from: 0.8; to: 0; duration: 800; loops: Animation.Infinite }
                    }
                    Rectangle {
                        anchors.fill: parent; radius: 32
                        color: btn.hot ? "#FF5C6C" : "#EB0B0C10"
                        border.width: 1; border.color: "#2BFFFFFF"
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        visible: btn.ring > 0.01
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: btn.hot ? "white" : btn.tint
                            strokeWidth: 3; capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 32; centerY: 32; radiusX: 29; radiusY: 29
                                startAngle: -90; sweepAngle: 360 * btn.ring
                            }
                        }
                    }
                    Icon {
                        id: glyph
                        anchors.centerIn: parent
                        size: 24
                        name: btn.modelData.icon
                        color: btn.over && !btn.hot ? btn.tint : "white"
                    }
                    // У каждого значка своё движение
                    SequentialAnimation {
                        id: wiggle
                        NumberAnimation {
                            target: glyph
                            property: btn.index === 2 ? "scale" : "rotation"
                            to: btn.index === 0 ? -28 : btn.index === 1 ? 360 : 1.35
                            duration: btn.index === 1 ? 600 : 220
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: glyph
                            property: btn.index === 2 ? "scale" : "rotation"
                            to: btn.index === 0 ? 0 : btn.index === 1 ? 360 : 1
                            duration: btn.index === 1 ? 0 : 420
                            easing.type: Easing.OutBack
                        }
                        ScriptAction { script: if (btn.index === 1) glyph.rotation = 0 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: btn.over || btn.hot ? 82 : 72
                    text: btn.hot ? "Ещё раз" : btn.modelData.label
                    color: btn.hot ? "#FF5C6C" : "white"
                    style: Text.Outline; styleColor: "#B30B0C10"
                    font.pixelSize: 12
                    opacity: btn.over || btn.hot ? 1 : 0
                    Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }

                MouseArea {
                    id: area
                    width: 64; height: 84
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (dock.lock) { dock.lock.play("click.wav"); dock.lock.poke() }
                        if (btn.hot) { dock.armed = ""; Quickshell.execDetached(["systemctl", btn.modelData.cmd]) }
                        else { dock.armed = btn.modelData.cmd; disarm.restart() }
                    }
                }
            }
        }
    }
}
