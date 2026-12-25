import QtQuick
import Quickshell

Item {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property bool active: false

    signal close()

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

    // ===== Цвета =====
    readonly property var colors: theme && theme.colors ? theme.colors : null
    readonly property color textColor: colors ? colors.text : "#FFFFFF"
    readonly property color textSecondaryColor: colors ? colors.textSecondary : "#AAAAAA"
    readonly property color textDisabledColor: colors ? colors.textDisabled : "#666666"
    readonly property color accentColor: colors ? colors.accent : "#5B9BFF"

    // ===== Геометрия карточек =====
    readonly property int cardW: 128
    readonly property int cardH: 80
    readonly property int swatchCount: 6
    readonly property var fillKeys: ["accent", "text", "textSecondary", "surfaceSelected", "border", "background"]

    // ===== Данные =====
    // ThemeManager отдаёт список, уже отсортированный по имени файла
    readonly property var allThemes: themeManager && themeManager.themes ? themeManager.themes : []
    readonly property string appliedFile: themeManager && themeManager.currentTheme ? themeManager.currentTheme : ""

    property var filtered: []
    property bool syncing: false      // true: прыжок к индексу без анимации и без звука
    readonly property int count: filtered.length

    onAllThemesChanged: Qt.callLater(root.refreshKeepSelection)

    Component.onCompleted: {
        Qt.callLater(function() {
            root.refilter(root.appliedFile)
            root.appeared = true
            searchInput.forceActiveFocus()
        })
    }

    // Открыли снова, пока панель ещё не успела выгрузиться
    onActiveChanged: if (active) Qt.callLater(searchInput.forceActiveFocus)

    function selectedFile() {
        var t = root.filtered[listView.currentIndex]
        return t ? t.file : ""
    }

    function refreshKeepSelection() {
        root.refilter(root.selectedFile())
    }

    // Фильтр по имени и имени файла; выбранной остаётся preferFile, если он остался в списке
    function refilter(preferFile) {
        var q = searchInput.text.toLowerCase().trim()
        var src = root.allThemes
        var out = []
        var idx = 0
        for (var i = 0; i < src.length; i++) {
            var t = src[i]
            if (q !== "" && t.name.toLowerCase().indexOf(q) === -1
                         && t.file.toLowerCase().indexOf(q) === -1)
                continue
            if (t.file === preferFile)
                idx = out.length
            out.push(t)
        }

        root.syncing = true
        root.filtered = out
        if (out.length > 0) {
            listView.forceLayout()
            listView.currentIndex = idx
            listView.positionViewAtIndex(idx, ListView.Center)
        }
        root.syncing = false
    }

    // Цвета-точки: дополнительные цвета темы (красный, зелёный и т.п.), если они есть;
    // недостающие добираются из основных
    function swatchesOf(c) {
        var out = []
        if (!c)
            return out
        var def = root.themeManager ? root.themeManager.defaultColors : null
        for (var k in c) {
            if (def && Object.prototype.hasOwnProperty.call(def, k))
                continue
            out.push(c[k])
            if (out.length === root.swatchCount)
                return out
        }
        var keys = root.fillKeys
        for (var i = 0; i < keys.length && out.length < root.swatchCount; i++)
            out.push(c[keys[i]])
        return out
    }

    function applyCurrent() {
        if (!themeManager || root.count === 0)
            return
        var t = root.filtered[listView.currentIndex]
        if (!t)
            return
        themeManager.loadTheme(t.file)
        if (soundManager) soundManager.play("out.wav")
        close()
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
                text: "Search themes..."
                color: root.textDisabledColor
                font.pixelSize: 14
                verticalAlignment: Text.AlignVCenter
                visible: searchInput.text === ""
            }
        }
    }

    // ===== Карточки тем =====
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
        // ScriptModel пересоздаёт только изменившиеся карточки, а не все на каждую букву
        model: ScriptModel { values: root.filtered }
        cacheBuffer: root.cardW + spacing   // по одной карточке запаса
        interactive: false
        boundsBehavior: Flickable.StopAtBounds

        // Выбранная карточка всегда по центру
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - root.cardW) / 2
        preferredHighlightEnd: (width + root.cardW) / 2
        highlightMoveDuration: root.syncing ? 0 : 220

        onCurrentIndexChanged: {
            if (root.syncing || !root.shown) return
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
            readonly property bool isApplied: modelData.file === root.appliedFile
            readonly property var tc: modelData.colors
            readonly property var swatches: root.swatchesOf(modelData.colors)

            Rectangle {
                id: card
                width: parent.width
                height: root.cardH
                anchors.verticalCenter: parent.verticalCenter
                radius: 12
                color: d.tc ? d.tc.surface : "#1A1F26"
                border.width: d.isCurrent ? 2 : 1
                border.color: d.isCurrent ? (d.tc ? d.tc.accent : "#5B9BFF") : Qt.rgba(1, 1, 1, 0.06)

                // Выбранная карточка приподнимается, предыдущая так же плавно
                // опускается обратно: все свойства идут одной кривой и длительностью
                anchors.verticalCenterOffset: d.isCurrent ? -8 : 0
                opacity: d.isCurrent ? 1 : 0.8

                Behavior on anchors.verticalCenterOffset { enabled: !root.syncing; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                Behavior on opacity      { enabled: !root.syncing; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                Behavior on border.color { enabled: !root.syncing; ColorAnimation  { duration: 380; easing.type: Easing.OutCubic } }

                // Метка применённой темы
                Rectangle {
                    visible: d.isApplied
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 7
                    width: 6
                    height: 6
                    radius: 3
                    color: d.tc ? d.tc.accent : "#5B9BFF"
                }

                Row {
                    anchors.top: parent.top
                    anchors.topMargin: 20
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Repeater {
                        model: d.swatches

                        Rectangle {
                            required property string modelData
                            width: 12
                            height: 12
                            radius: 6
                            color: modelData
                        }
                    }
                }

                Text {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 13
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: d.modelData.name ? d.modelData.name : d.modelData.file
                    color: d.tc ? d.tc.text : "#FFFFFF"
                    font.pixelSize: 10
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
        visible: root.count === 0 && root.appeared
        text: "Nothing found"
        color: root.textSecondaryColor
        font.pixelSize: 13
        font.family: "JetBrains Mono"
    }

    // ===== Подсказка =====
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        text: "Enter to apply"
        color: root.textDisabledColor
        font.pixelSize: 10
        font.family: "JetBrains Mono"
    }
}
