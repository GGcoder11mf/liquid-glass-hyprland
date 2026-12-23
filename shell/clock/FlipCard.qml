import QtQuick
import qs.services
// Split-flap card with a number on it
Item {
    id: c
    property var f
    property string v: "10"
    property real px: 200
    property real w: 280
    property real h: 230
    implicitWidth: w; implicitHeight: h
    property string cur: v
    property string old: v
    property real k: 1
    onVChanged: { if (!f.motion || Prefs.reduceMotion) { cur = v; old = v; return; } old = cur; cur = v; k = 0; run.restart(); }
    NumberAnimation { id: run; target: c; property: "k"; from: 0; to: 1; duration: 560; easing.type: Easing.InOutQuad; onFinished: c.old = c.cur }
    readonly property real slit: Math.max(2, h * 0.014)
    component Half: Item {
        id: hf
        property string t
        property bool upper: true
        width: c.w; height: c.h / 2 - c.slit / 2; y: upper ? 0 : c.h / 2 + c.slit / 2
        clip: true
        Rectangle { width: c.w; height: c.h; y: hf.upper ? 0 : -hf.y; radius: c.h * 0.13; color: c.f.ink; opacity: 0.26; antialiasing: true }
        Row {
            x: (c.w - width) / 2; y: (hf.upper ? 0 : -hf.y) + (c.h - height) / 2
            spacing: -c.px * 0.01
            Repeater { model: hf.t.length; Num { required property int index; ch: hf.t[index] ?? ""; px: c.px; family: c.f.family; weight: c.f.weight; ink: c.f.ink; motion: false } }
        }
    }
    Half { t: c.cur; upper: true }
    Half { t: c.old; upper: false; visible: c.k < 1 }
    Half { t: c.cur; upper: false; visible: c.k >= 1 }
    Half { t: c.old; upper: true; visible: c.k < 0.5; transform: Rotation { origin.x: c.w / 2; origin.y: c.h / 2; axis { x: 1; y: 0; z: 0 } angle: -180 * Math.min(0.5, c.k) } }
    Half { t: c.cur; upper: false; visible: c.k >= 0.5 && c.k < 1; transform: Rotation { origin.x: c.w / 2; origin.y: -c.slit / 2; axis { x: 1; y: 0; z: 0 } angle: 180 * (1 - Math.max(0.5, c.k)) } }
}
