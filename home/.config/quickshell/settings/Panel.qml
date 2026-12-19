import QtQuick
import Qt.labs.folderlistmodel
import Quickshell

Rectangle {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null

    signal close()

    // ============================================================
    //  ЦВЕТА (из темы, меняются плавно, как рамка острова)
    // ============================================================

    readonly property var c: theme && theme.colors ? theme.colors : ({})

    property color cBg: root.c.background || "#0E1217"
    property color cSurface: root.c.surface || "#1A1F26"
    property color cHover: root.c.surfaceHover || "#252C36"
    property color cSelected: root.c.surfaceSelected || "#2C3A50"
    property color cAccent: root.c.accent || "#5B9BFF"
    property color cText: root.c.text || "#F0F4F8"
    property color cText2: root.c.textSecondary || "#9AA9B9"
    property color cBorder: root.c.border || "#2A323D"
    property color cSep: root.c.separator || "#262E38"

    Behavior on cBg       { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cSurface  { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cHover    { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cSelected { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cAccent   { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cText     { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cText2    { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cBorder   { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }
    Behavior on cSep      { ColorAnimation { duration: 400; easing.type: Easing.OutQuad } }

    color: cBg

    // ============================================================
    //  СОСТОЯНИЕ
    // ============================================================

    property string page: "settings"

    readonly property var pages: [
        { key: "settings", title: "Настройки", subtitle: "Общие параметры системы" },
        { key: "sounds",   title: "Звуки",     subtitle: "Звуки интерфейса" },
        { key: "themes",   title: "Темы",      subtitle: "Цветовая схема всей системы" }
    ]

    readonly property var currentPage: {
        for (var i = 0; i < pages.length; i++) {
            if (pages[i].key === page)
                return pages[i]
        }
        return pages[0]
    }

    function click() {
        if (root.soundManager)
            root.soundManager.play("click.wav")
    }

    focus: true
    Keys.onEscapePressed: root.close()
    Component.onCompleted: root.forceActiveFocus()

    // ============================================================
    //  МЕЛКИЕ КОМПОНЕНТЫ
    // ============================================================

    // Пункт боковой панели: акцентная «пилюля» слева, как в Workspaces
    component NavItem: Item {
        id: nav
        property string label: ""
        property bool selected: false
        signal activated()

        width: parent ? parent.width : 0
        height: 40

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: nav.selected ? root.cSelected : (navMouse.containsMouse ? root.cHover : "transparent")
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 8
            width: 4
            height: nav.selected ? 18 : (navMouse.containsMouse ? 10 : 6)
            radius: 2
            color: nav.selected ? root.cAccent : root.cText2
            opacity: nav.selected ? 1 : (navMouse.containsMouse ? 0.9 : 0.4)
            Behavior on height  { NumberAnimation { duration: 180; easing.type: Easing.OutQuart } }
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 24
            text: nav.label
            font.pixelSize: 14
            font.weight: nav.selected ? Font.DemiBold : Font.Normal
            color: nav.selected ? root.cText : root.cText2
        }

        MouseArea {
            id: navMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nav.activated()
        }
    }

    // Переключатель
    component Toggle: Rectangle {
        id: tg
        property bool checked: false
        signal toggled()

        width: 42
        height: 24
        radius: 12
        color: tg.checked ? root.cAccent : root.cHover
        border.width: 1
        border.color: tg.checked ? root.cAccent : root.cBorder
        Behavior on color { ColorAnimation { duration: 160 } }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            y: 3
            x: tg.checked ? parent.width - width - 3 : 3
            color: tg.checked ? root.cBg : root.cText2
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tg.toggled()
        }
    }

    // Карточка-строка настройки
    component SettingRow: Rectangle {
        id: row
        property string title: ""
        property string description: ""
        default property alias control: controlSlot.data

        width: parent ? parent.width : 0
        height: 64
        radius: 12
        color: root.cSurface
        border.width: 1
        border.color: root.cBorder

        Column {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.right: controlSlot.left
            anchors.rightMargin: 12
            spacing: 2

            Text {
                width: parent.width
                text: row.title
                font.pixelSize: 14
                color: root.cText
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: row.description.length > 0
                text: row.description
                font.pixelSize: 12
                color: root.cText2
                elide: Text.ElideRight
            }
        }

        Item {
            id: controlSlot
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 16
            width: childrenRect.width
            height: childrenRect.height
        }
    }

    // ============================================================
    //  БОКОВАЯ ПАНЕЛЬ
    // ============================================================

    Rectangle {
        id: sidebar
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 210
        color: root.cSurface

        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: root.cSep
        }

        Row {
            id: brand
            x: 16
            y: 18
            spacing: 10

            Image {
                width: 28
                height: 28
                fillMode: Image.PreserveAspectFit
                source: "file://" + Quickshell.shellDir + "/../assets/icons/Nyx-Logo.png"
                sourceSize.width: 56      // декодируем в нужном размере, без лишней памяти
                sourceSize.height: 56
                asynchronous: true
                cache: false
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Nyx"
                font.pixelSize: 18
                font.weight: Font.Bold
                color: root.cText
            }
        }

        Column {
            anchors.top: brand.bottom
            anchors.topMargin: 22
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 4

            Repeater {
                model: root.pages
                delegate: NavItem {
                    required property var modelData
                    label: modelData.title
                    selected: root.page === modelData.key
                    onActivated: {
                        if (root.page === modelData.key)
                            return
                        root.click()
                        root.page = modelData.key
                    }
                }
            }
        }

        Text {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            x: 18
            text: "Esc — закрыть"
            font.pixelSize: 11
            color: root.cText2
            opacity: 0.6
        }
    }

    // ============================================================
    //  КОНТЕНТ
    // ============================================================

    Item {
        id: content
        anchors.left: sidebar.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 28

        Column {
            id: header
            width: parent.width
            spacing: 2

            Text {
                text: root.currentPage.title
                font.pixelSize: 24
                font.weight: Font.Bold
                color: root.cText
            }
            Text {
                text: root.currentPage.subtitle
                font.pixelSize: 13
                color: root.cText2
            }
        }

        // Страница создаётся только на время просмотра
        Loader {
            id: pageLoader
            anchors.top: header.bottom
            anchors.topMargin: 20
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            asynchronous: true

            sourceComponent: root.page === "themes" ? themesPage
                           : root.page === "sounds" ? soundsPage
                           : settingsPage

            onLoaded: fadeIn.restart()
            NumberAnimation {
                id: fadeIn
                target: pageLoader
                property: "opacity"
                from: 0
                to: 1
                duration: 180
                easing.type: Easing.OutQuad
            }
        }
    }

    // ============================================================
    //  СТРАНИЦА: НАСТРОЙКИ
    // ============================================================

    Component {
        id: settingsPage

        Flickable {
            contentHeight: col.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: col
                width: parent.width
                spacing: 10

                SettingRow {
                    title: "Синхронизировать тему с ski"
                    description: "Менять тему файлового менеджера вместе с темой системы"
                    visible: root.themeManager !== null

                    Toggle {
                        checked: root.themeManager ? root.themeManager.syncSki : false
                        onToggled: {
                            root.click()
                            if (root.themeManager)
                                root.themeManager.syncSki = !root.themeManager.syncSki
                        }
                    }
                }

                SettingRow {
                    title: "Текущая тема"
                    description: root.theme && root.theme.file ? root.theme.file : ""

                    Text {
                        text: root.theme && root.theme.name ? root.theme.name : ""
                        font.pixelSize: 14
                        color: root.cAccent
                    }
                }
            }
        }
    }

    // ============================================================
    //  СТРАНИЦА: ЗВУКИ
    // ============================================================

    Component {
        id: soundsPage

        ListView {
            id: soundList
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds

            model: FolderListModel {
                folder: "file://" + Quickshell.shellDir + "/../assets/sounds"
                nameFilters: ["*.wav"]
                showDirs: false
                sortField: FolderListModel.Name
            }

            delegate: Rectangle {
                id: snd
                required property string fileName
                required property string fileBaseName

                width: soundList.width
                height: 44
                radius: 10
                color: sndMouse.containsMouse ? root.cHover : root.cSurface
                border.width: 1
                border.color: root.cBorder
                Behavior on color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 16
                    text: snd.fileBaseName
                    font.pixelSize: 14
                    color: root.cText
                }

                // Треугольник «воспроизвести»
                Canvas {
                    id: playIcon
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    width: 12
                    height: 14
                    property color fill: sndMouse.containsMouse ? root.cAccent : root.cText2
                    onFillChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        ctx.fillStyle = fill
                        ctx.beginPath()
                        ctx.moveTo(0, 0)
                        ctx.lineTo(width, height / 2)
                        ctx.lineTo(0, height)
                        ctx.closePath()
                        ctx.fill()
                    }
                }

                MouseArea {
                    id: sndMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.soundManager)
                            root.soundManager.play(snd.fileName)
                    }
                }
            }
        }
    }

    // ============================================================
    //  СТРАНИЦА: ТЕМЫ
    // ============================================================

    Component {
        id: themesPage

        Flickable {
            contentHeight: flow.height + 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: flow
                width: parent.width
                spacing: 12

                readonly property int cols: Math.max(1, Math.floor((width + spacing) / 200))
                readonly property real cardWidth: (width - (cols - 1) * spacing) / cols

                Repeater {
                    model: root.themeManager ? root.themeManager.themes : []

                    delegate: Rectangle {
                        id: card
                        required property var modelData

                        readonly property var tc: card.modelData.colors
                        readonly property bool selected: root.themeManager !== null
                            && root.themeManager.currentTheme === card.modelData.file

                        width: flow.cardWidth
                        height: 104
                        radius: 14
                        color: card.tc.background
                        border.width: card.selected ? 2 : 1
                        border.color: card.selected ? root.cAccent
                                    : (cardMouse.containsMouse ? root.cText2 : root.cBorder)
                        scale: cardMouse.containsMouse ? 1.02 : 1.0

                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        // Название в цветах самой темы: так видно, как она выглядит
                        Text {
                            x: 14
                            y: 14
                            width: parent.width - 28
                            text: card.modelData.name
                            elide: Text.ElideRight
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: card.tc.text
                        }

                        Row {
                            x: 14
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 14
                            spacing: 8

                            Repeater {
                                model: [card.tc.surface, card.tc.accent, card.tc.textSecondary, card.tc.border]
                                delegate: Rectangle {
                                    required property color modelData
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: modelData
                                    border.width: 1
                                    border.color: card.tc.border
                                }
                            }
                        }

                        // Отметка выбранной темы
                        Rectangle {
                            visible: card.selected
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 12
                            width: 8
                            height: 8
                            radius: 4
                            color: root.cAccent
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (card.selected)
                                    return
                                root.click()
                                root.themeManager.loadTheme(card.modelData.file)
                            }
                        }
                    }
                }
            }
        }
    }
}
