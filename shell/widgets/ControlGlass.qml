import QtQuick
import qs.services

// The glass every control is made of (shaders/control.frag). It is drawn larger than the control by `pad`, because a knob
// that is being held swells beyond its track.
ShaderEffect {
    id: g
    property real pad: 0
    property rect trackR
    property rect knobR_
    property color colorOff: "transparent"
    property color colorOn: "transparent"
    property color color: "white"
    property real fillTo: 0
    property real radius: -1
    property point at                     // pointer, in the control's coordinates
    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector4d track: Qt.vector4d(trackR.x + pad, trackR.y + pad, trackR.width, trackR.height)
    readonly property vector4d knob: Qt.vector4d(knobR_.x + pad, knobR_.y + pad, knobR_.width, knobR_.height)
    readonly property vector4d cOff: Qt.vector4d(colorOff.r, colorOff.g, colorOff.b, colorOff.a)
    readonly property vector4d cOn: Qt.vector4d(colorOn.r, colorOn.g, colorOn.b, colorOn.a)
    readonly property vector4d knobC: Qt.vector4d(color.r, color.g, color.b, color.a)
    readonly property real fill: fillTo + pad
    property real glass: 0
    property real rim: 1
    readonly property real knobR: radius
    property real shadow: 0
    property real glow: 0
    readonly property vector2d touch: Qt.vector2d(at.x + pad, at.y + pad)
    property real edge: Theme.dark ? 0.30 : 0.10
    anchors.fill: parent; anchors.margins: -pad
    fragmentShader: Qt.resolvedUrl("../shaders/control.frag.qsb")
}
