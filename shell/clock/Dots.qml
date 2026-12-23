import QtQuick
import qs.services
// 5 × 7 digit made of dots or squares; dots swell and shrink when the digit changes
Item {
    id: d
    property string ch: "0"
    property real cell: 24
    property real fill: 0.8                   // dot size within its cell
    property bool square: false
    property real off: 0.14                   // how visible unlit dots are
    property color ink: "white"
    property bool motion: true
    implicitWidth: cell * 5; implicitHeight: cell * 7
    Repeater {
        model: 35
        Rectangle {
            id: q
            required property int index
            readonly property bool on: (Clocks.dot[d.ch] ?? "")[index] === "1"
            property real k: on ? 1 : 0
            Behavior on k { enabled: d.motion && !Prefs.reduceMotion; SequentialAnimation { PauseAnimation { duration: (q.index % 5) * 22 + Math.floor(q.index / 5) * 30 } NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
            visible: k > 0.01 || d.off > 0
            readonly property real z2: d.cell * (d.off > 0 ? d.fill * (0.62 + 0.38 * k) : d.fill * k)
            width: z2; height: z2; radius: d.square ? 0 : z2 / 2
            x: (index % 5 + 0.5) * d.cell - z2 / 2; y: (Math.floor(index / 5) + 0.5) * d.cell - z2 / 2
            color: d.ink; opacity: d.off > 0 ? d.off + (1 - d.off) * k : 1
            antialiasing: true
        }
    }
}
