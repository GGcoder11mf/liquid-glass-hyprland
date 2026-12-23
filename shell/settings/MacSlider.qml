import QtQuick
import qs.services
import qs.widgets

// macOS Tahoe slider: thin track, white pill; held, the pill swells into a clear lens over the track.
Item {
    id: s
    property real from: 0
    property real to: 1
    property real step: 0
    property real value: 0
    property int ticks: 0
    signal moved(real value)
    implicitWidth: 200; implicitHeight: 20
    readonly property real f: Math.max(0, Math.min(1, (value - from) / Math.max(1e-9, to - from)))
    property real held: ma.pressed ? 1 : 0
    Behavior on held { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
    ControlGlass {
        readonly property real kw: 20 + 8 * s.held
        readonly property real kh: 14 + 9 * s.held
        pad: 8
        trackR: Qt.rect(3, s.height / 2 - 3, s.width - 6, 6)
        knobR_: Qt.rect(10 + (s.width - 20) * s.f - kw / 2, (s.height - kh) / 2, kw, kh)
        colorOff: Theme.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.13)
        colorOn: Theme.accent
        fillTo: 10 + (s.width - 20) * s.f
        glass: s.held; rim: 0; shadow: 0.24
    }
    Repeater {
        model: s.ticks
        Rectangle { required property int index; x: 10 + (s.width - 20) * index / Math.max(1, s.ticks - 1) - 0.5; y: s.height / 2 + 8; width: 1; height: 4; color: Theme.text3 }
    }
    MouseArea {
        id: ma
        anchors.fill: parent; anchors.margins: -3; preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function go(mx) { let v = s.from + Math.max(0, Math.min(1, (mx - 13) / (s.width - 20))) * (s.to - s.from); if (s.step > 0) v = Math.round(v / s.step) * s.step; s.moved(Math.max(s.from, Math.min(s.to, v))); }
        onPressed: m => go(m.x); onPositionChanged: m => { if (pressed) go(m.x); }
    }
}
