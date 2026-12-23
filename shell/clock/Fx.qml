import QtQuick
ShaderEffect {
    property var a
    property var b: a
    property vector2d res: Qt.vector2d(width, height)
    property real mode: 0
    property real n: 9
    property real cut: 0.5
    fragmentShader: Qt.resolvedUrl("../shaders/clockfx.frag.qsb")
}
