import QtQuick
import qs.services

// Material Symbols Rounded glyph (closest free match to SF Symbols).
// `fill` 0..1 morphs outline -> filled; size is the em box, so icons centre exactly.
Text {
    property real fill: 0
    property int size: 18
    property int weight: 400
    color: Theme.text
    font.family: Theme.symbols
    font.pixelSize: size
    font.weight: weight
    font.variableAxes: ({ "FILL": fill, "wght": weight, "opsz": Math.max(20, Math.min(48, size)), "GRAD": 0 })
    width: size
    height: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
