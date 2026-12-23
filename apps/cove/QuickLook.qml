import QtQuick
import Kit
// Space: look at the selected file without opening it. Arrows walk through the folder.
Item {
    id: q
    required property var win
    property bool open: false
    readonly property var pane: win.pane
    readonly property var cur: open && pane && pane.dir.current >= 0 ? pane.dir.get(pane.dir.current) : null
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
    anchors.fill: parent; visible: t > 0.001; z: 900
    function toggle() { if (!open && !(pane.dir.current >= 0 && pane.dir.selCount)) return; open = !open; if (open) forceActiveFocus(); else pane.focusView(); }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Escape) toggle();
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { toggle(); pane.openSelected(); }
        else if (e.key === Qt.Key_Delete) pane.trash();
        else pane.navigate(e);
        e.accepted = true;
    }
    Rectangle { anchors.fill: parent; radius: 12; color: Qt.rgba(0, 0, 0, 0.35 * q.t) }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: q.toggle(); onWheel: w => w.accepted = true }
    Rectangle {
        width: parent.width - 90; height: parent.height - 70
        anchors.centerIn: parent
        scale: 0.93 + 0.07 * q.t; opacity: q.t
        radius: 16; color: Theme.sheet; border.width: 1; border.color: Theme.separator
        MouseArea { anchors.fill: parent; hoverEnabled: true }
        IconBtn { x: 10; y: 9; icon: "close"; tip: "Close (Space)"; onClicked: q.toggle() }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: parent.width - 340; horizontalAlignment: Text.AlignHCenter; text: q.cur ? q.cur.name : ""; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
        Row {
            anchors { right: parent.right; rightMargin: 10; top: parent.top; topMargin: 9 } spacing: 4
            IconBtn { icon: "chevron_left"; tip: "Previous"; onClicked: q.pane.moveCurrent(-1) }
            IconBtn { icon: "chevron_right"; tip: "Next"; onClicked: q.pane.moveCurrent(1) }
            Btn { text: "Open"; onClicked: { q.toggle(); q.pane.openSelected(); } }
        }
        Preview { anchors { fill: parent; margins: 14; topMargin: 48; bottomMargin: 40 } path: q.cur ? q.cur.path : ""; play: true; big: true }
        Txt { anchors { bottom: parent.bottom; bottomMargin: 12; horizontalCenter: parent.horizontalCenter } color: Theme.text2; font.pixelSize: 12; text: q.cur ? q.cur.comment + (q.cur.isDir ? "" : " · " + Os.bytes(q.cur.size)) + " · " + (q.pane.dir.current + 1) + " of " + q.pane.dir.count : "" }
    }
}
