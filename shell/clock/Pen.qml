import QtQuick
import QtQuick.Shapes
import qs.services
// A digit drawn with one pen stroke. It un-draws itself and draws the next one.
Item {
    id: p
    property string ch: "0"
    property real w: 120
    property real h: 300
    property real s: 24                       // width of the digit's pen (sets its shape)
    property real sw: s                       // width actually drawn
    property color ink: "white"
    property bool motion: true
    property bool round: false
    property var dash: null                   // in stroke widths
    property int time: 900
    property string _old: ""
    property string _new: ch
    property real _t: 1                       // 0 … 0.4 erase, 0.4 … 1 draw
    implicitWidth: Clocks.strokeW(_new, w, s)
    implicitHeight: h
    Behavior on implicitWidth { enabled: p.motion && run.running; NumberAnimation { duration: p.time * 0.6; easing.type: Easing.InOutCubic } }
    onChChanged: {
        if (ch === _new) return;
        if (!motion || Prefs.reduceMotion) { _new = ch; return; }
        _old = _new; _t = 0; run.restart(); _new = ch;
    }
    NumberAnimation { id: run; target: p; property: "_t"; from: 0; to: 1; duration: p.time; easing.type: Easing.InOutQuad; onFinished: p._old = "" }
    component Line: Shape {
        id: ln
        property string c
        property real a: 0
        property real b: 1
        width: p.w; height: p.h
        x: (p.implicitWidth - Clocks.strokeW(c, p.w, p.s)) / 2
        visible: c !== "" && b > a + 0.001
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: p.sw; strokeColor: p.ink; fillColor: "transparent"
            capStyle: p.round || p.dash ? ShapePath.RoundCap : ShapePath.SquareCap
            joinStyle: p.round || p.dash || ln.c === "4" || ln.c === "1" ? ShapePath.RoundJoin : ShapePath.MiterJoin
            miterLimit: 4
            strokeStyle: p.dash ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: p.dash ?? [4, 2]
            trim.start: ln.a; trim.end: ln.b
            PathSvg { path: Clocks.stroke(ln.c, p.w, p.h, p.s) }
        }
    }
    Line { c: p._old; a: Math.min(1, p._t / 0.42); visible: p._old !== "" && p._t < 0.42 }
    Line { c: p._new; b: p._t >= 1 ? 1 : Math.max(0, (p._t - 0.40) / 0.60) }
}
