import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

WlSessionLockSurface {
    id: win

    property var state: null
    property var theme: null
    readonly property var colors: theme && theme.colors ? theme.colors : ({})
    readonly property color accent: colors.accent || "#5B9BFF"
    readonly property real u: height / 1080

    property bool ready: false
    property real lead: 0    // акцентная шторка идёт первой
    property real drop: 0    // основная догоняет
    property real intro: 0   // часы

    // Мягкая кривая: долгий разгон и очень плавная посадка
    readonly property var soft: [0.7, 0, 0.16, 1, 1, 1]
    function sync() {
        if (state.shown && ready) { exitAnim.stop(); enterAnim.restart() }
        else if (!state.shown) { enterAnim.stop(); exitAnim.restart() }
    }
    onReadyChanged: sync()
    Connections { target: win.state; function onShownChanged() { win.sync() } }

    ParallelAnimation {
        id: enterAnim
        NumberAnimation { target: win; property: "lead"; to: 1; duration: 850; easing.type: Easing.BezierSpline; easing.bezierCurve: win.soft }
        SequentialAnimation {
            PauseAnimation { duration: 170 }
            NumberAnimation { target: win; property: "drop"; to: 1; duration: 950; easing.type: Easing.BezierSpline; easing.bezierCurve: win.soft }
        }
        SequentialAnimation {
            PauseAnimation { duration: 850 }
            NumberAnimation { target: win; property: "intro"; to: 1; duration: 1500 }
        }
    }
    ParallelAnimation {
        id: exitAnim
        NumberAnimation { target: win; property: "intro"; to: 0; duration: 320; easing.type: Easing.InCubic }
        SequentialAnimation {
            PauseAnimation { duration: 220 }
            NumberAnimation { target: win; property: "drop"; to: 0; duration: 850; easing.type: Easing.BezierSpline; easing.bezierCurve: win.soft }
        }
        SequentialAnimation {
            PauseAnimation { duration: 370 }
            NumberAnimation { target: win; property: "lead"; to: 0; duration: 850; easing.type: Easing.BezierSpline; easing.bezierCurve: win.soft }
        }
    }

    color: "black"
    readonly property string shot: screen
        ? "file://" + state.shotDir + "/nyx-lock-" + screen.name + ".ppm" : ""
    Component.onCompleted: ready = true

    // Резкий снимок рабочего стола под шторкой
    Image {
        anchors.fill: parent
        source: win.shot
        cache: false
        // Рабочий стол «подплывает» на место, когда шторка уходит
        scale: 1 + 0.06 * win.lead
    }

    Rectangle {
        width: parent.width
        height: parent.height
        y: -height * (1 - win.lead)
        color: win.accent
        bottomLeftRadius: 70 * (1 - win.lead)
        bottomRightRadius: bottomLeftRadius
    }

    Rectangle {
        id: curtain
        width: parent.width
        height: parent.height
        y: -height * (1 - win.drop)
        clip: true
        bottomLeftRadius: 70 * (1 - win.drop)
        bottomRightRadius: bottomLeftRadius
        gradient: Gradient {
            GradientStop { position: 0; color: "#0D0F17" }
            GradientStop { position: 1; color: Qt.tint("#0D0F17", Qt.alpha(win.accent, 0.3)) }
        }

        // Чистый блюр экрана: стоит на месте, проявляется при открытии меню
        Item {
            y: -curtain.y
            width: curtain.width
            height: curtain.height
            opacity: win.state.menu ? 1 : 0
            Behavior on opacity {
                SequentialAnimation {
                    // Блюр уходит только после того, как меню начало складываться
                    PauseAnimation { duration: win.state.menu ? 0 : 320 }
                    NumberAnimation { duration: 600; easing.type: Easing.InOutSine }
                }
            }

            Image {
                anchors.fill: parent
                source: win.shot
                cache: false
                scale: win.state.menu ? 1.04 : 1.12
                Behavior on scale { NumberAnimation { duration: 1100; easing.type: Easing.OutCubic } }
                layer.enabled: true
                layer.effect: MultiEffect {
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blur: 1.0
                    blurMax: 64
                }
            }
        }

        // Курсор прячется, когда мышь лежит без дела
        MouseArea {
            anchors.fill: parent
            cursorShape: !win.state.menu && !still.running ? Qt.BlankCursor : Qt.ArrowCursor
            onClicked: win.state.openMenu()
        }
        Timer { id: still; interval: 2500 }
        HoverHandler { id: hover; onPointChanged: { still.restart(); win.state.poke() } }

        IdleView {
            anchors.fill: parent
            intro: win.intro
            accent: win.accent
            u: win.u
            menu: win.state.menu
            active: win.state.shown
            finger: win.state.fingerStatus === "waiting"
            px: hover.hovered ? hover.point.position.x / Math.max(1, width) - 0.5 : 0
            py: hover.hovered ? hover.point.position.y / Math.max(1, height) - 0.5 : 0
        }

        LockClock {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (win.state.menu ? 70 : 100) * win.u
            Behavior on y { NumberAnimation { duration: 900; easing.type: Easing.OutQuint } }
            size: Math.round(140 * win.u)
            intro: win.intro
            accent: win.accent
        }

        TrackIsland {
            anchors.horizontalCenter: parent.horizontalCenter
            accent: win.accent
            intro: win.intro
            u: win.u
        }

        LoginCard {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 80 * win.u
            lock: win.state
            accent: win.accent
            u: win.u
            open: win.state.menu && win.state.shown
        }

        // Сканер: внизу по центру, при открытии меню перелетает на край аватара
        FingerprintBadge {
            id: finger
            property real dock: win.state.menu ? 1 : 0
            Behavior on dock { NumberAnimation { duration: 800; easing.type: Easing.InOutCubic } }

            x: parent.width / 2 + 78 * win.u * dock - width / 2
            y: (parent.height - 170 * win.u) * (1 - dock) + (parent.height / 2 - 7 * win.u) * dock
               - height / 2 - Math.sin(dock * Math.PI) * 40 * win.u
            scale: win.u * (1 - 0.3 * dock) * (0.6 + 0.4 * win.intro)
            opacity: win.intro
            visible: win.state.fingerAvailable && opacity > 0
            status: win.state.fingerStatus
            accent: win.accent
            active: win.state.shown
            onClicked: { win.state.poke(); win.state.openMenu() }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height + 12
                text: win.state.fingerText
                color: "white"; font.pixelSize: 13
                style: Text.Outline; styleColor: "#B30B0C10"
                opacity: 1 - Math.min(1, finger.dock * 3)
            }
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onReleased: win.state.readCaps()
        Keys.onPressed: function(event) {
            event.accepted = true
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (win.state.menu) win.state.submit(); else win.state.openMenu()
            }
            else if (event.key === Qt.Key_Escape) win.state.erase(true)
            else if (event.key === Qt.Key_Backspace)
                win.state.erase(event.modifiers & Qt.ControlModifier)
            else if (event.text.length === 1 && event.text >= " " && event.text !== "\x7f")
                win.state.type(event.text)
        }
    }
}
