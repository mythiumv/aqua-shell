import QtQuick

// layer.effect for Classic Macintosh mode (see shaders/classic.frag)
ShaderEffect {
    property bool invertColors: true
    readonly property vector2d texSize: Qt.vector2d(Math.max(1, width / 2), Math.max(1, height / 2))
    readonly property real invert: invertColors ? 1 : 0
    fragmentShader: Qt.resolvedUrl("../shaders/classic.frag.qsb")
}
