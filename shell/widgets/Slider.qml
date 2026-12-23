import QtQuick
import qs.services

// Control Center slider: a tall capsule that fills with white (Tahoe style) and an icon at the start.
Item {
    id: root
    property real value: 0                  // 0..1
    property string icon: ""
    property string iconMax: ""
    property bool compact: false
    readonly property bool dragging: ma.pressed
    signal moved(real value)
    implicitHeight: compact ? 22 : 28

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
        clip: true

        Rectangle {
            id: bar
            readonly property real minW: track.height
            height: parent.height
            width: minW + (track.width - minW) * Math.max(0, Math.min(1, root.value))
            radius: height / 2
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.92) : "#ffffff"
            Behavior on width { enabled: !ma.pressed; NumberAnimation { duration: Theme.fast } }
            // knob edge
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: parent.height; height: width; radius: width / 2
                color: "white"
                border.width: 0.5
                border.color: Qt.rgba(0, 0, 0, 0.12)
            }
        }
    }
    Sym {
        visible: root.icon !== ""
        x: (track.height - size) / 2
        anchors.verticalCenter: parent.verticalCenter
        size: root.compact ? 14 : 16
        text: root.icon
        fill: 1
        color: Qt.rgba(0, 0, 0, 0.6)
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(mx) {
            const v = (mx - track.height / 2) / (track.width - track.height);
            root.moved(Math.max(0, Math.min(1, v)));
        }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
