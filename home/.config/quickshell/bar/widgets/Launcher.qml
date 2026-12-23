import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property var settingsManager: null
    property bool active: false

    signal close()

    // ===== Настройки =====
    readonly property var cfg: settingsManager ? settingsManager.launcher : null
    readonly property int maxResults: cfg ? cfg.maxResults : 20
    readonly property int searchDebounce: cfg ? cfg.searchDebounce : 100
    readonly property bool showIcons: cfg ? cfg.showIcons : true

    // ===== Цвета =====
    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    readonly property color textSecondaryColor: colors ? colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: colors ? colors.textDisabled : "#666666"
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"
    readonly property color borderColor: colors ? colors.border : "#333333"
    readonly property color surfaceHoverColor: colors ? colors.surfaceHover : "#1A1A1A"

    // ===== Появление / исчезновение =====
    // Loader создаёт виджет уже активным, поэтому стартуем со скрытого
    // состояния и включаем на следующем кадре: Behavior отыгрывает вход.
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    // Сдвиг через transform: при anchors.fill свойство y не работает
    transform: Translate {
        y: root.shown ? 0 : -25
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
    }

    // ===== Данные =====
    readonly property var apps: DesktopEntries.applications.values
    readonly property var noRanks: ({})
    property var results: []

    // Индекс приложений: отфильтрованный по noDisplay, отсортированный по имени,
    // с готовым именем в нижнем регистре. Строится один раз при открытии и при
    // изменении списка приложений, а не на каждое нажатие клавиши.
    property var _index: []
    property bool _built: false

    onAppsChanged: {
        if (!_built) return    // первичную сборку делает Component.onCompleted
        buildIndex()
        refilter()
    }

    Component.onCompleted: {
        buildIndex()
        _built = true
        refilter()
        Qt.callLater(function() {
            root.appeared = true
            searchInput.forceActiveFocus()
        })
    }

    function buildIndex() {
        var src = root.apps
        var out = []
        for (var i = 0; i < src.length; i++) {
            var e = src[i]
            if (e.noDisplay) continue
            var name = e.name || ""
            out.push({ e: e, name: name, lower: name.toLowerCase() })
        }
        // Алфавитный порядок вычисляется один раз; позиция в индексе служит
        // критерием при равных оценках, поэтому localeCompare в refilter() не нужен
        out.sort(function(a, b) { return a.name.localeCompare(b.name) })
        root._index = out
    }

    function isSubsequence(sub, str) {
        var i = 0
        for (var j = 0; j < str.length && i < sub.length; j++)
            if (sub.charCodeAt(i) === str.charCodeAt(j)) i++
        return i === sub.length
    }

    function refilter() {
        var idx = root._index
        var q = searchInput.text.toLowerCase().trim()
        var ranks = settingsManager && settingsManager.usageRanks ? settingsManager.usageRanks : root.noRanks
        var list = []

        for (var j = 0; j < idx.length; j++) {
            var item = idx[j]
            var rank = ranks[item.name] || 0
            var score = 0

            if (q === "") {
                score = rank
            } else {
                var n = item.lower
                if (n === q) score = 100000
                else if (n.startsWith(q)) score = 50000
                else if (n.indexOf(q) !== -1) score = 10000
                else if (isSubsequence(q, n)) score = 1000
                else continue
                score += rank * 100
            }
            list.push({ j: j, s: score })
        }

        list.sort(function(a, b) {
            return b.s !== a.s ? b.s - a.s : a.j - b.j
        })

        var count = Math.min(list.length, maxResults)
        var out = []
        for (var k = 0; k < count; k++)
            out.push(idx[list[k].j].e)

        results = out
        appsListView.currentIndex = 0
    }

    Timer {
        id: debounce
        interval: root.searchDebounce
        onTriggered: root.refilter()
    }

    function iconSource(icon) {
        if (!root.showIcons || !icon) return ""
        if (icon.indexOf("/") === 0) return "file://" + icon
        return Quickshell.iconPath(icon, true)
    }

    // Enter раньше, чем сработал debounce: сначала обновить список,
    // иначе запустится приложение из старых результатов
    function flushSearch() {
        if (!debounce.running) return
        debounce.stop()
        refilter()
    }

    function activateIndex(i) {
        if (i < 0 || i >= results.length) return
        var entry = results[i]
        if (settingsManager) settingsManager.bumpAppUsage(entry.name)
        entry.execute()
        if (soundManager) soundManager.play("out.wav")
        close()
    }

    function navigateUp() {
        flushSearch()
        if (appsListView.currentIndex > 0)
            appsListView.currentIndex--
    }

    function navigateDown() {
        flushSearch()
        if (appsListView.currentIndex < appsListView.count - 1)
            appsListView.currentIndex++
    }

    function applyCurrent() {
        flushSearch()
        activateIndex(appsListView.currentIndex)
    }

    // Открыли снова, пока панель ещё не успела выгрузиться
    onActiveChanged: if (active) Qt.callLater(searchInput.forceActiveFocus)

    property point lastMouse: Qt.point(-1, -1)

    // ===== ЧЁРНЫЙ ФОН =====
    Rectangle {
        anchors.fill: parent
        radius: 20
        color: "#000000"

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            anchors.fill: parent
            radius: 20
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            color: "transparent"
        }
    }

    // ===== Поиск =====
    Rectangle {
        id: searchBox
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        height: 48
        radius: 14
        color: "#111111"
        border.width: searchInput.activeFocus ? 2 : 1
        border.color: searchInput.activeFocus ? root.accentColor : root.borderColor

        Behavior on border.color { ColorAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on border.width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        // Свечение при фокусе
        Rectangle {
            anchors.fill: parent
            radius: 14
            color: "transparent"
            border.width: 4
            border.color: root.accentColor
            opacity: searchInput.activeFocus ? 0.2 : 0
            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
        }

        TextInput {
            id: searchInput
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.right: clearBtn.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            color: root.textColor
            font.pixelSize: 15
            clip: true
            selectByMouse: true

            onTextChanged: {
                if (text === "") { debounce.stop(); root.refilter() }
                else debounce.restart()
            }

            Keys.onEscapePressed: function(event) {
                if (text !== "") text = ""
                else root.close()
                event.accepted = true
            }
            Keys.onDownPressed: function(event) {
                root.navigateDown()
                if (root.soundManager) root.soundManager.play("click.wav")
                event.accepted = true
            }
            Keys.onUpPressed: function(event) {
                root.navigateUp()
                if (root.soundManager) root.soundManager.play("click.wav")
                event.accepted = true
            }
            onAccepted: root.applyCurrent()

            Text {
                anchors.fill: parent
                text: "Search apps..."
                color: root.textDisabledColor
                font.pixelSize: 14
                visible: searchInput.text === ""
                verticalAlignment: Text.AlignVCenter
            }
        }

        // Кнопка очистки
        Rectangle {
            id: clearBtn
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 14
            visible: searchInput.text !== ""
            color: clearMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            scale: clearMouse.pressed ? 0.9 : 1.0

            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: "✕"
                color: root.textSecondaryColor
                font.pixelSize: 12
            }

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    searchInput.text = ""
                    searchInput.forceActiveFocus()
                }
            }
        }
    }

    // ===== Список приложений =====
    // Обрезку выполняет сам ListView (clip: true): отдельный clip контейнера
    // и clip у каждого делегата дублировали её на тех же границах
    Item {
        id: listContainer
        anchors.top: searchBox.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 8
        anchors.topMargin: 6

        ListView {
            id: appsListView
            anchors.fill: parent
            clip: true
            // ScriptModel сравнивает списки и не пересоздаёт неизменившиеся делегаты
            model: ScriptModel { values: root.results }
            currentIndex: 0
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            cacheBuffer: 88     // по две строки запаса вместо значения по умолчанию

            highlightFollowsCurrentItem: true
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: height * 0.35
            preferredHighlightEnd: height * 0.65
            highlightMoveDuration: 300
            highlightMoveVelocity: -1

            // === Морфинг-хайлайт ===
            Rectangle {
                id: morphHighlight
                parent: appsListView.contentItem
                z: 0
                visible: appsListView.count > 0 && appsListView.currentIndex >= 0 && opacity > 0.001
                opacity: (appsListView.count > 0 && appsListView.currentIndex >= 0 && appsListView.currentItem !== null) ? 1.0 : 0.0

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                x: 2
                width: appsListView.width - 4
                height: 42
                radius: 12

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.accentColor }
                    GradientStop { position: 1.0; color: Qt.lighter(root.accentColor, 1.15) }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    radius: 14
                    color: "transparent"
                    border.width: 2
                    border.color: root.accentColor
                    opacity: 0.25
                }

                y: (appsListView.currentIndex >= 0 && appsListView.currentItem) ? appsListView.currentItem.y : 0
                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }

                // Блик
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: parent.height * 0.6
                    radius: 12
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.2) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }

            // === Плавные переходы ===
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300; easing.type: Easing.OutQuint }
                NumberAnimation { property: "y"; from: 15; duration: 350; easing.type: Easing.OutQuint }
                NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: 350; easing.type: Easing.OutQuint }
            }

            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 200; easing.type: Easing.InQuint }
                NumberAnimation { property: "scale"; to: 0.95; duration: 200; easing.type: Easing.InQuint }
            }

            displaced: Transition {
                NumberAnimation { properties: "y"; duration: 300; easing.type: Easing.OutQuint }
                NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 }
            }

            move: Transition {
                NumberAnimation { properties: "y"; duration: 300; easing.type: Easing.OutQuint }
                NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 }
            }

            delegate: Item {
                id: delegateRoot

                required property var modelData
                required property int index

                width: ListView.view ? ListView.view.width : 0
                height: 42
                z: 1

                readonly property bool isSelected: index === appsListView.currentIndex
                readonly property bool isHovered: ma.containsMouse && !isSelected
                readonly property string iconPath: root.iconSource(modelData.icon)

                Item {
                    id: delegateContent
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    scale: ma.pressed ? 0.97 : 1.0
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

                    // Подсветка при наведении
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -10
                        radius: 8
                        color: root.surfaceHoverColor
                        opacity: delegateRoot.isHovered ? 0.5 : 0
                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: delegateRoot.isSelected ? 4 : 0
                        spacing: 12
                        Behavior on anchors.leftMargin { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                        // Точка-индикатор
                        Rectangle {
                            width: 4
                            height: 18
                            radius: 2
                            color: "#FFF"
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: delegateRoot.isSelected ? 1 : 0
                            scale: delegateRoot.isSelected ? 1 : 0

                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 12
                                height: 12
                                radius: 6
                                color: "#FFF"
                                opacity: 0.3
                                visible: delegateRoot.isSelected
                            }
                        }

                        // Иконка
                        Rectangle {
                            width: 30
                            height: 30
                            radius: 10
                            color: delegateRoot.isSelected ? Qt.rgba(1, 1, 1, 0.15) : "#1A1A1A"
                            anchors.verticalCenter: parent.verticalCenter
                            Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutQuint } }

                            Image {
                                id: delegateIcon
                                anchors.fill: parent
                                anchors.margins: 4
                                source: delegateRoot.iconPath
                                sourceSize.width: 30
                                sourceSize.height: 30
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                visible: status === Image.Ready

                                scale: delegateRoot.isSelected ? 1.05 : 1.0
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                            }

                            // Запасная буква
                            Text {
                                anchors.centerIn: parent
                                visible: delegateIcon.status !== Image.Ready
                                text: delegateRoot.modelData.name ? delegateRoot.modelData.name.charAt(0).toUpperCase() : ""
                                font.pixelSize: 15
                                font.bold: true
                                color: delegateRoot.isSelected ? "#000000" : root.textSecondaryColor
                                Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutQuint } }
                            }
                        }

                        // Название
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 44
                            text: delegateRoot.modelData.name
                            font.pixelSize: 14
                            font.bold: delegateRoot.isSelected
                            color: delegateRoot.isSelected ? "#000000" : root.textColor
                            elide: Text.ElideRight
                            opacity: delegateRoot.isHovered ? 0.8 : 1.0

                            Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.OutQuint } }
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                        }
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            appsListView.currentIndex = delegateRoot.index
                            root.activateIndex(delegateRoot.index)
                        }

                        // Только реальное движение мыши: прокрутка и клавиши не перебивают выбор
                        onPositionChanged: function(mouse) {
                            var p = mapToItem(root, mouse.x, mouse.y)
                            if (p.x === root.lastMouse.x && p.y === root.lastMouse.y) return
                            root.lastMouse = p
                            appsListView.currentIndex = delegateRoot.index
                        }
                    }
                }
            }

            // === Пустое состояние ===
            Column {
                anchors.centerIn: parent
                visible: opacity > 0.001
                spacing: 12

                readonly property bool isEmpty: appsListView.count === 0
                scale: isEmpty ? 1 : 0.9
                opacity: isEmpty ? 1 : 0

                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                Rectangle {
                    width: 80
                    height: 80
                    radius: 40
                    color: "#1A1A1A"
                    anchors.horizontalCenter: parent.horizontalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "\uf002"
                        color: root.textDisabledColor
                        font.pixelSize: 36
                        font.family: "Font Awesome 6 Free Solid"
                        opacity: 0.5
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Nothing found"
                        color: root.textColor
                        font.pixelSize: 15
                        font.bold: true
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Try different keywords"
                        color: root.textSecondaryColor
                        font.pixelSize: 12
                    }
                }
            }
        }

        // === Скроллбар ===
        MouseArea {
            id: vbar
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 6
            visible: appsListView.visibleArea.heightRatio < 1
            hoverEnabled: true
            preventStealing: true

            readonly property bool engaged: pressed || containsMouse
            property real grab: 0

            onPressed: function(mouse) {
                var inside = mouse.y - thumb.y
                grab = inside >= 0 && inside <= thumb.height ? inside : thumb.height / 2
                drag_(mouse.y)
            }
            onPositionChanged: function(mouse) { if (pressed) drag_(mouse.y) }

            function drag_(y) {
                var max = Math.max(0, appsListView.contentHeight - appsListView.height)
                var pos = (y - grab) / height * appsListView.contentHeight
                appsListView.contentY = appsListView.originY + Math.max(0, Math.min(max, pos))
            }

            Rectangle {
                id: thumb
                x: 2
                width: 2
                radius: 1
                y: Math.max(0, appsListView.visibleArea.yPosition) * vbar.height
                height: appsListView.visibleArea.heightRatio * vbar.height
                color: vbar.engaged ? root.accentColor : root.surfaceHoverColor
                opacity: vbar.engaged ? 0.9 : 0.6
                scale: vbar.engaged ? 1.2 : 1.0

                Behavior on color { ColorAnimation { duration: 200 } }
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
            }
        }
    }
}
