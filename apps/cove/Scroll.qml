import QtQuick
import Kit
// slim overlay scrollbar for a Flickable
Item {
    id: s
    required property Flickable view
    readonly property real ratio: view.contentHeight > 0 ? view.height / view.contentHeight : 1
    anchors { top: parent.top; bottom: parent.bottom; right: parent.right; margins: 2 }
    width: 12; visible: ratio < 1; z: 5
    Rectangle {
        id: th
        anchors.right: parent.right
        width: m.containsMouse || m.pressed ? 9 : 6; radius: width / 2
        height: Math.max(28, s.height * s.ratio)
        y: (s.height - height) * Math.max(0, Math.min(1, (s.view.contentY - s.view.originY) / Math.max(1, s.view.contentHeight - s.view.height)))
        color: Theme.text; opacity: m.pressed ? 0.5 : m.containsMouse ? 0.4 : s.view.moving || hold.running ? 0.3 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on width { NumberAnimation { duration: 120 } }
    }
    Timer { id: hold; interval: 700 }
    Connections { target: s.view; function onContentYChanged() { hold.restart(); } }
    MouseArea {
        id: m
        property real grab
        anchors.fill: parent; hoverEnabled: true
        function to(y) { s.view.contentY = s.view.originY + Math.max(0, Math.min(1, (y - grab) / (s.height - th.height))) * (s.view.contentHeight - s.view.height); }
        onPressed: e => { grab = e.y >= th.y && e.y <= th.y + th.height ? e.y - th.y : th.height / 2; to(e.y); }
        onPositionChanged: e => { if (pressed) to(e.y); }
    }
}
