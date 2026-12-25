import QtQuick
import QtQml.Models
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: root

    property var theme: null
    property var soundManager: null
    property bool active: false

    // Абсолютный путь к iriswall: Hyprland может запускать Quickshell
    // без ~/.local/bin в PATH. Поменяй, если бинарь лежит в другом месте.
    readonly property string iriswallBin: Quickshell.env("HOME") + "/.local/bin/iriswall"
    readonly property string fallbackDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"

    property bool ready: false       // список собран и выбор стоит на текущих обоях
    property bool syncing: false     // true: прыжок к индексу без анимации и без звука
    property string dirPath: ""
    property string currentPath: ""

    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textSecondaryColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: theme && theme.colors ? theme.colors.textDisabled : "#666666"

    signal close()
    signal openSettings()

    // ===== Геометрия карточек =====
    readonly property int cardW: 176
    readonly property int nameH: 24
    readonly property int cardH: Math.round(cardW * 9 / 16) + nameH
    readonly property int liftY: -8

    // ===== Появление =====
    // Loader создаёт виджет уже активным, поэтому включаем на следующем кадре
    property bool appeared: false
    readonly property bool shown: appeared && active

    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
    Behavior on scale   { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    // При anchors.fill свойство y игнорируется, поэтому сдвиг через transform
    transform: Translate {
        y: root.shown ? 0 : -25
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
    }

    Component.onCompleted: {
        statusProc.running = true
        Qt.callLater(function() {
            root.appeared = true
            searchInput.forceActiveFocus()
        })
    }

    // ===== Данные =====
    // _all: все обои папки с готовым именем в нижнем регистре (собирается один раз
    // на изменение папки); filtered: результат поиска, на него смотрит ListView
    property var _all: []
    property var filtered: []
    readonly property int count: filtered.length

    function expandHome(p) {
        var home = Quickshell.env("HOME")
        if (p === "~") return home
        if (p.indexOf("~/") === 0) return home + p.substring(1)
        return p
    }

    // Узнаём у демона папку и текущие обои
    function applyStatus(text) {
        var dir = ""
        var cur = ""
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var l = lines[i]
            if (l.indexOf("dir=") === 0) dir = l.substring(4).trim()
            else if (l.indexOf("current=") === 0) cur = l.substring(8).trim()
        }
        dirPath = expandHome(dir !== "" ? dir : fallbackDir)
        currentPath = cur !== "" ? expandHome(cur) : ""
        if (folders.object && folders.object.status === FolderListModel.Ready)
            Qt.callLater(root.rebuildAll)
    }

    function useFallbackDir() {
        if (root.dirPath === "") root.applyStatus("")
    }

    function rebuildAll() {
        var folderModel = folders.object
        if (!folderModel) return
        var n = folderModel.count
        var out = []
        for (var i = 0; i < n; i++) {
            var file = folderModel.get(i, "fileName")
            out.push({
                path: folderModel.get(i, "filePath"),
                url: folderModel.get(i, "fileUrl"),
                name: file.replace(/\.[^.]+$/, ""),
                lower: file.toLowerCase()
            })
        }
        root._all = out
        root.refreshKeepSelection()
    }

    // Открыли снова, пока панель ещё не успела выгрузиться
    onActiveChanged: if (active) Qt.callLater(searchInput.forceActiveFocus)

    function selectedPath() {
        var w = root.filtered[listView.currentIndex]
        return w ? w.path : ""
    }

    function refreshKeepSelection() {
        var s = root.selectedPath()
        root.refilter(s !== "" ? s : root.currentPath)
    }

    // Фильтр по имени файла; выбранными остаются обои preferPath, если они остались в списке
    function refilter(preferPath) {
        var q = searchInput.text.toLowerCase().trim()
        var src = root._all
        var out = []
        var idx = 0
        for (var i = 0; i < src.length; i++) {
            var w = src[i]
            if (q !== "" && w.lower.indexOf(q) === -1)
                continue
            if (w.path === preferPath)
                idx = out.length
            out.push(w)
        }

        root.syncing = true
        root.filtered = out
        if (out.length > 0) {
            listView.forceLayout()
            listView.currentIndex = idx
            listView.positionViewAtIndex(idx, ListView.Center)
        }
        root.syncing = false
        root.ready = true
    }

    function apply(path) {
        if (!path) return
        // аргументы массивом, без shell: пробелы и кавычки в именах безопасны
        Quickshell.execDetached([iriswallBin, "set", path])
        currentPath = path
        if (soundManager) soundManager.play("out.wav")
        close()
    }

    function applyCurrent() {
        var w = root.filtered[listView.currentIndex]
        if (w) root.apply(w.path)
    }

    Process {
        id: statusProc
        command: [root.iriswallBin, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.applyStatus(text)
        }
        // Демон не ответил или не запустился: берём папку по умолчанию
        onRunningChanged: if (!running) Qt.callLater(root.useFallbackDir)
    }

    // Модель создаётся только когда папка известна: с пустым путём
    // FolderListModel сканирует рабочий каталог процесса
    Instantiator {
        id: folders
        active: root.dirPath !== ""
        delegate: FolderListModel {
            folder: "file://" + encodeURI(root.dirPath)
            nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif"]
            caseSensitive: false
            showDirs: false
            showDotAndDotDot: false
            sortField: FolderListModel.Name
            // Qt.callLater склеивает вызовы: статус и число файлов меняются подряд
            onStatusChanged: if (status === FolderListModel.Ready) Qt.callLater(root.rebuildAll)
            onCountChanged: if (status === FolderListModel.Ready) Qt.callLater(root.rebuildAll)
        }
    }

    // ===== Фон =====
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

    // ===== Поиск + счётчик =====
    Item {
        id: searchRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 14
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        height: 30

        Text {
            id: searchIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf002"
            color: root.textSecondaryColor
            font.pixelSize: 13
            font.family: "CaskaydiaCove Nerd Font"
        }

        Text {
            id: counter
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: (root.count === 0 ? 0 : listView.currentIndex + 1) + "/" + root.count
            color: root.textSecondaryColor
            font.pixelSize: 11
            font.family: "JetBrains Mono"
        }

        AnimatedInput {
            id: searchInput
            anchors.left: searchIcon.right
            anchors.leftMargin: 10
            anchors.right: counter.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            letterColor: root.textColor
            accentColor: root.accentColor
            font.pixelSize: 14
            clip: true
            selectByMouse: true

            onTextChanged: root.refilter("")
            onAccepted: root.applyCurrent()

            Keys.onEscapePressed: function(event) {
                if (text !== "") text = ""
                else root.close()
                event.accepted = true
            }
            Keys.onLeftPressed: function(event) {
                listView.decrementCurrentIndex()
                event.accepted = true
            }
            Keys.onRightPressed: function(event) {
                listView.incrementCurrentIndex()
                event.accepted = true
            }

            Text {
                anchors.fill: parent
                text: "Search wallpapers..."
                color: root.textDisabledColor
                font.pixelSize: 14
                verticalAlignment: Text.AlignVCenter
                visible: searchInput.text === ""
            }
        }
    }

    // ===== Карточки обоев =====
    ListView {
        id: listView
        anchors.top: searchRow.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26
        anchors.left: parent.left
        anchors.right: parent.right

        orientation: ListView.Horizontal
        clip: true
        spacing: 14
        // ScriptModel пересоздаёт только изменившиеся карточки: превью не декодируются заново
        model: ScriptModel { values: root.filtered }
        cacheBuffer: root.cardW + spacing   // по одному запасному превью с каждой стороны
        interactive: false
        boundsBehavior: Flickable.StopAtBounds

        // пока выбор не выставлен, список скрыт, чтобы не мелькал первый элемент
        opacity: root.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

        // Выбранная карточка всегда по центру
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - root.cardW) / 2
        preferredHighlightEnd: (width + root.cardW) / 2
        highlightMoveDuration: root.syncing ? 0 : 220

        onCurrentIndexChanged: {
            if (root.syncing || !root.ready || !root.shown) return
            if (root.soundManager) root.soundManager.play("click.wav")
        }

        WheelHandler {
            // Тачпад шлёт много мелких событий: копим до одного «щелчка» (120)
            property real accumulated: 0
            onWheel: event => {
                accumulated += event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                if (Math.abs(accumulated) < 120) return
                if (accumulated > 0) listView.decrementCurrentIndex()
                else listView.incrementCurrentIndex()
                accumulated = 0
            }
        }

        delegate: Item {
            id: d

            required property var modelData
            required property int index

            width: root.cardW
            height: listView.height

            readonly property bool isCurrent: ListView.isCurrentItem
            readonly property bool isApplied: modelData.path === root.currentPath

            Item {
                id: card
                width: parent.width
                height: root.cardH
                anchors.verticalCenter: parent.verticalCenter

                // Выбранная карточка приподнимается, предыдущая так же плавно
                // опускается обратно: все свойства идут одной кривой и длительностью
                anchors.verticalCenterOffset: d.isCurrent ? root.liftY : 0
                opacity: d.isCurrent ? 1 : 0.55

                Behavior on anchors.verticalCenterOffset { enabled: !root.syncing; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                Behavior on opacity      { enabled: !root.syncing; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                // Превью 16:9 со скруглением в шейдере, без offscreen-буфера
                ClippingRectangle {
                    id: previewArea
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: width * 9 / 16
                    radius: 12
                    color: "#111111"

                    Image {
                        anchors.fill: parent
                        source: d.modelData.url
                        // Qt декодирует сразу в уменьшенном виде: превью почти ничего не весит
                        sourceSize.width: 320
                        sourceSize.height: 180
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                    }

                    // Галочка у применённых обоев
                    Rectangle {
                        visible: d.isApplied
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        width: 16
                        height: 16
                        radius: 8
                        color: root.accentColor

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00c"
                            color: "#000000"
                            font.pixelSize: 9
                            font.family: "CaskaydiaCove Nerd Font"
                        }
                    }
                }

                Text {
                    anchors.top: previewArea.bottom
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideMiddle
                    text: d.modelData.name
                    color: root.textColor
                    font.pixelSize: 11
                    font.weight: d.isCurrent ? Font.Bold : Font.Normal
                    font.family: "JetBrains Mono"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (d.isCurrent) root.applyCurrent()
                        else listView.currentIndex = d.index
                    }
                }
            }
        }
    }

    // ===== Пустой результат =====
    Text {
        anchors.centerIn: listView
        visible: root.ready && root.count === 0
        text: root._all.length === 0 ? "Нет обоев в " + root.dirPath : "Nothing found"
        color: root.textSecondaryColor
        font.pixelSize: 12
        font.family: "JetBrains Mono"
    }

    // ===== Кнопка настроек =====
    Rectangle {
        id: settingsBtn
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        width: 24
        height: 24
        radius: 12
        color: settingsMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }

        Text {
            id: gearIcon
            anchors.centerIn: parent
            text: "\uf013"
            font.pixelSize: 13
            font.family: "CaskaydiaCove Nerd Font"
            color: settingsMouse.containsMouse ? root.textColor : root.textSecondaryColor
            rotation: settingsMouse.containsMouse ? 60 : 0
            Behavior on color    { ColorAnimation { duration: 160; easing.type: Easing.OutQuad } }
            Behavior on rotation { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: settingsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.soundManager) root.soundManager.play("click2.wav")
                root.openSettings()
            }
        }
    }

    // ===== Подсказка =====
    Text {
        anchors.right: settingsBtn.left
        anchors.rightMargin: 10
        anchors.verticalCenter: settingsBtn.verticalCenter
        text: "Enter to apply"
        color: root.textDisabledColor
        font.pixelSize: 10
        font.family: "JetBrains Mono"
    }
}
