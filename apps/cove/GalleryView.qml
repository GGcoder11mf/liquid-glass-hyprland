import QtQuick
import Kit
// one big preview over a filmstrip
Item {
    id: v
    required property var pane
    readonly property var dir: pane.dir
    function step(dx, dy) { return Math.max(0, Math.min(dir.count - 1, dir.current < 0 ? 0 : dir.current + (dx || dy))); }
    function show(i) { l.positionViewAtIndex(i, ListView.Contain); }
    readonly property var cur: dir.current >= 0 && dir.selCount ? dir.get(dir.current) : null
    function ensure() { if (dir.count && (dir.current < 0 || !dir.selCount)) dir.click(Math.max(0, dir.current), false, false); }
    Connections { target: v.dir; function onLoaded() { v.ensure(); } }
    Component.onCompleted: ensure()
    Preview { anchors { fill: parent; margins: 16; bottomMargin: 118 } path: v.cur ? v.cur.path : ""; details: v.width > 700; side: true }
    Rectangle { anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 104; color: Theme.stripe; Rectangle { width: parent.width; height: 1; color: Theme.separator } }
    ListView {
        id: l
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 104
        orientation: ListView.Horizontal
        model: v.dir; leftMargin: 10; rightMargin: 10; spacing: 4; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds; reuseItems: true; cacheBuffer: 600
        delegate: Item {
            id: d
            required property int index
            required property string name
            required property bool selected
            required property string look; required property string icon
            required property string thumb
            width: 82; height: 104
            Rectangle { x: 3; y: 8; width: 76; height: 88; radius: 8; color: d.selected ? (v.pane.focused ? Theme.accent : Theme.fillPress) : "transparent" }
            FileIcon { x: 12; y: 13; width: 58; height: 58; icon: d.icon; look: d.look; thumb: d.thumb }
            Txt { x: 7; y: 74; width: 68; text: d.name; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; color: d.selected && v.pane.focused ? Theme.accentInk : Theme.text }
        }
    }
    ViewMouse {
        anchors { fill: undefined; bottom: parent.bottom; left: parent.left; right: parent.right } height: 104
        pane: v.pane; view: l; dir: v.dir
        at: (x, y) => l.indexAt(x + l.contentX, 40)
        within: r => { const o = []; for (let x = r.x; x <= r.x + r.width; x += 20) { const i = l.indexAt(x + l.contentX, 40); if (i >= 0 && !o.includes(i)) o.push(i); } return o; }
        onWheel: w => { l.contentX = Math.max(l.originX - 10, Math.min(l.originX + l.contentWidth - l.width + 10, l.contentX - (w.angleDelta.y || w.angleDelta.x))); w.accepted = true; }
    }
}
