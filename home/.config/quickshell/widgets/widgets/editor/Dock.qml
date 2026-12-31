import QtQuick
import qs.ui
import qs.views

// Нижняя панель: только добавление виджетов и общие настройки
Item {
    id: dock
    property var store: null
    property bool up: false
    readonly property var pal: store.pal

    width: row.width + 24
    height: row.height + 24
    opacity: up ? 1 : 0
    scale: up ? 1 : 0.92
    property real rise: up ? 0 : 48
    Behavior on rise { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
    transformOrigin: Item.Bottom
    Behavior on opacity { NumberAnimation { duration: 240 } }
    Behavior on scale { NumberAnimation { duration: 440; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }

    Surface { anchors.fill: parent; radius: 28; color: dock.store.cBg; line: dock.pal.line; transform: Translate { y: dock.rise } }
    MouseArea { anchors.fill: parent }

    Row {
        id: row
        x: 12; y: 12 + dock.rise
        spacing: 12

        Repeater {
            model: dock.store.catalog.filter(c => c.type !== "block" && c.variants[0].id !== "blank")
            Rectangle {
                id: tile
                required property var modelData
                required property int index
                // плитки всплывают по очереди
                property real appear: dock.up ? 1 : 0
                Behavior on appear {
                    SequentialAnimation {
                        PauseAnimation { duration: dock.up ? 70 + tile.index * 45 : 0 }
                        NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
                    }
                }
                opacity: appear
                transform: Translate { y: (1 - tile.appear) * 22 - (area.containsMouse ? 4 : 0); Behavior on y { enabled: tile.appear === 1; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } }
                readonly property var variant: modelData.variants[0]
                width: 144; height: 112; radius: 20
                border { width: 1; color: area.containsMouse ? Qt.alpha(dock.pal.accent, 0.6) : "transparent" }
                readonly property int count: dock.store.items.filter(i => i.type === modelData.type).length
                color: area.containsMouse ? dock.pal.hover : dock.pal.fill
                scale: area.pressed ? 0.95 : 1
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                WidgetView {
                    store: dock.store
                    width: tile.variant.w; height: tile.variant.h
                    scale: Math.min(108 / width, 66 / height)
                    x: (tile.width - width) / 2
                    y: 44 - height / 2 - (area.containsMouse ? 3 : 0)
                    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    cfg: ({ type: tile.modelData.type, variant: tile.variant.id, options: dock.store.defaults(tile.variant),
                            opacity: tile.variant.id === "blank" ? 1 : 0, radius: 28 })
                }
                Text {
                    anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
                    text: tile.modelData.title
                    color: dock.pal.text
                    font { pixelSize: 12; weight: Font.DemiBold }
                }
                // сколько таких уже на столе
                Text {
                    anchors { left: parent.left; top: parent.top; margins: 9 }
                    visible: tile.count > 0
                    text: tile.count
                    color: dock.pal.dim
                    font { pixelSize: 11; weight: Font.DemiBold }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 8 }
                    width: 22; height: 22; radius: 11
                    color: dock.pal.accent
                    scale: area.containsMouse ? 1 : 0
                    rotation: area.containsMouse ? 0 : -90
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Behavior on rotation { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "+"; color: dock.pal.ink; font { pixelSize: 16; weight: Font.DemiBold } }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dock.store.add(tile.modelData.type)
                }
            }
        }

        Rectangle { width: 1; height: 112; color: dock.pal.line }

        Column {
            width: 300
            spacing: 6
            Tabs {
                width: parent.width; pal: dock.pal
                values: ["Без сетки", "10", "20", "40"]
                current: dock.store.gridSize ? String(dock.store.gridSize) : values[0]
                onPicked: value => { dock.store.click(); dock.store.gridSize = Number(value) || 0 }
            }
            SwitchRow {
                width: parent.width; pal: dock.pal; label: "Виджеты на столе"
                checked: !dock.store.hiddenAll
                onClicked: { dock.store.play("switch.wav"); dock.store.hiddenAll = !dock.store.hiddenAll }
            }
            Chip {
                width: parent.width; pal: dock.pal; label: "Готово"; highlighted: true
                onClicked: dock.store.opened = false
            }
        }
    }
}
