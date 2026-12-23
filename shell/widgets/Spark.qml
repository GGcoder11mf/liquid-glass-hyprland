import QtQuick
import QtQuick.Shapes

// A small curve of values over time, filled softly below, with a dot on the latest one.
Item {
    id: s
    property var values: []
    property color ink: "white"
    readonly property real lo: Math.min(...values)
    readonly property real hi: Math.max(...values)
    readonly property var pts: values.length < 2 || width < 1 ? [] : values.map((v, i) => Qt.point(i / (values.length - 1) * (width - 6), 4 + (1 - (v - lo) / Math.max(1e-9, hi - lo)) * (height - 8)))
    Shape {
        anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1; strokeColor: "transparent"
            fillGradient: LinearGradient { x1: 0; y1: 0; x2: 0; y2: s.height; GradientStop { position: 0; color: Qt.alpha(s.ink, 0.35) } GradientStop { position: 1; color: Qt.alpha(s.ink, 0) } }
            PathPolyline { path: s.pts.length ? [Qt.point(0, s.height)].concat(s.pts, [Qt.point(s.width - 6, s.height)]) : [] }
        }
        ShapePath { strokeWidth: 2; strokeColor: s.ink; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: s.pts } }
    }
    Rectangle { visible: s.pts.length > 0; width: 7; height: 7; radius: 3.5; color: s.ink; x: s.width - 6 - 3.5; y: (s.pts[s.pts.length - 1]?.y ?? 0) - 3.5 }
}
