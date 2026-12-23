import QtQuick
import qs.services

// The running saver with what ends it: a key, a click, or moving the pointer a little (not the first event: that is only
// the pointer being found under a new surface).
Item {
    id: c
    opacity: Saver.show
    visible: opacity > 0
    onVisibleChanged: if (visible && Saver.on) forceActiveFocus()
    Component.onCompleted: if (visible && Saver.on) forceActiveFocus()
    Keys.onPressed: e => { Saver.stop(); e.accepted = true; }
    Loader { anchors.fill: parent; active: Saver.show > 0; sourceComponent: SaverView { kind: Saver.kind } }
    MouseArea {
        anchors.fill: parent; enabled: Saver.on; hoverEnabled: true; cursorShape: Qt.BlankCursor
        property point first: Qt.point(-1, -1)
        onEnabledChanged: first = Qt.point(-1, -1)
        onPositionChanged: m => { if (first.x < 0) first = Qt.point(m.x, m.y); else if (Math.hypot(m.x - first.x, m.y - first.y) > 6) Saver.stop(); }
        onPressed: Saver.stop()
        onWheel: Saver.stop()
    }
}
