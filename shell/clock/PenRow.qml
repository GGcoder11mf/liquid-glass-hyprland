import QtQuick
import qs.services
Row {
    id: r
    property var f
    property string text: f.t.hm + (f.secs ? ":" + f.t.s : "")
    property real w: 120
    property real h: 300
    property real s: 24
    property real inset: 0                    // draw this much thinner on every side, in the same place
    property real gap: s * 0.9
    property bool round: false
    property var dash: null
    property color ink: f.ink
    property bool square: false
    spacing: gap
    Repeater {
        model: r.text.length
        Loader {
            id: cell
            required property int index
            readonly property string c: r.text[index] ?? ""
            sourceComponent: c === ":" ? colon : digit
            Component { id: digit; Pen { ch: cell.c; w: r.w; h: r.h; s: r.s; sw: r.s - 2 * r.inset; round: r.round; dash: r.dash; ink: r.ink; motion: r.f.motion; time: cell.index > 5 ? 600 : 900 } }
            Component { id: colon; Colon { inset: r.inset; d: r.s * 1.12; h: r.h; ink: r.ink; square: r.square } }
        }
    }
}
