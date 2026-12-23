import QtQuick
import Kit
// ⌃K: type to jump to a tab, run any command, open a bookmark or go somewhere
Item {
    id: p
    property var win
    property bool open: false
    property int sel: 0
    anchors.fill: parent; z: 1200; visible: t > 0.001
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
    function show() { f.text = ""; sel = 0; open = true; f.input.forceActiveFocus(); }
    function shut() { open = false; win.cur?.view.forceActiveFocus(); }
    readonly property var hits: {
        if (!open) return [];
        const q = f.text.trim().toLowerCase(), ws = q.split(/\s+/), ok = s => ws.every(x => s.toLowerCase().includes(x)), l = [];
        for (const x of win.all()) if (x !== win.cur && ok(x.title + " " + x.url)) l.push({ kind: "Tab", icon: "tab", text: x.title, run: () => win.show(x.key) });
        const tabs = l.splice(q ? 5 : 4);
        for (const c of win.commands()) if (c.on !== false && ok(c.text)) l.push(Object.assign({ kind: "" }, c));
        if (q) for (const b of Rip.bookmarks) if (ok(b.title + " " + b.url)) l.push({ kind: "Bookmark", icon: "star", text: b.title, run: () => win.add(b.url, {}) });
        if (q) l.push({ kind: "Go", icon: "search", text: f.text, run: () => win.add(Rip.resolve(f.text, win.cfg.engine), {}) });
        return l.slice(0, 60);
    }
    function run(i) { const h = hits[i]; shut(); if (h) Qt.callLater(h.run); }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.22 * p.t) }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: p.shut(); onWheel: e => e.accepted = true }
    Rectangle {
        width: Math.min(600, parent.width - 60); height: 58 + Math.min(9, p.hits.length) * 38 + (p.hits.length ? 8 : 0)
        Behavior on height { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        x: (parent.width - width) / 2; y: 96 - 12 * (1 - p.t); opacity: p.t; radius: 18; color: Theme.sheet; border.width: 1; border.color: Theme.separator; clip: true
        MouseArea { anchors.fill: parent }
        Sym { x: 18; y: 19; text: "bolt"; size: 20; color: Theme.accent }
        Field {
            id: f; x: 46; y: 12; width: parent.width - 60; height: 34; placeholder: "Search tabs, commands and bookmarks"
            onTextChanged: p.sel = 0
            onEscaped: p.shut()
            input.Keys.onPressed: e => {
                if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) p.sel = Math.min(p.hits.length - 1, p.sel + 1); else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) p.sel = Math.max(0, p.sel - 1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) p.run(p.sel); else if (e.key === Qt.Key_Escape) p.shut(); else return;
                e.accepted = true; lv.positionViewAtIndex(p.sel, ListView.Contain);
            }
        }
        ListView {
            id: lv; x: 8; y: 56; width: parent.width - 16; height: parent.height - 62; model: p.hits; clip: true; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: it
                required property var modelData
                required property int index
                width: lv.width; height: 38; radius: 10; color: p.sel === index ? Theme.accent : "transparent"
                readonly property color ink: p.sel === index ? "white" : Theme.text
                Sym { x: 12; anchors.verticalCenter: parent.verticalCenter; text: it.modelData.icon ?? "chevron_right"; size: 18; color: it.ink }
                Txt { x: 42; height: 38; width: parent.width - 150; text: it.modelData.text; color: it.ink }
                Txt { anchors { right: parent.right; rightMargin: 12 } height: 38; text: it.modelData.kind || it.modelData.keys || ""; color: it.ink; opacity: 0.6; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: p.sel = it.index; onClicked: p.run(it.index) }
            }
        }
    }
}
