import QtQuick
import Kit
// Miller columns: every folder on the way stays visible, a preview at the end
Item {
    id: v
    required property var pane
    property int active: 0
    readonly property var dir: { const it = rep.count > active ? rep.itemAt(active) : null; return it ? it.dir : pane.main; }
    property real colW: Os.setting("colW", 220)
    ListModel { id: chain }
    function reset(path) {
        const stops = [Os.home].concat(Fs.devices.map(d => d.mount).filter(m => m)).filter(b => path === b || path.startsWith(b === "/" ? "/" : b + "/")).sort((a, b) => b.length - a.length);
        const base = stops[0] ?? path, parts = path === base ? [] : path.slice(base === "/" ? 1 : base.length + 1).split("/");
        chain.clear(); let p = base; chain.append({ path: p, pick: parts.length ? (p === "/" ? "/" : p + "/") + parts[0] : "" });
        parts.forEach((x, i) => { p = (p === "/" ? "/" : p + "/") + x; chain.append({ path: p, pick: parts[i + 1] ? p + "/" + parts[i + 1] : "" }); });
        active = chain.count - 1;
        end.restart();
    }
    function enter(col, path) { while (chain.count > col + 1) chain.remove(chain.count - 1); if (path) chain.append({ path: path, pick: "" }); end.restart(); }
    function step(dx, dy) {
        if (dx > 0) { if (active < chain.count - 1) { active++; const d = rep.itemAt(active).dir; if (d.current < 0 && d.count) d.click(0, false, false); picked(active); } return -1; }
        if (dx < 0) { if (active > 0) { active--; v.pane.synced(chain.get(active).path); enter(active, chain.get(active + 1)?.path ?? ""); } return -1; }
        return Math.max(0, Math.min(dir.count - 1, dir.current < 0 ? 0 : dir.current + dy));
    }
    function picked(col) { const d = rep.itemAt(col).dir, e = d.selCount === 1 ? d.get(d.current) : null; enter(col, e && e.isDir ? e.path : ""); pane.synced(chain.get(col).path); }
    function show(i) { rep.itemAt(active)?.list.positionViewAtIndex(i, ListView.Contain); }
    Component.onCompleted: reset(pane.loc)
    Connections { target: v.pane; function onJumped() { v.reset(v.pane.loc); } }
    Timer { id: end; interval: 20; onTriggered: slide.to = Math.max(0, f.contentWidth - f.width), slide.restart() }
    NumberAnimation { id: slide; target: f; property: "contentX"; duration: Theme.med; easing.type: Easing.OutCubic }
    Flickable {
        id: f
        anchors.fill: parent
        contentWidth: row.width; contentHeight: height
        acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds; clip: true
        Row {
            id: row
            height: f.height
            Repeater {
                id: rep
                model: chain
                Item {
                    id: c
                    required property int index
                    required property string path
                    required property string pick
                    property alias dir: dm
                    property alias list: l
                    width: v.colW; height: f.height
                    DirModel {
                        id: dm
                        sortKey: v.pane.main.sortKey; sortDesc: v.pane.main.sortDesc; foldersFirst: v.pane.main.foldersFirst; showHidden: v.pane.main.showHidden
                        accept: v.pane.main.accept; dirsOnly: v.pane.main.dirsOnly; single: v.pane.main.single
                        path: c.path
                        Component.onCompleted: if (c.pick) selectPaths([c.pick])
                        onRevealed: i => l.positionViewAtIndex(i, ListView.Contain)
                    }
                    ListView {
                        id: l
                        anchors.fill: parent
                        model: dm; topMargin: 6; bottomMargin: 8; clip: true; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds; reuseItems: true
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
                            readonly property bool hot: selected && c.index === v.active && v.pane.focused
                            width: l.width; height: 25
                            Rectangle { anchors { fill: parent; leftMargin: 6; rightMargin: 6 } radius: 6; color: d.selected ? (d.hot ? Theme.accent : Theme.fillPress) : ms.dropIndex === d.index ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : "transparent" }
                            FileIcon { x: 12; width: 17; height: 17; anchors.verticalCenter: parent.verticalCenter; icon: d.icon; look: d.look; thumb: v.pane.app.cfg.previews ? d.thumb : ""; link: d.isLink; dim: d.isHidden }
                            NameLabel { x: 35; width: parent.width - 35 - (d.isDir ? 26 : 12); height: parent.height; name: d.name; isDir: d.isDir; sel: d.selected; on: d.hot; tags: d.tags; dim: d.isHidden; cfgExt: v.pane.app.cfg.extensions; editing: v.pane.renaming === d.path; onRename: t => v.pane.commitRename(d.path, t); onCancel: v.pane.renaming = "" }
                            Sym { visible: d.isDir; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } text: "chevron_right"; size: 15; color: d.hot ? Theme.accentInk : Theme.text3 }
                        }
                    }
                    ViewMouse {
                        id: ms
                        z: v.pane.renaming ? -1 : 1
                        pane: v.pane; view: l; dir: dm
                        at: (x, y) => l.indexAt(20, y + l.contentY)
                        within: r => { const o = []; for (let y = r.y; y <= r.y + r.height; y += 6) { const i = l.indexAt(20, y + l.contentY); if (i >= 0 && !o.includes(i)) o.push(i); } return o; }
                        onPressed: v.active = c.index
                        onReleased: Qt.callLater(() => { if (rep.itemAt(c.index)) v.picked(c.index); })
                    }
                    Txt { anchors.centerIn: parent; visible: dm.count === 0 && !dm.loading; text: dm.error || "Empty"; color: Theme.text3; width: parent.width - 20; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap }
                    Scroll { view: l }
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.separator }
                    MouseArea { z: 6; anchors.right: parent.right; anchors.rightMargin: -3; width: 7; height: parent.height; cursorShape: Qt.SplitHCursor; onPositionChanged: e => v.colW = Math.max(150, Math.min(480, mapToItem(c, e.x, 0).x)); onReleased: Os.setSetting("colW", v.colW) }
                }
            }
            Item {
                readonly property var sel: v.dir.selCount === 1 && v.dir.current >= 0 ? v.dir.get(v.dir.current) : null
                visible: sel && !sel.isDir; width: visible ? Math.max(300, Math.min(420, f.width - v.colW)) : 0; height: f.height
                Preview { anchors { fill: parent; margins: 14 } path: parent.visible ? parent.sel.path : ""; details: true }
            }
        }
    }
}
