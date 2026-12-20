import QtQuick
import QtQuick.Shapes
import Quickshell
import "pages"

Rectangle {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null

    signal close()

    // ============================================================
    //  ЦВЕТА (все из темы: background, surface, accent и т.д.)
    // ============================================================

    // Источник: themeManager.colors (реактивно следует за темой).
    // Запасной вариант: переданный theme.
    readonly property var c: themeManager && themeManager.colors ? themeManager.colors
                           : (theme && theme.colors ? theme.colors : ({}))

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

    // Рамка вокруг поля настроек: тот же background, но темнее
    readonly property int framePad: 6
    readonly property color cFrame: Qt.tint(root.cBg, Qt.rgba(0, 0, 0, 0.45))

    // Окно: тёмная рамка, внутри поле настроек цвета background темы
    color: cFrame

    // ============================================================
    //  СОСТОЯНИЕ
    // ============================================================

    property string page: "personalization"

    readonly property var pages: [
        { key: "personalization", icon: "themes", title: "Персонализация", subtitle: "Тема и внешний вид" },
        { key: "island",          icon: "island", title: "Остров",         subtitle: "Динамический остров" }
    ]

    readonly property int pageIndex: {
        for (var i = 0; i < pages.length; i++) {
            if (pages[i].key === page)
                return i
        }
        return 0
    }

    // ---- вкладки сайдбара ----
    readonly property int tabH: 38
    readonly property int tabGap: 4
    readonly property int tabPitch: tabH + tabGap

    // Относительная яркость цвета (WCAG) и контраст двух цветов
    function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    function lum(col) { return 0.2126 * lin(col.r) + 0.7152 * lin(col.g) + 0.0722 * lin(col.b) }
    function contrast(a, b) {
        var la = lum(a), lb = lum(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    // Цвет текста и иконки на выделенной заливке: обычный цвет текста темы,
    // а если он плохо читается на заливке, то чёрный (на очень тёмной заливке белый)
    readonly property color onSelected: {
        if (contrast(cText, cSelected) >= 3.5)
            return cText
        return lum(cSelected) > 0.4 ? "#000000" : "#FFFFFF"
    }

    readonly property var currentPage: {
        for (var i = 0; i < pages.length; i++) {
            if (pages[i].key === page)
                return pages[i]
        }
        return pages[0]
    }

    // ---- поиск ----
    property bool searchOpen: false
    property string query: ""
    readonly property bool searching: searchOpen && query.trim().length > 0

    // Строки страниц, по которым тоже ищем
    // Сюда добавляйте {title, desc, page, icon} по мере появления настроек на страницах
    readonly property var settingEntries: []

    readonly property var searchIndex: {
        var out = []
        for (var i = 0; i < pages.length; i++)
            out.push({ type: "page", title: pages[i].title, desc: pages[i].subtitle, page: pages[i].key, icon: pages[i].icon })
        for (var k = 0; k < settingEntries.length; k++)
            out.push({ type: "setting", title: settingEntries[k].title, desc: settingEntries[k].desc,
                       page: settingEntries[k].page, icon: settingEntries[k].icon })
        return out
    }

    readonly property var searchResults: {
        var q = query.trim().toLowerCase()
        if (q.length === 0)
            return []
        var out = []
        for (var i = 0; i < searchIndex.length; i++) {
            var e = searchIndex[i]
            if (e.title.toLowerCase().indexOf(q) !== -1 || e.desc.toLowerCase().indexOf(q) !== -1)
                out.push(e)
        }
        return out
    }

    function openSearch() {
        root.searchOpen = true
        Qt.callLater(function () { searchInput.forceActiveFocus() })
    }

    function closeSearch() {
        root.searchOpen = false
        root.query = ""
        searchInput.text = ""
        root.forceActiveFocus()
    }

    function activateResult(e) {
        root.click()
        root.page = e.page
        root.closeSearch()
    }

    function click() {
        if (root.soundManager)
            root.soundManager.play("click.wav")
    }

    focus: true
    Keys.onEscapePressed: {
        if (root.searchOpen)
            root.closeSearch()
        else
            root.close()
    }
    Component.onCompleted: root.forceActiveFocus()

    // ============================================================
    //  МЕЛКИЕ КОМПОНЕНТЫ
    // ============================================================

    // Иконка вкладки (векторная, цвет задаётся tint). Сетка 24x24
    component TabIcon: Item {
        id: ic
        property string kind: "settings"
        property color tint: "white"

        width: 18
        height: 18

        Item {
            width: 24
            height: 24
            scale: ic.width / 24
            transformOrigin: Item.TopLeft

            // Лупа
            Shape {
                anchors.fill: parent
                visible: ic.kind === "search"
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: ic.tint
                    strokeWidth: 1.5
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M4.5 11 a6.5 6.5 0 1 1 13 0 a6.5 6.5 0 1 1 -13 0 M16.2 16.2 L20.5 20.5" }
                }
            }

            // Остров (капсула сверху)
            Shape {
                anchors.fill: parent
                visible: ic.kind === "island"
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: ic.tint
                    strokeWidth: 1.5
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M8 8 H16 a3 3 0 0 1 0 6 H8 a3 3 0 0 1 0 -6 Z M7 18.5 H17" }
                }
            }

            // Палитра
            Shape {
                anchors.fill: parent
                visible: ic.kind === "themes"
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: ic.tint
                    strokeWidth: 1.5
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M12 3 a9 9 0 1 0 0 18 c1.5 0 2 -1 1.5 -2.2 c-0.5 -1.2 0.2 -2.3 1.5 -2.3 H17 "
                            + "a4 4 0 0 0 4 -4 c0 -5 -4 -9.5 -9 -9.5 Z"
                    }
                }
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: ic.tint
                    PathSvg { path: "M6.8 11 a1.2 1.2 0 1 1 2.4 0 a1.2 1.2 0 1 1 -2.4 0 Z" }
                    PathSvg { path: "M10.8 7.5 a1.2 1.2 0 1 1 2.4 0 a1.2 1.2 0 1 1 -2.4 0 Z" }
                    PathSvg { path: "M14.8 9.5 a1.2 1.2 0 1 1 2.4 0 a1.2 1.2 0 1 1 -2.4 0 Z" }
                }
            }
        }
    }

    // Вкладка сайдбара. Заливка выбранной вкладки общая (hl в сайдбаре) и
    // плавно переезжает; цвет вкладки смешивается по тому, насколько
    // заливка сейчас находится под ней
    component NavItem: Item {
        id: nav
        property string label: ""
        property string icon: "settings"
        property int tabIndex: 0
        property real hlY: 0     // текущее положение общей заливки
        property real overlap: Math.max(0, 1 - Math.abs(nav.hlY - nav.y) / root.tabPitch)
        readonly property color fg: Qt.tint(navMouse.containsMouse ? root.cText : root.cText2,
            Qt.rgba(root.onSelected.r, root.onSelected.g, root.onSelected.b, nav.overlap))
        signal activated()

        y: tabIndex * root.tabPitch
        width: parent ? parent.width : 0
        height: root.tabH

        // Подсветка при наведении (для невыбранных)
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: root.cHover
            opacity: navMouse.containsMouse ? (1 - nav.overlap) : 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        TabIcon {
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            kind: nav.icon
            tint: nav.fg
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 42
            text: nav.label
            font.pixelSize: 13
            font.weight: Font.Medium
            color: nav.fg
        }

        MouseArea {
            id: navMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nav.activated()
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
        color: "transparent"

        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // Заголовок вместо иконки
        Text {
            id: brand
            x: 18
            y: 20
            text: "Nyx Shell"
            font.pixelSize: 16
            font.weight: Font.DemiBold
            color: root.cText
        }

        // Кнопка поиска справа от названия
        Rectangle {
            id: searchBtn
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 14
            width: 30
            height: 30
            radius: 9
            color: root.searchOpen ? root.cSelected : (searchBtnMouse.containsMouse ? root.cHover : "transparent")
            Behavior on color { ColorAnimation { duration: 160 } }

            TabIcon {
                anchors.centerIn: parent
                width: 16
                height: 16
                kind: "search"
                tint: root.searchOpen ? root.onSelected : (searchBtnMouse.containsMouse ? root.cText : root.cText2)
            }

            MouseArea {
                id: searchBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.click()
                    if (root.searchOpen)
                        root.closeSearch()
                    else
                        root.openSearch()
                }
            }
        }

        Item {
            id: tabs
            anchors.top: brand.bottom
            anchors.topMargin: 22
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            height: root.pages.length * root.tabPitch - root.tabGap

            // Общая заливка выбранной вкладки: переезжает к новой вкладке
            Rectangle {
                id: hl
                width: parent.width
                height: root.tabH
                radius: 10
                color: root.cSelected
                y: root.pageIndex * root.tabPitch

                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }

            Repeater {
                model: root.pages
                delegate: NavItem {
                    required property var modelData
                    required property int index
                    tabIndex: index
                    hlY: hl.y
                    label: modelData.title
                    icon: modelData.icon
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

    // Поле настроек: светлее рамки, с отступом по краям окна
    Rectangle {
        id: field
        anchors.left: sidebar.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: root.framePad
        anchors.leftMargin: 0
        radius: Math.max(0, root.radius - root.framePad)
        color: root.cBg
    }

    Item {
        id: content
        anchors.fill: field
        anchors.margins: 28

        Column {
            id: header
            width: parent.width
            spacing: 2

            Text {
                text: root.searching ? "Поиск" : root.currentPage.title
                font.pixelSize: 22
                font.weight: Font.DemiBold
                color: root.cText
            }
            Text {
                text: root.searching ? (root.searchResults.length > 0 ? "Найдено: " + root.searchResults.length : "Ничего не найдено") : root.currentPage.subtitle
                font.pixelSize: 12
                color: root.cText2
            }
        }

        // Строка поиска (раскрывается справа от заголовка)
        Rectangle {
            id: searchBox
            anchors.right: parent.right
            y: 2
            height: 34
            width: root.searchOpen ? Math.min(300, parent.width * 0.5) : 0
            visible: root.searchOpen || width > 1
            opacity: root.searchOpen ? 1 : 0
            clip: true
            radius: 10
            color: root.cSurface
            border.width: 1
            border.color: searchInput.activeFocus ? root.cAccent : root.cBorder

            Behavior on width   { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            TabIcon {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                height: 15
                kind: "search"
                tint: root.cText2
            }

            TextInput {
                id: searchInput
                x: 34
                width: parent.width - 46
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: 13
                color: root.cText
                selectionColor: root.cAccent
                selectedTextColor: root.cBg
                clip: true
                onTextChanged: root.query = text
                Keys.onEscapePressed: root.closeSearch()
                Keys.onReturnPressed: {
                    if (root.searchResults.length > 0)
                        root.activateResult(root.searchResults[0])
                }

                Text {
                    visible: searchInput.text.length === 0
                    text: "Поиск по настройкам"
                    font.pixelSize: 13
                    color: root.cText2
                    opacity: 0.7
                }
            }
        }

        // Результаты поиска вместо страницы
        ListView {
            id: resultsList
            anchors.top: header.bottom
            anchors.topMargin: 20
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            visible: root.searching
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: root.searchResults

            delegate: Rectangle {
                id: res
                required property var modelData

                width: resultsList.width
                height: 48
                radius: 10
                color: resMouse.containsMouse ? root.cHover : root.cSurface
                border.width: 1
                border.color: root.cBorder
                Behavior on color { ColorAnimation { duration: 140 } }

                TabIcon {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    kind: res.modelData.icon
                    tint: resMouse.containsMouse ? root.cAccent : root.cText2
                }

                Column {
                    x: 42
                    width: parent.width - 58
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: res.modelData.title
                        font.pixelSize: 13
                        color: root.cText
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: res.modelData.desc
                        font.pixelSize: 11
                        color: root.cText2
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: resMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activateResult(res.modelData)
                }
            }
        }

        // Страница создаётся только на время просмотра
        Loader {
            id: pageLoader
            visible: !root.searching
            anchors.top: header.bottom
            anchors.topMargin: 20
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            asynchronous: true
            opacity: 0      // страница появляется только через fadeIn, без вспышки

            sourceComponent: root.page === "island" ? islandPage
                           : personalizationPage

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
    //  СТРАНИЦЫ (содержимое лежит в pages/)
    // ============================================================

    Component {
        id: personalizationPage
        Personalization { ui: root }
    }

    Component {
        id: islandPage
        Island { ui: root }
    }
}
