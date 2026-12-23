import QtQuick
import qs.services
// "9:41" (or "9:41:07") in a font
Row {
    id: r
    property var f                            // the Face
    property string text: f.t.hm
    property real px: f.em
    property string family: f.family
    property int weight: f.weight
    property bool italic: false
    property real sx: f.sx
    property real sy: f.sy
    property real gap: -px * 0.012
    property bool secs: f.secs
    readonly property real stem: px * 0.155 * weight / 650
    spacing: gap
    Repeater {
        model: r.text.length                  // digits keep their item, so they can glide to the next value
        Loader {
            id: cell
            required property int index
            readonly property string c: r.text[index] ?? ""
            sourceComponent: c === ":" ? colon : digit
            Component { id: digit; Num { ch: cell.c; px: r.px; family: r.family; weight: r.weight; italic: r.italic; sx: r.sx; sy: r.sy; ink: r.f.ink; motion: r.f.motion } }
            Component { id: colon; Item { implicitWidth: r.stem * 1.12 * Math.min(1.4, r.sx) + r.px * 0.12 * r.sx; implicitHeight: m.implicitHeight; Num { id: m; visible: false; ch: "0"; px: r.px; family: r.family; weight: r.weight; sy: r.sy } Colon { anchors.horizontalCenter: parent.horizontalCenter; d: r.stem * 1.12; h: m.implicitHeight; ink: r.f.ink } } }
        }
    }
    Item { visible: r.secs; width: r.px * 0.10; height: 1 }
    Repeater { model: r.secs ? 2 : 0; Num { required property int index; ch: r.f.t.s[index]; px: r.px * 0.42; family: r.family; weight: r.weight; sx: r.sx; sy: r.sy; ink: r.f.ink; motion: r.f.motion; time: 380 } }
}
