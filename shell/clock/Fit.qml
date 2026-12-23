import QtQuick
import QtQuick.Effects
import qs.services
// A clock face scaled to fit a box: desktop widgets, the widget gallery and the previews in Settings.
Item {
    id: q
    property string face: "classic"
    property var t: Clocks.sample
    property bool secs: false
    property bool motion: false
    property bool shadow: false
    property color ink: "white"
    property real margin: 14
    property alias family: fc.family
    property alias weight: fc.weight
    readonly property real ar: Math.max(0.1, (width - 2 * margin) / Math.max(1, height - 2 * margin))
    clip: true
    layer.enabled: shadow
    layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.35; shadowOpacity: 0.30; shadowVerticalOffset: 1; shadowColor: "black" }
    Face {
        id: fc
        anchors.centerIn: parent
        face: q.face; t: q.t; secs: q.secs; motion: q.motion; ink: q.ink
        em: 236; ss: Math.max(0.5, Math.min(2, scale * 3))
        areaH: 900
        areaW: q.ar * (({ corners: 780, horizon: 200, timeline: 230, thread: 150 })[q.face] ?? 480)
        scale: Math.min((q.width - 2 * q.margin) / Math.max(1, implicitWidth), (q.height - 2 * q.margin) / Math.max(1, implicitHeight))
    }
}
