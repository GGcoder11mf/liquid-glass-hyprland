import QtQuick
import qs.services

// Real refracting glass inside one surface (lock screen). Must be a direct child of an item that has the
// same coordinates as `backdrop`, so x / y / size say exactly which part of it lies behind.
Item {
    id: g
    property Item backdrop
    property real radius: 24
    property real clarity: 0.35
    property color tint: Qt.rgba(0.08, 0.09, 0.13, 0.26)
    default property alias content: body.data
    readonly property real pad: 40
    ShaderEffectSource {
        id: src
        sourceItem: g.visible ? g.backdrop : null
        sourceRect: Qt.rect(g.x - g.pad, g.y - g.pad, g.width + 2 * g.pad, g.height + 2 * g.pad)
        visible: false
        smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        property var back: src
        property vector2d size: Qt.vector2d(g.width, g.height)
        property vector2d pad: Qt.vector2d(g.pad, g.pad)
        property real radius: Math.min(g.radius, g.height / 2, g.width / 2)
        property real bezel: Prefs.glassBulb
        property real depth: Math.min(38, Prefs.glassRefraction)
        property real clarity: Prefs.reduceTransparency ? 0 : g.clarity
        property real disp: Prefs.glassAberration * 1.5
        readonly property color tintC: Prefs.reduceTransparency ? Qt.rgba(0.12, 0.12, 0.15, 0.85) : g.tint
        property vector4d tint: Qt.vector4d(tintC.r, tintC.g, tintC.b, tintC.a)
        fragmentShader: Qt.resolvedUrl("../shaders/lens.frag.qsb")
    }
    Item { id: body; anchors.fill: parent }
}
