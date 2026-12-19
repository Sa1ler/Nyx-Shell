import QtQuick

QtObject {
    // сюда приходит themeManager.theme (как в Clock.qml)
    property var theme: null

    readonly property var c: theme && theme.colors ? theme.colors : ({})

    readonly property color bg:          c.background    || "#0E1217"
    readonly property color surface:     c.surface       || "#1A1F26"
    readonly property color fg:          c.text          || "#F0F4F8"
    readonly property color muted:       c.textSecondary || "#9AA9B9"
    readonly property color accent:      c.accent        || "#5B9BFF"
    readonly property color critical:    c.error || c.danger || c.critical || "#FF5C5C"
    readonly property color border:      c.border        || "#2A323D"
    readonly property color borderHover: Qt.alpha(accent, 0.5)
    readonly property int   radius:      18
    readonly property string font:       "Inter"
}
