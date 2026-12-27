import QtQuick

// Форма острова и все музыкальные эффекты вокруг неё — один ShaderEffect.
// Во время музыки меняются только числа-юниформы: никаких Shape, SVG-путей
// и перестроения геометрии на CPU.
ShaderEffect {
    // Геометрия выреза (без учёта полей самого эффекта)
    property real shapeWidth: 0
    property real shapeHeight: 0
    property real ear: 12
    property real radius: 14

    property real flash: 0
    property real glow: 0
    property real amount: 0
    property color accent: "#5B9BFF"
    property color accent2: "#A98BFF"
    property color borderColor: "#2A2A2A"

    // Данные MusicVisualizer
    property vector4d bandsA
    property vector4d bandsB
    property vector4d bandsC
    property vector2d ring: Qt.vector2d(1, 1)
    property real phase: 0

    property real waveDepth: 22
    property real barHeight: 10

    readonly property vector2d shapeSize: Qt.vector2d(shapeWidth, shapeHeight)
    readonly property vector2d itemSize: Qt.vector2d(width, height)

    fragmentShader: Qt.resolvedUrl("shaders/island.frag.qsb")
}
