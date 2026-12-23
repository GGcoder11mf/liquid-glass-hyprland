import QtQuick
import qs.services

// macOS settings slider: thin track, accent fill, white knob; optional tick marks.
Item {
    id: s
    property real from: 0
    property real to: 1
    property real step: 0
    property real value: 0
    property int ticks: 0
    signal moved(real value)
    implicitWidth: 200
    implicitHeight: 20
    readonly property real frac: Math.max(0, Math.min(1, (value - from) / Math.max(1e-9, to - from)))

    Rectangle {
        id: track
        x: 9; width: parent.width - 18; height: 4; radius: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
        Rectangle { width: parent.width * s.frac; height: parent.height; radius: 2; color: Theme.accent }
    }
    Repeater {
        model: s.ticks
        Rectangle {
            required property int index
            x: track.x + track.width * index / Math.max(1, s.ticks - 1) - 0.5
            y: parent.height / 2 + 6
            width: 1; height: 4
            color: Theme.text3
        }
    }
    Rectangle {
        x: track.x + track.width * s.frac - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 18; height: 18; radius: 9
        color: "white"
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.18)
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(mx) {
            let v = s.from + Math.max(0, Math.min(1, (mx - track.x) / track.width)) * (s.to - s.from);
            if (s.step > 0) v = Math.round(v / s.step) * s.step;
            s.moved(Math.max(s.from, Math.min(s.to, v)));
        }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
    }
}
