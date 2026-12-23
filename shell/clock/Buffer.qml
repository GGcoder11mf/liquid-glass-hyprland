import QtQuick
// Draws its content into a texture (`tex`) without showing it. Unlike a hidden layer, animations inside keep
// redrawing: Qt never repaints items it considers invisible.
Item {
    id: b
    property real ss: 2
    property alias tex: t
    default property alias content: inner.data
    Item { id: inner; anchors.fill: parent }
    ShaderEffectSource { id: t; anchors.fill: parent; sourceItem: inner; hideSource: true; visible: false; smooth: true; textureSize: Qt.size(Math.max(1, Math.ceil(b.width * b.ss)), Math.max(1, Math.ceil(b.height * b.ss))) }
}
