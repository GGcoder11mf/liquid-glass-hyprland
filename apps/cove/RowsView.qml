import QtQuick
import Kit
// list view with sortable, resizable columns and optional groups
Item {
    id: v
    required property var pane
    readonly property var dir: pane.dir
    readonly property int rowH: 26
    readonly property var defs: ({ modified: { t: "Date Modified", w: 158 }, created: { t: "Date Created", w: 158 }, size: { t: "Size", w: 84 }, kind: { t: "Kind", w: 150 }, tags: { t: "Tags", w: 110 }, where: { t: "Where", w: 220 } })
    readonly property bool wide: !dir.path.startsWith("/")
    readonly property var cols: (wide ? ["where"] : []).concat(pane.app.cfg.columns).filter(c => defs[c])
    property var widths: Os.setting("widths", {})
    function w(c) { return widths[c] ?? defs[c].w; }
    readonly property real rest: cols.reduce((a, c) => a + w(c), 0)
    readonly property real nameW: Math.max(160, width - 24 - rest)
    function step(dx, dy) { return Math.max(0, Math.min(dir.count - 1, dir.current < 0 ? 0 : dir.current + dy)); }
    function show(i) { l.positionViewAtIndex(i, ListView.Contain); }
    function when(d) {
        const n = new Date(), day = 86400000, z = new Date(n.getFullYear(), n.getMonth(), n.getDate());
        const time = d.toLocaleTimeString(Qt.locale(), (Theme.p.clock24h ?? false) ? "HH:mm" : "h:mm AP");
        return d >= z ? "Today at " + time : d >= new Date(z - day) ? "Yesterday at " + time : d.toLocaleDateString(Qt.locale(), "d MMM yyyy") + " at " + time;
    }
    Item {
        id: head
        width: parent.width; height: 26; z: 3
        component H: Item {
            id: h
            property string key
            property string label
            property bool sizable: true
            height: 26
            Rectangle { anchors.fill: parent; color: hm.containsMouse ? Theme.fill : "transparent" }
            Txt { x: 8; width: parent.width - 26; anchors.verticalCenter: parent.verticalCenter; text: h.label; font.pixelSize: 11; font.weight: v.dir.sortKey === h.key ? Font.DemiBold : Font.Medium; color: v.dir.sortKey === h.key ? Theme.text : Theme.text2 }
            Sym { visible: v.dir.sortKey === h.key; anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter } text: v.dir.sortDesc ? "keyboard_arrow_down" : "keyboard_arrow_up"; size: 15; color: Theme.text2 }
            MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; enabled: h.key !== "where"; onClicked: e => { if (e.button === Qt.RightButton) return v.pane.columnMenu(); v.pane.sortBy(h.key); } }
            Rectangle { visible: h.sizable; width: 1; height: 14; color: Theme.separator; anchors.verticalCenter: parent.verticalCenter; x: 0 }
            MouseArea {
                visible: h.sizable; x: -4; width: 9; height: 26; cursorShape: Qt.SplitHCursor
                property real x0; property real w0
                onPressed: e => { x0 = mapToItem(head, e.x, 0).x; w0 = v.w(h.key); }
                onPositionChanged: e => { const n = Object.assign({}, v.widths); n[h.key] = Math.max(60, Math.min(420, w0 - (mapToItem(head, e.x, 0).x - x0))); v.widths = n; }
                onReleased: Os.setSetting("widths", v.widths)
            }
        }
        Row {
            x: 12
            H { key: "name"; label: "Name"; width: v.nameW; sizable: false }
            Repeater { model: v.cols; H { required property string modelData; key: modelData; label: v.defs[modelData].t; width: v.w(modelData) } }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.separator }
    }
    ListView {
        id: l
        anchors { fill: parent; topMargin: 26 }
        topMargin: 4; bottomMargin: 10
        model: v.dir
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        clip: true; reuseItems: true; cacheBuffer: 400
        section.property: v.dir.groupBy ? "section" : ""
        section.delegate: Item { required property string section; width: l.width; height: 30; Txt { x: 20; anchors { bottom: parent.bottom; bottomMargin: 5 } text: parent.section; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.text2 } }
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
            required property real size
            required property var mtime
            required property var btime
            required property string comment
            required property string orig
            width: l.width; height: v.rowH
            readonly property bool hot: selected && v.pane.focused
            readonly property color ink2: hot ? Qt.rgba(Theme.accentInk.r, Theme.accentInk.g, Theme.accentInk.b, 0.8) : Theme.text2
            Rectangle { anchors { fill: parent; leftMargin: 12; rightMargin: 12 } radius: 6; color: d.selected ? (d.hot ? Theme.accent : Theme.fillPress) : ms.dropIndex === d.index ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.3) : d.index % 2 ? Theme.stripe : "transparent" }
            FileIcon { x: 20; width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter; icon: d.icon; look: d.look; thumb: v.pane.app.cfg.previews ? d.thumb : ""; link: d.isLink; dim: d.isHidden || Ops.cutPaths.includes(d.path) }
            NameLabel {
                x: 45; width: v.nameW - 45; height: parent.height
                name: d.name; isDir: d.isDir; sel: d.selected; on: v.pane.focused; tags: d.tags; dim: d.isHidden; cfgExt: v.pane.app.cfg.extensions
                editing: v.pane.renaming === d.path
                onRename: t => v.pane.commitRename(d.path, t)
                onCancel: v.pane.renaming = ""
            }
            Row {
                x: 12 + v.nameW
                Repeater {
                    model: v.cols
                    Txt {
                        required property string modelData
                        width: v.w(modelData); height: v.rowH; leftPadding: 8; rightPadding: 8
                        font.pixelSize: 12; color: d.ink2
                        elide: modelData === "where" ? Text.ElideMiddle : Text.ElideRight
                        text: modelData === "modified" ? v.when(d.mtime) : modelData === "created" ? v.when(d.btime) : modelData === "size" ? (d.isDir ? (d.items >= 0 ? d.items + (d.items === 1 ? " item" : " items") : "—") : Os.bytes(d.size)) : modelData === "kind" ? d.comment : modelData === "tags" ? d.tags.join(", ")
                            : (d.orig || d.path).replace(/\/[^/]*$/, "").replace(Os.home, "~") || "/"
                    }
                }
            }
        }
    }
    ViewMouse {
        id: ms
        z: v.pane.renaming ? -1 : 1
        anchors.topMargin: 26
        pane: v.pane; view: l; dir: v.dir
        onName: (x, y) => x > 44 && x < 12 + v.nameW
        at: (x, y) => x < 12 || x > l.width - 12 ? -1 : l.indexAt(20, y + l.contentY)
        within: r => { const o = []; let last = -2; for (let y = r.y; y <= r.y + r.height; y += 6) { const i = l.indexAt(20, y + l.contentY); if (i >= 0 && i !== last) { o.push(i); last = i; } } return o; }
    }
    Scroll { view: l; anchors.topMargin: 28 }
}
