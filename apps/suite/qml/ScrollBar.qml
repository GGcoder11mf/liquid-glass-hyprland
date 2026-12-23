import QtQuick
import Kit
// overlay scrollbar: appears while scrolling or near the edge
Item {
    id: s
    required property Flickable flick
    readonly property real ratio: flick.visibleArea.heightRatio
    anchors { right: flick.right; top: flick.top; bottom: flick.bottom; margins: 2 }
    width: 10
    visible: ratio < 0.999
    opacity: flick.moving || hv.hovered || drag.pressed || t.running ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.med } }
    HoverHandler { id: hv }
    Timer { id: t; interval: 700 }
    Connections { target: s.flick; function onContentYChanged() { t.restart(); } }
    Rectangle {
        id: th
        width: hv.hovered || drag.pressed ? 8 : 5; radius: width / 2; anchors.right: parent.right; anchors.rightMargin: 1
        height: Math.max(28, s.height * s.ratio)
        y: s.ratio < 1 ? (s.height - height) * Math.max(0, Math.min(1, s.flick.visibleArea.yPosition / (1 - s.ratio))) : 0
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.42) : Qt.rgba(0, 0, 0, 0.36)
        Behavior on width { NumberAnimation { duration: Theme.fast } }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        property real off
        onPressed: m => { off = m.y >= th.y && m.y <= th.y + th.height ? m.y - th.y : th.height / 2; go(m.y); }
        onPositionChanged: m => go(m.y)
        function go(y) { const f = Math.max(0, Math.min(1, (y - off) / Math.max(1, s.height - th.height))); s.flick.contentY = s.flick.originY + f * Math.max(0, s.flick.contentHeight - s.flick.height); }
    }
}
