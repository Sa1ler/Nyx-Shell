import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import "widgets"

PanelWindow {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null
    property bool isHovered: false

    // ===== Зимний режим =====
    // Источник правды: файл состояния, его пишет `nyx winter on|off|toggle`
    // (та же команда включает и снегопад). Файл переживает перезапуск
    // Quickshell и перезагрузку системы.
    property bool winterMode: false
    readonly property string winterStatePath:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/nyx/winter"

    // Вызывается из IPC (topbar winterSync): принудительно перечитать файл
    function reloadWinter() { winterFile.reload() }

    FileView {
        id: winterFile
        path: root.winterStatePath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.winterMode = text().trim() === "on"
        onLoadFailed: root.winterMode = false
    }

    // ===== Параметры острова (фиксированные) =====
    readonly property int islandLength: 220
    readonly property int islandHeight: 34
    readonly property int islandMargin: 4

    readonly property int topMargin: 0          // у выреза отступа сверху нет
    readonly property int capsuleHeight: islandHeight
    readonly property int capsulePadding: 18
    readonly property int earRadius: 12
    readonly property int hoverExpand: 6

    // ===== Режимы =====
    readonly property int modeNone: 0
    readonly property int modeTheme: 1
    readonly property int modeLauncher: 2
    readonly property int modeScreenshot: 3
    readonly property int modeVolume: 4
    readonly property int modeBrightness: 5
    readonly property int modeWallpaper: 6
    readonly property int modeWifi: 7
    readonly property int modeBluetooth: 8
    readonly property int modePower: 9

    property int currentMode: modeNone
    readonly property bool anyModeActive: currentMode !== modeNone
    readonly property bool autoHideMode: currentMode === modeVolume || currentMode === modeBrightness
    readonly property bool needsKeyboard: anyModeActive && !autoHideMode

    // Размеры по индексу режима: [ширина, высота]
    readonly property var sizes: [
        [islandLength, capsuleHeight], // none
        [580, 280],                    // theme
        [400, 340],                    // launcher
        [250, 76],                     // screenshot
        [260, 52],                     // volume
        [260, 52],                     // brightness
        [580, 280],                    // wallpaper
        [400, 420],                    // wifi
        [400, 420],                    // bluetooth
        [460, 200]                     // power
    ]

    readonly property int targetWidth: sizes[currentMode][0]
    readonly property int targetHeight: sizes[currentMode][1]
    readonly property bool hoverGrow: isHovered && currentMode === modeNone

    readonly property int currentWidth: targetWidth + (hoverGrow ? hoverExpand : 0)
    readonly property int currentHeight: targetHeight + (hoverGrow ? hoverExpand : 0)

    readonly property int currentRadius: {
        if (autoHideMode) return 18
        if (anyModeActive) return 24
        return Math.min(14, currentHeight / 2)
    }

    // Один набор анимаций на всё: и вырез, и контент
    property real animatedWidth: currentWidth
    property real animatedHeight: currentHeight
    property real animRadius: currentRadius
    property real hoverLift: hoverGrow ? 3 : 0

    Behavior on animatedWidth  { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    Behavior on animatedHeight { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
    Behavior on animRadius     { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    Behavior on hoverLift      { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.8 } }

    // Рамка: обычная из темы, зимой холодный ледяной оттенок. Цвет меняется плавно
    readonly property color normalBorderColor:
        theme && theme.colors ? (theme.colors.border || "#2A2A2A") : "#2A2A2A"
    readonly property color winterBorderColor: "#5B8DB8"

    property color borderColor: winterMode ? winterBorderColor : normalBorderColor
    Behavior on borderColor { ColorAnimation { duration: 500; easing.type: Easing.OutQuad } }

    // ===== Управление режимами =====
    // Зима сюда намеренно не входит: ею управляет только `nyx winter`
    // (чтобы остров и снег не расходились).
    function setMode(mode) { currentMode = (currentMode === mode) ? modeNone : mode }
    function closeMode(mode) { if (currentMode === mode) currentMode = modeNone }

    readonly property var modeByName: ({
        theme: modeTheme,
        launcher: modeLauncher,
        screenshot: modeScreenshot,
        wallpaper: modeWallpaper,
        wifi: modeWifi,
        bluetooth: modeBluetooth,
        power: modePower
    })

    function toggleByName(name) {
        if (name in modeByName) setMode(modeByName[name])
    }
    function closeByName(name) {
        if (name in modeByName) closeMode(modeByName[name])
    }

    // ===== Автозакрытие volume/brightness: один таймер на оба =====
    function showAutoHide(mode) {
        currentMode = mode
        if (isHovered) autoHideTimer.stop()
        else autoHideTimer.restart()
    }

    onIsHoveredChanged: {
        if (!autoHideMode) return
        if (isHovered) autoHideTimer.stop()
        else autoHideTimer.restart()
    }

    Timer {
        id: autoHideTimer
        interval: 1800
        onTriggered: if (root.autoHideMode) root.currentMode = root.modeNone
    }

    VolumeManager {
        id: volumeManager
        onAdjusted: root.showAutoHide(root.modeVolume)
    }

    BrightnessManager {
        id: brightnessManager
        onAdjusted: root.showAutoHide(root.modeBrightness)
    }

    // ===== Окно: фиксированный размер, без ресайзов =====
    color: "transparent"
    anchors.top: true

    readonly property int maxModeWidth: Math.max.apply(null, sizes.map(function(s) { return s[0] }))
    readonly property int maxModeHeight: Math.max.apply(null, sizes.map(function(s) { return s[1] }))

    implicitWidth: maxModeWidth + earRadius * 2 + hoverExpand * 2 + 16
    implicitHeight: topMargin + maxModeHeight + hoverExpand + 20

    exclusiveZone: topMargin + capsuleHeight
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: needsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        anchors.fill: parent
        focus: root.needsKeyboard
        Keys.onEscapePressed: function(event) {
            if (root.needsKeyboard) root.currentMode = root.modeNone
            event.accepted = true
        }
    }

    // Асинхронный загрузчик с плавным исчезновением: компонент создаётся
    // при открытии без блокировки кадров и уничтожается после fade-out
    component FadeLoader: Loader {
        property bool shown: false
        asynchronous: true
        opacity: shown ? 1 : 0
        active: shown || opacity > 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
    }

    // ===== КОНТЕЙНЕР =====
    Item {
        id: notchContainer
        anchors.top: parent.top
        anchors.topMargin: root.topMargin
        anchors.horizontalCenter: parent.horizontalCenter

        width: root.animatedWidth + root.earRadius * 2
        height: root.animatedHeight + root.hoverLift

        HoverHandler {
            onHoveredChanged: root.isHovered = hovered
        }

        // ===== ФОРМА ВЫРЕЗА =====
        Shape {
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                id: notchPath

                readonly property real w: notchContainer.width
                readonly property real h: notchContainer.height
                readonly property real e: root.earRadius
                readonly property real r: Math.max(0, Math.min(root.animRadius, h - e, (w - 2 * e) / 2))

                fillColor: "#000000"
                strokeColor: root.borderColor
                strokeWidth: 1

                startX: 0
                startY: 0

                PathArc {
                    x: notchPath.e; y: notchPath.e
                    radiusX: notchPath.e; radiusY: notchPath.e
                    direction: PathArc.Clockwise
                }
                PathLine { x: notchPath.e; y: notchPath.h - notchPath.r }
                PathArc {
                    x: notchPath.e + notchPath.r; y: notchPath.h
                    radiusX: notchPath.r; radiusY: notchPath.r
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: notchPath.w - notchPath.e - notchPath.r; y: notchPath.h }
                PathArc {
                    x: notchPath.w - notchPath.e; y: notchPath.h - notchPath.r
                    radiusX: notchPath.r; radiusY: notchPath.r
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: notchPath.w - notchPath.e; y: notchPath.e }
                PathArc {
                    x: notchPath.w; y: 0
                    radiusX: notchPath.e; radiusY: notchPath.e
                    direction: PathArc.Clockwise
                }
                PathLine { x: notchPath.w; y: -4 }
                PathLine { x: 0; y: -4 }
                PathLine { x: 0; y: 0 }
            }
        }

        // ===== КОНТЕНТ =====
        Item {
            id: contentItem
            x: root.earRadius
            width: root.animatedWidth
            height: root.animatedHeight + root.hoverLift
            clip: true

            // Базовое содержимое: лёгкое, всегда загружено
            Item {
                anchors.fill: parent
                anchors.margins: root.capsulePadding

                visible: opacity > 0
                opacity: root.currentMode === root.modeNone ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

                Row {
                    anchors.centerIn: parent
                    spacing: 20

                    Workspaces {
                        anchors.verticalCenter: parent.verticalCenter
                        theme: root.theme
                        soundManager: root.soundManager
                    }
                    Clock {
                        anchors.verticalCenter: parent.verticalCenter
                        theme: root.theme
                        soundManager: root.soundManager
                    }
                    WifiIndicator {
                        anchors.verticalCenter: parent.verticalCenter
                        theme: root.theme
                        onClicked: root.setMode(root.modeWifi)
                    }
                    BatteryIndicator {
                        anchors.verticalCenter: parent.verticalCenter
                        theme: root.theme
                    }
                }
            }

            // ----- Тяжёлые режимы: создаются только на время использования -----
            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modeTheme
                sourceComponent: ThemePicker {
                    anchors.fill: parent
                    theme: root.theme
                    themeManager: root.themeManager
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeTheme
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modeWallpaper
                sourceComponent: WallpaperPicker {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeWallpaper
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modeLauncher
                sourceComponent: Launcher {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    settingsManager: root.settingsManager
                    active: root.currentMode === root.modeLauncher
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                shown: root.currentMode === root.modeScreenshot
                sourceComponent: ScreenshotMenu {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeScreenshot
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modeWifi
                sourceComponent: WifiPopupV2 {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeWifi
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modeBluetooth
                sourceComponent: BluetoothPopup {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeBluetooth
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                anchors.fill: parent
                anchors.margins: 12
                shown: root.currentMode === root.modePower
                sourceComponent: PowerMenu {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modePower
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            // ----- Volume/Brightness: крошечные и частые, остаются загружены -----
            VolumePopup {
                anchors.fill: parent
                theme: root.theme
                manager: volumeManager
                active: root.currentMode === root.modeVolume
                visible: opacity > 0
                opacity: root.currentMode === root.modeVolume ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
            }

            BrightnessPopup {
                anchors.fill: parent
                theme: root.theme
                manager: brightnessManager
                active: root.currentMode === root.modeBrightness
                visible: opacity > 0
                opacity: root.currentMode === root.modeBrightness ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
            }
        }

        // ===== ЗИМНЕЕ ОФОРМЛЕНИЕ: поверх контента, растягивается вместе с островом =====
        WinterDecor {
            anchors.fill: parent
            active: root.winterMode
            earRadius: root.earRadius
            cornerRadius: root.animRadius
        }
    }

    mask: Region {
        item: notchContainer
    }
}
