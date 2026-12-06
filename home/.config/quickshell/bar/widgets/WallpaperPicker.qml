import QtQuick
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

    property bool ready: false       // индекс синхронизирован с текущими обоями
    property bool syncing: false
    property bool snap: false        // true: прыжок к индексу без докрутки
    property string dirPath: ""
    property string currentPath: ""

    readonly property color surfaceColor: theme && theme.colors ? theme.colors.surface : "#1A1F26"
    readonly property color textColor: theme && theme.colors ? theme.colors.text : "#FFFFFF"
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    readonly property color textSecondaryColor: theme && theme.colors ? theme.colors.textSecondary : "#AAAAAA"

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

    Component.onCompleted: {
        statusProc.running = true
        Qt.callLater(function() {
            root.appeared = true
            focusScope.forceActiveFocus()
        })
    }

    // ===== Логика =====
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
        syncIndex()
    }

    // Мгновенно ставит карусель на текущие обои (без прокрутки с начала списка)
    function syncIndex() {
        if (folderModel.count === 0) return
        var idx = 0
        for (var i = 0; i < folderModel.count; i++) {
            if (folderModel.get(i, "filePath") === currentPath) {
                idx = i
                break
            }
        }
        syncing = true
        snap = true
        pathView.currentIndex = idx
        pathView.positionViewAtIndex(idx, PathView.Center)
        snap = false
        syncing = false
        ready = true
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
        if (folderModel.count === 0) return
        apply(folderModel.get(pathView.currentIndex, "filePath"))
    }

    Process {
        id: statusProc
        command: [root.iriswallBin, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.applyStatus(text)
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0 && root.dirPath === "") root.applyStatus("")
        }
    }

    FolderListModel {
        id: folderModel
        folder: root.dirPath !== "" ? "file://" + encodeURI(root.dirPath) : ""
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp", "*.gif"]
        caseSensitive: false
        showDirs: false
        showDotAndDotDot: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready) root.syncIndex()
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

    FocusScope {
        id: focusScope
        anchors.fill: parent

        Keys.onEscapePressed: event => { root.close(); event.accepted = true }
        Keys.onLeftPressed: event => { pathView.decrementCurrentIndex(); event.accepted = true }
        Keys.onRightPressed: event => { pathView.incrementCurrentIndex(); event.accepted = true }
        Keys.onReturnPressed: event => { root.applyCurrent(); event.accepted = true }

        Text {
            id: title
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 14
            text: "Wallpapers"
            color: root.textColor
            font.pixelSize: 15
            font.weight: Font.DemiBold
            font.family: "CaskaydiaCove Nerd Font"

            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            transform: Translate {
                y: root.shown ? 0 : -10
                Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }
            }
        }

        PathView {
            id: pathView
            anchors.top: title.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 8
            anchors.bottomMargin: 30
            anchors.leftMargin: 56
            anchors.rightMargin: 56

            clip: true
            model: folderModel
            pathItemCount: 5
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightMoveDuration: root.snap ? 0 : 450
            snapMode: PathView.SnapToItem

            // пока индекс не выставлен, карусель скрыта, чтобы не мелькал первый элемент
            opacity: root.ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

            path: Path {
                startX: -pathView.width * 0.35
                startY: pathView.height / 2

                PathAttribute { name: "itemScale"; value: 0.6 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 0 }

                PathLine { x: pathView.width / 2; y: pathView.height / 2 }

                PathAttribute { name: "itemScale"; value: 1.0 }
                PathAttribute { name: "itemOpacity"; value: 1.0 }
                PathAttribute { name: "itemZ"; value: 10 }

                PathLine { x: pathView.width * 1.35; y: pathView.height / 2 }

                PathAttribute { name: "itemScale"; value: 0.6 }
                PathAttribute { name: "itemOpacity"; value: 0.35 }
                PathAttribute { name: "itemZ"; value: 0 }
            }

            delegate: Item {
                id: delegateItem

                required property int index
                required property string filePath
                required property string fileName
                required property url fileUrl

                // карточка: широкое превью 16:9 + строка с именем
                readonly property real cardW: pathView.width * 0.52
                width: cardW
                height: (cardW - 16) * 9 / 16 + 8 + 26

                readonly property bool isCurrent: PathView.isCurrentItem
                readonly property bool isHovered: cardMouse.containsMouse
                readonly property bool isApplied: filePath === root.currentPath
                readonly property string baseName: fileName.replace(/\.[^.]+$/, "")

                property real pulse: 1.0
                // Нажатие отдельным свойством: Behavior не конфликтует с пульсацией
                property real pressScale: cardMouse.pressed && isCurrent ? 0.98 : 1.0
                Behavior on pressScale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

                scale: PathView.itemScale !== undefined ? PathView.itemScale : 0.6
                opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 0.35
                z: PathView.itemZ !== undefined ? PathView.itemZ : 0

                rotation: isHovered && !isCurrent ? (cardMouse.mouseX - width / 2) * 0.02 : 0
                Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                // Пульсация только у текущей карточки и пока меню открыто
                SequentialAnimation {
                    running: delegateItem.isCurrent && root.shown
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) delegateItem.pulse = 1.0

                    NumberAnimation { target: delegateItem; property: "pulse"; from: 1.0; to: 1.015; duration: 2000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: delegateItem; property: "pulse"; from: 1.015; to: 1.0; duration: 2000; easing.type: Easing.InOutSine }
                }

                Rectangle {
                    id: card
                    anchors.fill: parent
                    radius: 14
                    color: root.surfaceColor
                    border.width: delegateItem.isCurrent ? 2 : 0
                    border.color: root.accentColor

                    scale: delegateItem.pulse * delegateItem.pressScale

                    Behavior on border.width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
                    Behavior on border.color { ColorAnimation { duration: 280; easing.type: Easing.OutQuint } }

                    // Превью 16:9 со скруглением в шейдере, без offscreen-буфера
                    ClippingRectangle {
                        id: previewArea
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 8
                        height: width * 9 / 16
                        radius: 9
                        color: "#111111"

                        Image {
                            anchors.fill: parent
                            source: delegateItem.fileUrl
                            // Qt декодирует сразу в уменьшенном виде: превью почти ничего не весит
                            sourceSize.width: 400
                            sourceSize.height: 225
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        }

                        // Галочка у применённых обоев
                        Rectangle {
                            visible: delegateItem.isApplied
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 5
                            width: 18
                            height: 18
                            radius: 9
                            color: root.accentColor

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00c"
                                color: "#000000"
                                font.pixelSize: 10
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
                        text: delegateItem.baseName
                        color: root.textColor
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.family: "JetBrains Mono"

                        opacity: delegateItem.isCurrent ? 1 : 0.7
                        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            if (delegateItem.isCurrent) root.apply(delegateItem.filePath)
                            else pathView.currentIndex = delegateItem.index
                        }
                    }
                }
            }

            onCurrentIndexChanged: {
                if (root.syncing || !root.ready || !root.shown) return
                if (root.soundManager) root.soundManager.play("click.wav")
            }

            WheelHandler {
                onWheel: event => {
                    if (event.angleDelta.y > 0) pathView.decrementCurrentIndex()
                    else if (event.angleDelta.y < 0) pathView.incrementCurrentIndex()
                }
            }
        }

        Text {
            anchors.centerIn: pathView
            visible: folderModel.status === FolderListModel.Ready && folderModel.count === 0
            text: "Нет обоев в " + root.dirPath
            color: root.textSecondaryColor
            font.pixelSize: 12
            font.family: "JetBrains Mono"
        }

        // Затемнение краёв
        Rectangle {
            anchors.left: parent.left
            anchors.top: pathView.top
            anchors.bottom: pathView.bottom
            width: 56
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#000000" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: pathView.top
            anchors.bottom: pathView.bottom
            width: 56
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: "#000000" }
            }
        }

        // Стрелки: один компонент вместо двух копий
        component Arrow: Text {
            id: arrow

            property int dir: -1   // -1 влево, 1 вправо
            signal clicked()

            anchors.verticalCenter: pathView.verticalCenter
            color: root.textColor
            font.pixelSize: 20
            font.family: "CaskaydiaCove Nerd Font"
            opacity: mouse.containsMouse ? 1 : 0.4
            scale: mouse.pressed ? 0.9 : 1.0

            // x при anchors.left/right игнорируется, поэтому через transform
            transform: Translate {
                x: mouse.containsMouse ? arrow.dir * 3 : 0
                Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            }

            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            Behavior on scale   { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }

            MouseArea {
                id: mouse
                anchors.fill: parent
                anchors.margins: -12
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: arrow.clicked()
            }
        }

        Arrow {
            anchors.left: parent.left
            anchors.leftMargin: 20
            dir: -1
            text: "\uf060"
            onClicked: pathView.decrementCurrentIndex()
        }

        Arrow {
            anchors.right: parent.right
            anchors.rightMargin: 20
            dir: 1
            text: "\uf061"
            onClicked: pathView.incrementCurrentIndex()
        }

        // Окно из 9 полосок, которое сдвигается вслед за выбранным индексом
        Row {
            id: dots
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 14
            spacing: 8

            readonly property int visibleCount: Math.min(folderModel.count, 9)
            readonly property int start: Math.max(0, Math.min(pathView.currentIndex - 4, folderModel.count - visibleCount))

            opacity: root.shown && root.ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            Repeater {
                model: dots.visibleCount

                Rectangle {
                    required property int index
                    readonly property bool isActive: (dots.start + index) === pathView.currentIndex

                    width: isActive ? 18 : 6
                    height: 6
                    radius: 3
                    color: isActive ? root.accentColor : Qt.rgba(1, 1, 1, 0.25)

                    Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                    Behavior on color { ColorAnimation { duration: 320; easing.type: Easing.OutQuint } }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pathView.currentIndex = dots.start + parent.index
                    }
                }
            }
        }
    }
}