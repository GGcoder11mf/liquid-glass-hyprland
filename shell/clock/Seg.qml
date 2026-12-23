import QtQuick
import QtQuick.Shapes
// seven-segment digit
Item {
    id: g
    property string ch: "8"
    property real w: 110
    property real h: 200
    property real s: 24
    property real off: 0.09
    property color ink: "white"
    property bool motion: true
    implicitWidth: w; implicitHeight: h
    readonly property var map: ({ "0": "abcdef", "1": "bc", "2": "abdeg", "3": "abcdg", "4": "bcfg", "5": "acdfg", "6": "acdefg", "7": "abc", "8": "abcdefg", "9": "abcdfg" })
    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.09, 0, g.h * 0.045, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
    component S: Shape {
        id: sh
        property string id2
        property bool vertical: false
        property real len: vertical ? g.h / 2 - g.s * 0.5 : g.w - g.s
        readonly property real t: g.s / 2
        readonly property real gp: g.s * 0.09
        width: vertical ? g.s : len; height: vertical ? len : g.s
        preferredRendererType: Shape.CurveRenderer
        opacity: (g.map[g.ch] ?? "").includes(id2) ? 1 : g.off
        Behavior on opacity { enabled: g.motion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        ShapePath {
            fillColor: g.ink; strokeColor: "transparent"; strokeWidth: -1
            PathPolyline {
                path: sh.vertical ? [Qt.point(sh.t, sh.gp), Qt.point(g.s, sh.t + sh.gp), Qt.point(g.s, sh.len - sh.t - sh.gp), Qt.point(sh.t, sh.len - sh.gp), Qt.point(0, sh.len - sh.t - sh.gp), Qt.point(0, sh.t + sh.gp), Qt.point(sh.t, sh.gp)]
                    : [Qt.point(sh.gp, sh.t), Qt.point(sh.t + sh.gp, 0), Qt.point(sh.len - sh.t - sh.gp, 0), Qt.point(sh.len - sh.gp, sh.t), Qt.point(sh.len - sh.t - sh.gp, g.s), Qt.point(sh.t + sh.gp, g.s), Qt.point(sh.gp, sh.t)]
            }
        }
    }
    S { id2: "a"; x: g.s / 2; y: 0 }
    S { id2: "g"; x: g.s / 2; y: (g.h - g.s) / 2 }
    S { id2: "d"; x: g.s / 2; y: g.h - g.s }
    S { id2: "f"; vertical: true; x: 0; y: g.s / 2 }
    S { id2: "b"; vertical: true; x: g.w - g.s; y: g.s / 2 }
    S { id2: "e"; vertical: true; x: 0; y: g.h / 2 }
    S { id2: "c"; vertical: true; x: g.w - g.s; y: g.h / 2 }
}
