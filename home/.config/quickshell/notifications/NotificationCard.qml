import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: root

    required property int nid
    required property string appName
    required property string appIcon
    required property string desktopEntry
    required property string summary
    required property string body
    required property string image
    required property int urgency      // 0 low, 1 normal, 2 critical
    required property int timeout      // мс, 0 = не гаснет
    required property bool closing     // true -> играем выход и просим удалить строку

    property var ui
    property var actions: []

    signal dismissRequested()          // пользователь/таймер хочет закрыть
    signal removed()                   // анимация выхода закончена, строку можно удалять

    readonly property bool critical: urgency === 2
    readonly property color tone: critical ? ui.critical : ui.accent
    readonly property var extraActions: actions.filter(a => a.identifier !== "default")

    // 12 px промежутка между карточками входят в высоту делегата и схлопываются вместе с ней
    readonly property real gap: 12
    property real collapse: 1          // 1 -> полная высота, 0 -> схлопнута
    property real exitFade: 1

    implicitHeight: (card.implicitHeight + gap) * collapse
    height: implicitHeight

    onClosingChanged: if (closing) exitAnim.start()

    // выход: заезжает обратно вправо, затем схлопывается по высоте
    SequentialAnimation {
        id: exitAnim
        ParallelAnimation {
            NumberAnimation { target: card; property: "x"; to: root.width + 40; duration: 320; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "exitFade"; to: 0; duration: 280; easing.type: Easing.InQuad }
        }
        NumberAnimation { target: root; property: "collapse"; to: 0; duration: 240; easing.type: Easing.OutCubic }
        ScriptAction { script: root.removed() }
    }

    function iconSource() {
        if (appIcon.startsWith("/")) return "file://" + appIcon
        if (appIcon.startsWith("file:") || appIcon.startsWith("image:")) return appIcon
        let p = appIcon ? Quickshell.iconPath(appIcon, true) : ""
        if (!p && desktopEntry) p = Quickshell.iconPath(desktopEntry, true)
        if (!p && appName) p = Quickshell.iconPath(appName.toLowerCase(), true)
        return p
    }

    function activate() {
        for (const a of actions) {
            if (a.identifier === "default") { a.invoke(); break }
        }
        dismissRequested()
    }

    // автозакрытие: пауза при наведении и перетаскивании
    Timer {
        interval: Math.max(root.timeout, 1)
        running: root.timeout > 0 && !root.closing && !hover.hovered && !area.drag.active
        onTriggered: root.dismissRequested()
    }

    Item {
        id: card
        width: parent.width
        implicitHeight: content.implicitHeight + 32

        scale: area.pressed ? 0.985 : (hover.hovered && !root.closing ? 1.01 : 1.0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        // затухание при свайпе вправо и при выходе
        opacity: (1.0 - Math.min(Math.max(x, 0) / root.width, 1.0) * 0.8) * root.exitFade

        // дешёвая тень без размытия и без offscreen-текстур
        Rectangle {
            anchors.fill: bg
            anchors.topMargin: 3
            anchors.bottomMargin: -3
            radius: bg.radius
            color: "black"
            opacity: 0.22
        }

        Rectangle {
            id: bg
            anchors.fill: parent
            radius: ui.radius
            border.width: root.critical ? 1.5 : 1
            border.color: root.critical ? ui.critical : (hover.hovered ? ui.borderHover : ui.border)
            Behavior on border.color { ColorAnimation { duration: 160 } }

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.tint(ui.bg, Qt.alpha(root.tone, root.critical ? 0.18 : 0.10)) }
                GradientStop { position: 0.6; color: ui.bg }
            }
        }

        // ЛКМ: действие по умолчанию/закрыть, ПКМ: закрыть, свайп вправо: закрыть
        MouseArea {
            id: area
            anchors.fill: parent
            enabled: !root.closing
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            drag.target: card
            drag.axis: Drag.XAxis
            drag.minimumX: 0
            drag.maximumX: root.width
            onClicked: m => m.button === Qt.RightButton ? root.dismissRequested() : root.activate()
            onReleased: {
                if (card.x > root.width * 0.3) root.dismissRequested()
                else snapBack.start()
            }
        }
        NumberAnimation { id: snapBack; target: card; property: "x"; to: 0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }

        HoverHandler { id: hover }

        Row {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
            spacing: 12

            // ---------- иконка ----------
            Rectangle {
                id: iconBox
                width: 40; height: 40; radius: 12
                color: Qt.alpha(root.tone, 0.16)

                readonly property bool ready: root.image !== ""
                    ? (photo.item !== null && photo.item.ready)
                    : img.status === Image.Ready

                // иконка приложения: рисуется напрямую, без эффектов
                Image {
                    id: img
                    anchors.fill: parent
                    anchors.margins: 7
                    source: root.image === "" ? root.iconSource() : ""
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                // картинка уведомления (аватар, обложка): маска грузится только для неё
                Loader {
                    id: photo
                    anchors.fill: parent
                    active: root.image !== ""
                    sourceComponent: Item {
                        readonly property bool ready: pimg.status === Image.Ready
                        Image {
                            id: pimg
                            anchors.fill: parent
                            source: root.image
                            sourceSize: Qt.size(80, 80)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            visible: false
                        }
                        Rectangle {
                            id: pmask
                            anchors.fill: parent
                            radius: 12
                            layer.enabled: true
                            visible: false
                        }
                        MultiEffect {
                            anchors.fill: parent
                            source: pimg
                            maskEnabled: true
                            maskSource: pmask
                            visible: pimg.status === Image.Ready
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: !iconBox.ready
                    text: root.critical ? "!" : (root.appName.charAt(0).toUpperCase() || "•")
                    color: root.tone
                    font.family: ui.font
                    font.pixelSize: 18
                    font.bold: true
                }
            }

            Column {
                width: parent.width - iconBox.width - parent.spacing
                spacing: 3

                Item {
                    width: parent.width
                    height: 14

                    Text {
                        anchors { left: parent.left; right: closeBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: root.appName.toUpperCase()
                        color: ui.muted
                        font.family: ui.font
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        font.letterSpacing: 0.9
                        elide: Text.ElideRight
                    }

                    Text {
                        id: closeBtn
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: "✕"
                        color: closeArea.containsMouse ? ui.critical : ui.muted
                        font.pixelSize: 11
                        opacity: hover.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            anchors.margins: -8
                            hoverEnabled: true
                            enabled: !root.closing
                            onClicked: root.dismissRequested()
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: root.summary
                    color: ui.fg
                    font.family: ui.font
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: text !== ""
                    text: root.body
                    textFormat: Text.StyledText
                    color: ui.muted
                    font.family: ui.font
                    font.pixelSize: 12
                    lineHeight: 1.1
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                // кнопки действий создаются, только если они есть
                Loader {
                    width: parent.width
                    active: root.extraActions.length > 0
                    visible: active
                    sourceComponent: Flow {
                        spacing: 6
                        topPadding: 7
                        Repeater {
                            model: root.extraActions
                            delegate: Rectangle {
                                required property var modelData
                                height: 28
                                width: label.implicitWidth + 24
                                radius: 10
                                color: btnArea.pressed ? Qt.alpha(root.tone, 0.38)
                                     : btnArea.containsMouse ? Qt.alpha(root.tone, 0.26)
                                     : Qt.alpha(root.tone, 0.13)
                                border.width: 1
                                border.color: Qt.alpha(root.tone, btnArea.containsMouse ? 0.45 : 0.2)
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: modelData.text
                                    color: root.tone
                                    font.family: ui.font
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: btnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.closing
                                    onClicked: { modelData.invoke(); root.dismissRequested() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}