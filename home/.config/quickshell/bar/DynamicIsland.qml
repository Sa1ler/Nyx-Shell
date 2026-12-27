import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

import "widgets"

PanelWindow {
    id: root

    property var theme: null
    property var themeManager: null
    property var soundManager: null
    property var settingsManager: null
    property bool isHovered: false

    // ===== Параметры острова (фиксированные) =====
    readonly property int islandLength: 220
    readonly property int islandHeight: 34
    readonly property int islandMargin: 4

    readonly property int topMargin: 0          // у выреза отступа сверху нет
    readonly property int capsuleHeight: islandHeight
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
    readonly property int modeSettings: 10
    readonly property int modePlayer: 11

    readonly property bool musicPlaying: Mpris.players.values.some(p => p.isPlaying)
    property bool playerDragging: false
    readonly property var artCache: ({})   // найденные обложки, чтобы не искать повторно

    // Плеер сам закрывается, если увести мышь
    Timer {
        id: playerCloseTimer
        interval: 2500
        onTriggered: {
            if (root.playerDragging) restart()
            else root.closeMode(root.modePlayer)
        }
    }

    property int currentMode: modeNone
    readonly property bool anyModeActive: currentMode !== modeNone
    readonly property bool autoHideMode: currentMode === modeVolume || currentMode === modeBrightness
    readonly property bool needsKeyboard: anyModeActive && !autoHideMode

    // Размеры по индексу режима: [ширина, высота]
    readonly property var sizes: [
        [islandLength, capsuleHeight], // none
        [580, 200],                    // theme
        [400, 340],                    // launcher
        [250, 76],                     // screenshot
        [260, 52],                     // volume
        [260, 52],                     // brightness
        [580, 250],                    // wallpaper
        [400, 420],                    // wifi
        [400, 420],                    // bluetooth
        [460, 200],                    // power
        [640, 420],                    // settings
        [440, 196]                     // player
    ]

    readonly property int targetWidth: sizes[currentMode][0]
    readonly property int targetHeight: sizes[currentMode][1]
    readonly property bool hoverGrow: isHovered && currentMode === modeNone

    readonly property int currentWidth: targetWidth
    readonly property int currentHeight: targetHeight

    readonly property int currentRadius: {
        if (autoHideMode) return 18
        if (anyModeActive) return 24
        return Math.min(14, currentHeight / 2)
    }

    // ===== НАСТРОЙКИ АНИМАЦИЙ =====
    readonly property real animSpeed: 1.0     // 2.0 = вдвое медленнее (удобно разглядывать)
    readonly property bool transitionBlur: true   // false = без размытия и offscreen-слоёв
    readonly property real bounce: 0.9        // пружинистость раскрытия, 0 = без отскока
    readonly property int openEarRadius: 18   // «уши» выреза в раскрытом виде
    readonly property int bouncePad: 32       // запас окна под отскок

    // Форма: раскрывается с отскоком (ширина чуть опережает высоту, как капля),
    // закрывается плавно, без отскока
    property real animatedWidth: currentWidth
    property real animatedHeight: currentHeight
    property real animRadius: currentRadius
    property real animEar: anyModeActive ? openEarRadius : earRadius
    // Наведение: одна анимация на ширину и высоту, чтобы всё двигалось синхронно
    property real hoverProgress: hoverGrow ? 1 : 0
    readonly property real hoverW: hoverExpand * hoverProgress
    readonly property real hoverH: (hoverExpand + 3) * hoverProgress

    Behavior on animatedWidth {
        id: widthAnim
        readonly property bool opening: targetValue > root.islandLength + root.hoverExpand
        NumberAnimation {
            duration: (widthAnim.opening ? 430 : 440) * root.animSpeed
            easing.type: widthAnim.opening ? Easing.OutBack : Easing.InOutCubic
            easing.overshoot: root.bounce
        }
    }
    Behavior on animatedHeight {
        id: heightAnim
        readonly property bool opening: targetValue > root.capsuleHeight + root.hoverExpand
        NumberAnimation {
            duration: (heightAnim.opening ? 540 : 440) * root.animSpeed
            easing.type: heightAnim.opening ? Easing.OutBack : Easing.InOutCubic
            easing.overshoot: root.bounce * 1.15
        }
    }
    Behavior on animRadius { NumberAnimation { duration: 420 * root.animSpeed; easing.type: Easing.OutCubic } }
    Behavior on animEar    { NumberAnimation { duration: 420 * root.animSpeed; easing.type: Easing.OutCubic } }
    Behavior on hoverProgress { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    // ===== Пульсация под музыку (логика в widgets/MusicVisualizer.qml) =====
    // Только в свёрнутом режиме; при наведении слабее, чтобы по иконкам было легко попасть
    property real musicMix: currentMode !== modeNone ? 0 : (isHovered ? 0.25 : 1)
    Behavior on musicMix { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    readonly property real musicW: visualizer.expandW * musicMix
    readonly property real musicH: visualizer.expandH * musicMix
    readonly property real musicGlow: visualizer.glow * musicMix

    // Вспышка рамки акцентным цветом при раскрытии
    property real flash: 0
    readonly property color accentColor: theme && theme.colors ? theme.colors.accent : "#5B9BFF"
    onCurrentModeChanged: {
        playerCloseTimer.stop()
        if (currentMode !== modeNone) {
            gcTimer.stop()
            if (!autoHideMode) panelUsed = true
            flashAnim.restart()
        } else if (panelUsed) {
            gcTimer.restart()
        }
    }

    // После закрытия тяжёлой панели один раз собираем мусор (в простое)
    property bool panelUsed: false
    Timer {
        id: gcTimer
        interval: 3000
        onTriggered: {
            root.panelUsed = false
            gc()
        }
    }

    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: root; property: "flash"; to: 1; duration: 140 * root.animSpeed; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "flash"; to: 0; duration: 650 * root.animSpeed; easing.type: Easing.InOutQuad }
    }

    // Рамка: цвет из темы, меняется плавно
    property color borderColor:
        theme && theme.colors ? (theme.colors.border || "#2A2A2A") : "#2A2A2A"
    Behavior on borderColor { ColorAnimation { duration: 500; easing.type: Easing.OutQuad } }

    // ===== Управление режимами =====
    function setMode(mode) { currentMode = (currentMode === mode) ? modeNone : mode }
    function closeMode(mode) { if (currentMode === mode) currentMode = modeNone }

    readonly property var modeByName: ({
        theme: modeTheme,
        launcher: modeLauncher,
        screenshot: modeScreenshot,
        wallpaper: modeWallpaper,
        wifi: modeWifi,
        bluetooth: modeBluetooth,
        power: modePower,
        settings: modeSettings,
        player: modePlayer
    })

    // hasOwnProperty вместо `in`: имена вроде "toString" из IPC не должны проходить
    // через прототип и превращаться в «режим»-функцию
    function modeFor(name) {
        return Object.prototype.hasOwnProperty.call(modeByName, name) ? modeByName[name] : -1
    }

    function toggleByName(name) {
        var m = modeFor(name)
        if (m >= 0) setMode(m)
    }
    function closeByName(name) {
        var m = modeFor(name)
        if (m >= 0) closeMode(m)
    }

    // ===== Автозакрытие volume/brightness: один таймер на оба =====
    function showAutoHide(mode) {
        currentMode = mode
        if (isHovered) autoHideTimer.stop()
        else autoHideTimer.restart()
    }

    onIsHoveredChanged: {
        if (currentMode === modePlayer) {
            if (isHovered) playerCloseTimer.stop()
            else playerCloseTimer.restart()
        }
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

    implicitWidth: maxModeWidth + openEarRadius * 2 + hoverExpand * 2 + bouncePad * 2
    implicitHeight: topMargin + maxModeHeight + hoverExpand + bouncePad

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

    // Появление контента: всплывает сверху, растёт и наводится на резкость.
    // Слой с размытием включён только во время анимации
    component Blur: MultiEffect {
        property real amount: 0
        blurEnabled: true
        blurMax: 32
        blur: amount
    }

    // Тяжёлые панели: создаются при открытии и уничтожаются после исчезновения
    component FadeLoader: Loader {
        id: fl
        property bool shown: false
        property var box: [0, 0]     // [ширина, высота] режима
        property int inset: 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: inset
        width: box[0] - inset * 2
        height: box[1] - inset * 2
        property real reveal: 0
        property real speed: 1

        asynchronous: true
        active: shown || reveal > 0
        visible: shown || reveal > 0
        opacity: reveal

        transform: [
            Scale {
                origin.x: fl.width / 2; origin.y: 0
                xScale: 0.88 + 0.12 * fl.reveal
                yScale: xScale
            },
            Translate { y: -16 * (1 - fl.reveal) }
        ]

        layer.enabled: root.transitionBlur && shown && reveal > 0 && reveal < 1
        layer.effect: Blur { amount: 1 - fl.reveal }

        // Старт только когда компонент готов, с паузой: сначала форма, потом контент
        states: State {
            name: "in"
            when: fl.shown && fl.status === Loader.Ready
            PropertyChanges { fl.reveal: 1 }
        }
        transitions: [
            Transition {
                to: "in"
                SequentialAnimation {
                    PauseAnimation { duration: 90 * fl.speed }
                    NumberAnimation { property: "reveal"; duration: 360 * fl.speed; easing.type: Easing.OutCubic }
                }
            },
            Transition {
                from: "in"
                NumberAnimation { property: "reveal"; duration: 220 * fl.speed; easing.type: Easing.OutQuad }
            }
        ]
    }

    // То же для лёгкого содержимого, которое всегда загружено
    component Reveal: Item {
        id: rv
        property bool shown: false
        property bool blurry: true
        property int delay: 90
        property real reveal: shown ? 1 : 0
        property real speed: 1

        opacity: reveal
        visible: reveal > 0
        scale: 0.85 + 0.15 * reveal

        layer.enabled: root.transitionBlur && blurry && shown && reveal > 0 && reveal < 1
        layer.effect: Blur { amount: 1 - rv.reveal }

        Behavior on reveal {
            id: revealAnim
            SequentialAnimation {
                PauseAnimation { duration: (revealAnim.targetValue > 0 ? rv.delay : 0) * rv.speed }
                NumberAnimation {
                    duration: (revealAnim.targetValue > 0 ? 300 : 180) * rv.speed
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    // ===== КОНТЕЙНЕР =====
    Item {
        id: notchContainer
        anchors.top: parent.top
        anchors.topMargin: root.topMargin
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.alignWhenCentered: false   // без округления до целых пикселей

        width: root.animatedWidth + root.hoverW + root.musicW + root.animEar * 2
        height: root.animatedHeight + root.hoverH + root.musicH

        HoverHandler {
            onHoveredChanged: root.isHovered = hovered
        }

        // Свечение, волна и кольца: объявлены до формы, поэтому лежат позади неё
        Loader {
            anchors.fill: parent
            active: visualizer.presence > 0 && root.musicMix > 0
            sourceComponent: MusicAura {
                source: visualizer
                earSize: root.animEar
                cornerRadius: root.animRadius
                opacity: root.musicMix
            }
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
                readonly property real e: root.animEar
                readonly property real r: Math.max(0, Math.min(root.animRadius, h - e, (w - 2 * e) / 2))

                fillColor: "#000000"
                strokeColor: Qt.tint(root.borderColor,
                    Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b,
                            Math.max(root.flash, root.musicGlow)))
                strokeWidth: 1 + Math.max(root.flash, root.musicGlow) * 0.8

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

        // Полоски спектра идут за нижним краем формы и лежат позади контента
        MusicVisualizer {
            id: visualizer
            wanted: root.currentMode === root.modeNone || root.currentMode === root.modePlayer || root.autoHideMode
            x: root.animEar
            width: parent.width - root.animEar * 2
            height: parent.height
            color: root.accentColor
            sideMargin: root.animRadius
            opacity: root.musicMix
        }

        // ===== КОНТЕНТ =====
        Item {
            id: contentItem
            // Музыка растягивает только форму: содержимое стоит на месте и не дрожит
            x: root.animEar + root.musicW / 2
            width: root.animatedWidth + root.hoverW
            height: root.animatedHeight + root.hoverH
            clip: true


            // Базовое содержимое: лёгкое, всегда загружено
            Reveal {
                speed: root.animSpeed
                anchors.fill: parent
                shown: root.currentMode === root.modeNone
                blurry: false
                delay: 200

                // Клик по свободному месту острова открывает плеер (только когда играет музыка).
                // Объявлен до Row, поэтому иконки и воркспейсы получают свои клики
                MouseArea {
                    anchors.fill: parent
                    enabled: root.musicPlaying && root.currentMode === root.modeNone
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (root.soundManager) root.soundManager.play("click.wav")
                        root.setMode(root.modePlayer)
                    }
                }

                Row {
                    anchors.centerIn: parent
                    anchors.alignWhenCentered: false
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
                speed: root.animSpeed
                box: root.sizes[root.modeTheme]
                inset: 12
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
                speed: root.animSpeed
                box: root.sizes[root.modeWallpaper]
                inset: 12
                shown: root.currentMode === root.modeWallpaper
                sourceComponent: WallpaperPicker {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modeWallpaper
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                    onOpenSettings: root.currentMode = root.modeSettings
                }
            }

            FadeLoader {
                speed: root.animSpeed
                box: root.sizes[root.modeSettings]
                inset: 12
                shown: root.currentMode === root.modeSettings
                sourceComponent: SettingsPopup {
                    anchors.fill: parent
                    theme: root.theme
                    themeManager: root.themeManager
                    soundManager: root.soundManager
                    settingsManager: root.settingsManager
                    active: root.currentMode === root.modeSettings
                    enabled: active
                    onClose: root.currentMode = root.modeNone
                }
            }

            FadeLoader {
                speed: root.animSpeed
                box: root.sizes[root.modeLauncher]
                inset: 12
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
                speed: root.animSpeed
                box: root.sizes[root.modeScreenshot]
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
                speed: root.animSpeed
                box: root.sizes[root.modeWifi]
                inset: 12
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
                speed: root.animSpeed
                box: root.sizes[root.modeBluetooth]
                inset: 12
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
                speed: root.animSpeed
                box: root.sizes[root.modePower]
                inset: 12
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

            FadeLoader {
                speed: root.animSpeed
                box: root.sizes[root.modePlayer]
                inset: 12
                shown: root.currentMode === root.modePlayer
                sourceComponent: PlayerPopup {
                    anchors.fill: parent
                    theme: root.theme
                    soundManager: root.soundManager
                    active: root.currentMode === root.modePlayer
                    enabled: active
                    beat: visualizer.glow
                    spectrum: visualizer.values
                    artCache: root.artCache
                    onDraggingChanged: root.playerDragging = dragging
                }
            }

            // ----- Volume/Brightness: крошечные и частые, остаются загружены -----
            Reveal {
                speed: root.animSpeed
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.sizes[root.modeVolume][0]
                height: root.sizes[root.modeVolume][1]
                shown: root.currentMode === root.modeVolume

                VolumePopup {
                    anchors.fill: parent
                    theme: root.theme
                    manager: volumeManager
                    active: root.currentMode === root.modeVolume
                }
            }

            Reveal {
                speed: root.animSpeed
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.sizes[root.modeBrightness][0]
                height: root.sizes[root.modeBrightness][1]
                shown: root.currentMode === root.modeBrightness

                BrightnessPopup {
                    anchors.fill: parent
                    theme: root.theme
                    manager: brightnessManager
                    active: root.currentMode === root.modeBrightness
                }
            }
        }
    }

    mask: Region {
        item: notchContainer
    }
}
