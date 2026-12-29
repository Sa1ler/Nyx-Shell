import QtQuick
import Quickshell.Services.Mpris

// Остров у верхнего края: выезжает, когда есть трек. Клик — пауза
Rectangle {
    id: island

    property color accent: "#5B9BFF"
    property real intro: 0
    property real u: 1
    // Играющий плеер важнее первого в списке
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    property real appear: has ? 1 : 0
    Behavior on appear { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }
    readonly property bool has: !!player && player.trackTitle !== ""
    readonly property bool playing: has && player.isPlaying

    width: title.width + 92
    height: 42
    y: -height * (1 - intro * appear)
    visible: y > -height
    color: "#F20B0C10"
    bottomLeftRadius: 22
    bottomRightRadius: 22
    Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

    Row {
        x: 20
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Repeater {
            model: 4
            Item {
                width: 3; height: 18
                Rectangle {
                    id: bar
                    anchors.centerIn: parent
                    width: 3; radius: 1.5; height: 4
                    color: island.accent
                    SequentialAnimation on height {
                        running: island.playing && island.visible
                        loops: Animation.Infinite
                        alwaysRunToEnd: true
                        NumberAnimation { to: 18 - index * 2; duration: 260 + index * 70; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 4; duration: 320 + index * 40; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }

    Text {
        id: title
        x: 60
        width: Math.min(implicitWidth, 320)
        anchors.verticalCenter: parent.verticalCenter
        text: island.has ? island.player.trackTitle : ""
        elide: Text.ElideRight
        color: "white"; font.pixelSize: 14
        opacity: island.playing ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    // Тонкая полоска прогресса трека
    Timer { interval: 1000; repeat: true; running: island.playing && island.visible; onTriggered: island.player.positionChanged() }
    Rectangle {
        x: 20; y: parent.height - 4
        height: 2; radius: 1
        color: island.accent
        width: island.has && island.player.length > 0
               ? (parent.width - 40) * Math.max(0, Math.min(1, island.player.position / island.player.length)) : 0
        Behavior on width { NumberAnimation { duration: 1000 } }
    }

    transformOrigin: Item.Top
    scale: tap.pressed ? 0.95 : tap.containsMouse ? 1.05 : 1
    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (island.player) island.player.togglePlaying() }
}
