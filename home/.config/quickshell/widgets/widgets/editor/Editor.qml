import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.ui

// Полноэкранный слой: сетка, направляющие, рамки виджетов и меню
PanelWindow {
    id: editor
    required property var modelData
    property var store: null
    readonly property bool hasDock: modelData.name === store.dockScreen
    property bool shown: false
    readonly property bool up: shown && store.opened
    readonly property var ghost: store.ghost && store.ghost.screen === modelData.name ? store.ghost : null
    Component.onCompleted: Qt.callLater(() => editor.shown = true)

    screen: modelData
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: store.opened ? null : noInput
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: store.opened && hasDock ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "nyx-widget-editor"
    Region { id: noInput }

    Item {
        id: canvas
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(e) {
            const s = editor.store
            const it = s.selected
            const d = e.modifiers & Qt.ShiftModifier ? 1 : (s.gridSize || 10)
            const move = (dx, dy) => {
                if (it && !it.locked) s.place(it.id, it.x + dx, it.y + dy, it.w, it.h)
            }
            if (e.key === Qt.Key_Escape) {
                if (s.selectedId) s.selectedId = ""
                else s.opened = false
            }
            else if (e.key === Qt.Key_Delete && it) s.remove(it.id)
            else if (e.key === Qt.Key_Left) move(-d, 0)
            else if (e.key === Qt.Key_Right) move(d, 0)
            else if (e.key === Qt.Key_Up) move(0, -d)
            else if (e.key === Qt.Key_Down) move(0, d)
            else return
            e.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            // в светлой теме вуаль белая, в тёмной чёрная; к нижней панели гуще, сверху рабочий стол виден лучше
            gradient: Gradient {
                GradientStop { position: 0; color: editor.store.light ? "#80FFFFFF" : "#66000000" }
                GradientStop { position: 0.6; color: editor.store.light ? "#99FFFFFF" : "#73000000" }
                GradientStop { position: 1; color: editor.store.light ? "#CCFFFFFF" : "#a6000000" }
            }
            opacity: editor.up ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        }

        // Точечная сетка: одна маленькая плитка, повторённая видеокартой
        Image {
            readonly property int cell: editor.store.gridSize
            readonly property string dot: String(editor.store.cText).replace("#", "%23")
            anchors.fill: parent
            visible: cell > 0 && opacity > 0
            fillMode: Image.Tile
            horizontalAlignment: Image.AlignLeft
            verticalAlignment: Image.AlignTop
            // точка в углу плитки, поэтому по четверти в каждом из четырёх углов
            source: cell > 0 ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='" + cell + "' height='" + cell + "' fill='" + dot + "'>"
                    + "<circle cx='0' cy='0' r='1.6'/><circle cx='" + cell + "' cy='0' r='1.6'/><circle cx='0' cy='" + cell + "' r='1.6'/><circle cx='" + cell + "' cy='" + cell + "' r='1.6'/></svg>" : ""
            opacity: !editor.up ? 0 : editor.store.draggingId ? (editor.store.light ? 0.6 : 0.35) : (editor.store.light ? 0.25 : 0.1)
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }

        MouseArea { anchors.fill: parent; onClicked: editor.store.selectedId = "" }

        // оси экрана видны во время перетаскивания и загораются при захвате
        Rectangle {
            readonly property bool hit: !!editor.ghost && editor.ghost.gx === parent.width / 2
            x: Math.round(parent.width / 2); width: hit ? 2 : 1; height: parent.height
            color: hit ? editor.store.cAccent : editor.store.cText
            opacity: !editor.store.draggingId ? 0 : hit ? 1 : 0.14
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }
        Rectangle {
            readonly property bool hit: !!editor.ghost && editor.ghost.gy === parent.height / 2
            y: Math.round(parent.height / 2); height: hit ? 2 : 1; width: parent.width
            color: hit ? editor.store.cAccent : editor.store.cText
            opacity: !editor.store.draggingId ? 0 : hit ? 1 : 0.14
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        // Место, куда встанет виджет
        Rectangle {
            visible: !!editor.ghost
            x: editor.ghost ? editor.ghost.x : 0
            y: editor.ghost ? editor.ghost.y : 0
            width: editor.ghost ? editor.ghost.w : 0
            height: editor.ghost ? editor.ghost.h : 0
            radius: 28
            color: Qt.alpha(editor.store.cAccent, 0.12)
            border { width: 1; color: Qt.alpha(editor.store.cAccent, 0.7) }
            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: !!editor.ghost && editor.ghost.gx >= 0
            x: visible ? Math.round(editor.ghost.gx) : 0
            width: 1; height: parent.height
            color: editor.store.cAccent
        }
        Rectangle {
            visible: !!editor.ghost && editor.ghost.gy >= 0
            y: visible ? Math.round(editor.ghost.gy) : 0
            height: 1; width: parent.width
            color: editor.store.cAccent
        }

        // Отдельный слой: z выбранного виджета действует только внутри него,
        // поэтому меню всегда остаётся сверху
        Item {
            anchors.fill: parent
            Repeater {
                model: editor.store.idModel
                WidgetFrame { store: editor.store; surface: canvas; screenName: editor.modelData.name; up: editor.up }
            }
        }

        // подсказка по управлению: клавиши отдельными «кнопками»
        Item {
            visible: editor.hasDock
            anchors.horizontalCenter: parent.horizontalCenter
            y: editor.up ? 20 : -60
            Behavior on y { NumberAnimation { duration: 460; easing.type: Easing.OutBack } }
            width: keys.width + 24; height: 40
            Surface { anchors.fill: parent; radius: 20; color: editor.store.cBg; line: editor.store.pal.line }
            Row {
                id: keys
                anchors.centerIn: parent
                spacing: 14
                Repeater {
                    model: [["← ↑ → ↓", "сдвиг"], ["Shift", "без прилипания"], ["Del", "удалить"], ["Esc", "закрыть"]]
                    Row {
                        id: hintItem
                        required property var modelData
                        spacing: 6
                        Rectangle {
                            width: cap.implicitWidth + 14; height: 22; radius: 7
                            color: editor.store.pal.hover
                            Text { id: cap; anchors.centerIn: parent; text: hintItem.modelData[0]; color: editor.store.cText; font { pixelSize: 11; weight: Font.DemiBold } }
                        }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: hintItem.modelData[1]; color: editor.store.cDim; font.pixelSize: 11 }
                    }
                }
            }
        }

        Dock {
            id: dock
            visible: editor.hasDock
            store: editor.store
            up: editor.up
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            anchors.horizontalCenter: parent.horizontalCenter
            // во время перетаскивания уезжает за край
            property real away: editor.store.draggingId ? height + 24 : 0
            Behavior on away { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            transform: Translate { y: dock.away }
        }

        // объявлен после панели, поэтому всегда поверх неё
        Inspector {
            store: editor.store
            up: editor.up
            screenName: editor.modelData.name
            bottomSpace: editor.hasDock ? dock.height + 32 : 16
        }
    }
}
