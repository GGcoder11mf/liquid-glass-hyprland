import QtQuick
import qs.services
// Odometer reel: the digit in the middle, its neighbours fading above and below
Item {
    id: r
    property var f
    property int v: 0
    property int count: 10                    // 0 … count - 1
    property real px: 200
    property real cell: px * 0.92
    property bool shown: true
    implicitWidth: px * 0.66 * f.sx; implicitHeight: cell * 2.72
    property real pos: v
    property bool _on: false
    Component.onCompleted: _on = true
    onVChanged: { let t = v; const d = v - ((pos % count) + count) % count; go.to = Math.round(pos) + (d < -count / 2 ? d + count : d > count / 2 ? d - count : d); if (_on && f.motion && !Prefs.reduceMotion) go.restart(); else pos = v; }
    NumberAnimation { id: go; target: r; property: "pos"; duration: 720; easing.type: Easing.InOutCubic; onFinished: r.pos = r.v }
    Repeater {
        model: r.count
        Num {
            required property int index
            readonly property real d: { let x = index - r.pos; x = ((x + r.count / 2) % r.count + r.count) % r.count - r.count / 2; return x; }      // wraps, so 9 rolls on to 0
            visible: Math.abs(d) < 1.45
            x: (r.implicitWidth - width) / 2; y: r.implicitHeight / 2 + d * r.cell - height / 2
            opacity: Math.max(0, 1 - Math.abs(d) * 0.80) ** 0.9
            scale: 1 - Math.min(1, Math.abs(d)) * 0.16
            ch: String(index); px: r.px; family: r.f.family; weight: r.f.weight; sx: r.f.sx; ink: r.f.ink; motion: false
        }
    }
}
