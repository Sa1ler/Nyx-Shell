import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    // ── то, что приходит из shell.qml ──
    property var theme
    property var themeManager
    property var soundManager
    property var settingsManager

    // ── настройки ──
    property int panelWidth: 380
    property int cornerRadius: 24
    property int padding: 16
    property int animDuration: 320

    // ── цвета: единственное место, где панель читает тему ──
    // Подставь реальные поля из theme (как в DynamicIsland)
    readonly property color colBg:     theme ? theme.background : "#1e1e2e"
    readonly property color colBorder: theme ? theme.border     : "#33ffffff"

    // ── состояние ──
    property bool open: false
    property real progress: 0

    Behavior on progress {
        NumberAnimation {
            duration: root.animDuration
            easing.type: Easing.OutCubic
        }
    }

    function openPanel()  { open = true;  progress = 1 }
    function closePanel() { open = false; progress = 0 }
    function toggle()     { open ? closePanel() : openPanel() }

    // единая точка входа для IPC; режимы добавим позже
    function toggleByName(mode) {
        switch (mode) {
        case "":
        case "panel":
        default:
            toggle()
        }
    }
    function closeByName(mode) { closePanel() }

    visible: open || progress > 0.001

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "nyx-controlcenter"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive
                                      : WlrKeyboardFocus.None

    onOpenChanged: if (open) scope.forceActiveFocus()

    default property alias content: contentColumn.data

    FocusScope {
        id: scope
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: root.closePanel()

        MouseArea {
            anchors.fill: parent
            onClicked: root.closePanel()
        }

        Rectangle {
            id: card
            width: root.panelWidth
            height: parent.height
            x: parent.width - width * root.progress
            color: root.colBg

            radius: 0
            topLeftRadius: root.cornerRadius
            bottomLeftRadius: root.cornerRadius

            border.width: 1
            border.color: root.colBorder

            MouseArea { anchors.fill: parent }

            Column {
                id: contentColumn
                anchors.fill: parent
                anchors.margins: root.padding
                spacing: 12
            }
        }
    }
}