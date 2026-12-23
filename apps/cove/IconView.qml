import QtQuick
import Kit
Item {
    id: v
    required property var pane
    readonly property var dir: pane.dir
    readonly property int s: pane.app.cfg.iconSize
    readonly property int perRow: Math.max(1, Math.floor(g.width / g.cellWidth))
    function step(dx, dy) { const c = dir.current < 0 ? 0 : dir.current + dx + dy * perRow; return Math.max(0, Math.min(dir.count - 1, dir.current < 0 ? 0 : (c < 0 || c >= dir.count) && dy ? dir.current : c)); }
    function show(i) { g.positionViewAtIndex(i, GridView.Contain); }
    GridView {
        id: g; clip: true
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        topMargin: 10; bottomMargin: 14
        model: v.dir
        readonly property int want: v.s + Math.max(28, Math.round(v.s * 0.32)) + 12
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / want)))
        cellHeight: v.s + 48
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400; reuseItems: true
        delegate: Item {
            id: d
            required property int index
            required property string name
            required property string path
            required property bool isDir
            required property bool selected
            required property string look; required property string icon
            required property string thumb
            required property bool isLink
            required property bool isHidden
            required property var tags
            required property int items
            width: g.cellWidth; height: g.cellHeight
            readonly property bool drop: ms.dropIndex === index
            Rectangle {
                visible: d.selected || d.drop
                anchors.horizontalCenter: parent.horizontalCenter; y: 0; width: v.s + 12; height: v.s + 10; radius: 9
                color: d.drop ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35) : Theme.fill
                border.width: d.drop ? 2 : 0; border.color: Theme.accent
            }
            FileIcon { width: v.s; height: v.s; anchors.horizontalCenter: parent.horizontalCenter; y: 5; icon: d.icon; look: d.look; thumb: v.pane.app.cfg.previews ? d.thumb : ""; link: d.isLink; dim: d.isHidden || Ops.cutPaths.includes(d.path) }
            NameLabel {
                width: d.width - 8; x: 4; y: v.s + 11
                name: d.name; isDir: d.isDir; center: true; lines: 2; sel: d.selected; on: v.pane.focused; tags: d.tags; cfgExt: v.pane.app.cfg.extensions
                editing: v.pane.renaming === d.path
                onRename: t => v.pane.commitRename(d.path, t)
                onCancel: v.pane.renaming = ""
            }
        }
        remove: Transition { NumberAnimation { properties: "opacity"; to: 0; duration: Theme.fast } }
        displaced: Transition { NumberAnimation { properties: "x,y"; duration: Theme.med; easing.type: Easing.OutCubic } }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.med } }
    }
    ViewMouse {
        id: ms
        z: v.pane.renaming ? -1 : 1
        pane: v.pane; view: g; dir: v.dir
        onName: (x, y) => { const gy = y + g.contentY; return gy - Math.floor(gy / g.cellHeight) * g.cellHeight >= v.s + 8; }
        at: (x, y) => {
            const gx = x - g.x + g.contentX, gy = y + g.contentY, i = g.indexAt(gx, gy);
            if (i < 0) return -1;
            const cx = gx - Math.floor(gx / g.cellWidth) * g.cellWidth, cy = gy - Math.floor(gy / g.cellHeight) * g.cellHeight;
            return Math.abs(cx - g.cellWidth / 2) <= (cy < v.s + 10 ? v.s / 2 + 6 : g.cellWidth / 2 - 6) && cy < g.cellHeight - 6 ? i : -1;
        }
        within: r => {
            const out = [], x0 = r.x - g.x, y0 = r.y + g.contentY;
            const c0 = Math.max(0, Math.floor((x0 + 10) / g.cellWidth)), c1 = Math.min(v.perRow - 1, Math.floor((x0 + r.width - 10) / g.cellWidth));
            for (let row = Math.max(0, Math.floor((y0 + 14) / g.cellHeight)); row <= Math.floor((y0 + r.height - 4) / g.cellHeight); row++)
                for (let c = c0; c <= c1; c++) { const i = row * v.perRow + c; if (i < v.dir.count) out.push(i); }
            return out;
        }
    }
    Scroll { view: g }
}
