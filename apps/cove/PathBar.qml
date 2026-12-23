import QtQuick
import Kit
// clickable path at the bottom, with item count, selection size and free space
Item {
    id: b
    required property var win
    readonly property var pane: win.pane
    readonly property string p: pane ? (pane.view === "columns" ? pane.dir.path : pane.loc) : ""
    readonly property var parts: { if (!p.startsWith("/")) return [{ t: pane ? pane.title : "", p: p, i: p === "trash:" ? "delete" : p === "recents:" ? "schedule" : p.startsWith("tag:") ? "sell" : "search" }]; const home = p === Os.home || p.startsWith(Os.home + "/"), out = [home ? { t: "Home", p: Os.home, i: "home" } : { t: "Computer", p: "/", i: "hard_drive" }]; let c = home ? Os.home : ""; for (const x of p.slice(c.length).split("/").filter(x => x)) { c += "/" + x; out.push({ t: x, p: c, i: "folder" }); } return out; }
    height: 28
    Rectangle { width: parent.width; height: 1; color: Theme.separator }
    ListView {
        id: l
        anchors { left: parent.left; leftMargin: 10; right: st.left; rightMargin: 12; top: parent.top; bottom: parent.bottom }
        orientation: ListView.Horizontal; model: b.parts; clip: true; boundsBehavior: Flickable.StopAtBounds
        onCountChanged: positionViewAtEnd(); onWidthChanged: positionViewAtEnd()
        delegate: Row {
            id: c
            required property var modelData
            required property int index
            height: 28
            Hover {
                height: 22; anchors.verticalCenter: parent.verticalCenter; radius: 5; width: t.implicitWidth + 30
                active: da.containsDrag; activeColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4)
                Sym { x: 5; anchors.verticalCenter: parent.verticalCenter; size: 14; text: c.modelData.i; color: Theme.text2 }
                Txt { id: t; x: 23; anchors.verticalCenter: parent.verticalCenter; text: c.modelData.t; font.pixelSize: 12; color: c.index === b.parts.length - 1 ? Theme.text : Theme.text2 }
                onClicked: b.pane.go(c.modelData.p)
                onMiddleClicked: b.win.addTab(c.modelData.p)
                onRightClicked: b.win.menu.popup([{ text: "Open in New Tab", icon: "tab", action: () => b.win.addTab(c.modelData.p) }, { text: "Copy Path", icon: "link", action: () => Os.copyText(c.modelData.p) }, { text: "Open in Terminal", icon: "terminal", action: () => Fs.terminal(c.modelData.p) }])
                DropArea { id: da; anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => b.pane.dropOn(d, c.modelData.p) }
            }
            Sym { visible: c.index < b.parts.length - 1; anchors.verticalCenter: parent.verticalCenter; size: 13; text: "chevron_right"; color: Theme.text3 }
        }
    }
    Txt {
        id: st
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        font.pixelSize: 11; color: Theme.text2
        readonly property var d: b.pane ? b.pane.dir : null
        text: !d ? "" : (d.selCount ? d.selCount + " of " + d.count + " selected" + (d.selSize > 0 ? ", " + Os.bytes(d.selSize) : "") : d.count + (d.count === 1 ? " item" : " items") + (d.loading ? "…" : "")) + (d.freeBytes >= 0 ? "  ·  " + Os.bytes(d.freeBytes) + " free" : "")
    }
}
