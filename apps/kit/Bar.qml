import QtQuick
// empty toolbar space: drag moves the window, double click zooms
MouseArea {
    required property var win
    acceptedButtons: Qt.LeftButton
    property point from
    property bool moved: false
    onPressed: m => { from = Qt.point(m.x, m.y); moved = false; }
    onPositionChanged: m => { if (!moved && pressed && Math.hypot(m.x - from.x, m.y - from.y) > 4) { moved = true; win.startSystemMove(); } }
    onDoubleClicked: Os.zoom()
}
