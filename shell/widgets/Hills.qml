import QtQuick
import qs.services

// Glass Hills. front = only the hills, for drawing over the clock.
ShaderEffect {
    property bool front: false
    readonly property var pal: Wall.palette
    property color skyTop: pal.top
    property color skyMid: pal.mid
    property color skyLow: pal.low
    property color h0: pal.h[0]
    property color h1: pal.h[1]
    property color h2: pal.h[2]
    property color h3: pal.h[3]
    property color h4: pal.h[4]
    property color h5: pal.h[5]
    property vector4d sun: Qt.vector4d(pal.sun.r, pal.sun.g, pal.sun.b, pal.sun.a)
    property vector2d sunPos: pal.pos
    property vector2d res: Qt.vector2d(width, height)
    property real stars: pal.stars
    property real part: front ? 1 : 0
    blending: front
    fragmentShader: Qt.resolvedUrl("../shaders/hills.frag.qsb")
}
