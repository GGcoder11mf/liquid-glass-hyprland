import QtQuick
import Kit
// smart field: address, search, suggestions, site menu
Item {
    id: a
    required property var win
    readonly property var tab: win.cur
    readonly property alias input: t
    property var sugg: []
    property var words: []
    property int sel: -1
    property string typed: ""
    readonly property bool editing: t.activeFocus
    function focusIt() { t.forceActiveFocus(); t.selectAll(); }
    function go(s, bg) { const u = Rip.resolve(s, win.app.cfg.engine); if (!String(u)) return; if (bg) win.add(u, {}); else tab.go(u); sugg = []; words = []; }
    function refresh() {
        const s = typed.trim(); sel = -1;
        if (!s) { sugg = []; words = []; return; }
        const tabs = win.all().filter(x => x !== tab && x.url && (x.title + x.url).toLowerCase().includes(s.toLowerCase())).slice(0, 2).map(x => ({ tab: x, title: x.title, url: x.url, icon: x.icon }));
        sugg = tabs.concat(Rip.match(s, 5)); if (win.app.cfg.suggest && !win.secret && !/^[a-z]+:\/\/|^[^ ]+\.[a-z]{2,}\//i.test(s)) sg.restart(); else words = [];
    }
    readonly property var list: { const l = []; if (typed.trim()) { const w = typed.trim(), u = String(Rip.resolve(w, win.app.cfg.engine)), search = u === String(Rip.resolve(w + " ", win.app.cfg.engine)) && !/^\S+\.\S+$|^[a-z]+:|^\/|^localhost/i.test(w); l.push({ kind: search ? "search" : "globe", title: w, url: search ? w : u }); } for (const s of sugg) l.push(Object.assign({ kind: s.tab ? "tab" : s.mark ? "star" : "history" }, s)); for (const w of words) if (w !== typed.trim()) l.push({ kind: "search", title: w, url: w }); return l.slice(0, 10); }
    Timer { id: sg; interval: 140; onTriggered: { const s = a.typed; Rip.suggest(s, l => { if (a.typed === s) a.words = l.slice(0, 5); }); } }
    Rectangle {
        anchors.fill: parent; radius: 9
        color: a.editing ? (Theme.dark ? "#3a3a3e" : "#ffffff") : hv.hovered ? Theme.fillHover : Theme.fill
        border.width: a.editing ? 2 : 0; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.65)
        HoverHandler { id: hv }
        IconBtn { id: site; x: 2; y: 2; width: 26; height: parent.height - 4; size: 16; icon: !a.tab || a.tab.blank ? "search" : a.tab.secure ? "lock" : a.tab.url.startsWith("http") ? "lock_open" : "draft"; ink: a.tab && !a.tab.blank && !a.tab.secure && a.tab.url.startsWith("http") ? Theme.orange : Theme.text2; tip: "Site settings"; onClicked: a.win.siteMenu(site) }
        TextInput {
            id: t
            anchors { left: site.right; right: ends.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
            verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
            opacity: a.editing ? 1 : 0
            font.family: Theme.font; font.pixelSize: Theme.md; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: Theme.accentInk; renderType: Text.NativeRendering
            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText
            onActiveFocusChanged: { if (activeFocus) { text = a.tab ? a.tab.url : ""; selectAll(); } a.typed = ""; a.sugg = []; a.words = []; }
            onTextEdited: { a.typed = text; a.refresh(); }
            Keys.onPressed: e => {
                const n = a.list.length;
                if ((e.key === Qt.Key_Down || e.key === Qt.Key_Up) && n) { a.sel = (a.sel + (e.key === Qt.Key_Down ? 1 : -1) + n) % n; text = a.list[a.sel].url; e.accepted = true; }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { const i = a.sel >= 0 ? a.list[a.sel] : null; if (i && i.tab) a.win.show(i.tab.key); else a.go(e.modifiers & Qt.ControlModifier && !/[ .]/.test(text) ? text + ".com" : text, e.modifiers & Qt.AltModifier); a.tab.view.forceActiveFocus(); e.accepted = true; }
                else if (e.key === Qt.Key_Escape) { if (a.list.length) { a.typed = ""; a.sugg = []; a.words = []; text = a.tab.url; selectAll(); } else a.tab.view.forceActiveFocus(); e.accepted = true; }
            }
            Txt { anchors.fill: parent; visible: t.text === ""; text: "Search or enter an address"; color: Theme.text3 }
        }
        Txt { visible: !a.editing; anchors { left: site.right; right: ends.left; top: parent.top; bottom: parent.bottom } horizontalAlignment: Text.AlignHCenter; color: a.tab && !a.tab.blank ? Theme.text : Theme.text3; text: !a.tab || a.tab.blank ? "Search or enter an address" : a.win.app.cfg.fullUrl || !a.tab.host ? a.tab.url : a.tab.host.replace(/^www\./, "") }
        MouseArea { visible: !a.editing; anchors { left: site.right; right: ends.left; top: parent.top; bottom: parent.bottom } cursorShape: Qt.IBeamCursor; onClicked: a.focusIt() }
        Row {
            id: ends
            anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
            visible: !!a.tab && !a.tab.blank && !a.editing; width: visible ? implicitWidth : 2
            component B: IconBtn { width: 26; height: a.height - 4; size: 16; ink: Theme.text2 }
            B { visible: Math.abs((a.tab?.view.zoomFactor ?? 1) - 1) > 0.01; width: 40; Txt { anchors.centerIn: parent; text: Math.round((a.tab?.view.zoomFactor ?? 1) * 100) + "%"; font.pixelSize: 11 } tip: "Actual size"; onClicked: a.win.zoom(0) }
            B { visible: (a.tab?.accounts.length ?? 0) > 0; icon: "key"; ink: Theme.accent; tip: "Fill in a saved password"; onClicked: a.win.menu.popupAt(this, a.tab.accounts.map(x => ({ text: x.user || "Saved password", icon: "person", action: () => a.tab.fill(x) }))) }
            B { icon: "article"; active: a.tab?.reading ?? false; tip: "Reader  ⇧⌃R"; onClicked: a.tab.read() }
            B { icon: "star"; readonly property bool on: { Rip.bookmarks; return !!a.tab && !!Rip.bookmarkOf(a.tab.url).url; } fill: on ? 1 : 0; ink: on ? Theme.yellow : Theme.text2; tip: "Bookmark  ⌃D"; onClicked: a.win.mark() }
            B { icon: a.tab?.view.loading ? "close" : "refresh"; tip: a.tab?.view.loading ? "Stop" : "Reload  ⌃R"; onClicked: a.tab.view.loading ? a.tab.view.stop() : a.tab.reload(false) }
        }
        Item { clip: true; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 8; rightMargin: 8 } height: 2; Rectangle { height: 2; radius: 1; color: Theme.accent; width: parent.width * (a.tab?.view.loadProgress ?? 0) / 100; opacity: a.tab?.view.loading ? 1 : 0; Behavior on width { NumberAnimation { duration: 180 } } Behavior on opacity { NumberAnimation { duration: 260 } } } }
    }
    Rectangle {
        visible: a.editing && a.list.length > 0
        y: a.height + 6; width: parent.width; height: a.list.length * 32 + 10; radius: 12; z: 50
        color: Theme.dark ? "#f52a2a2e" : "#fafafafc"; border.width: 1; border.color: Theme.separator
        Column {
            x: 5; y: 5; width: parent.width - 10
            Repeater {
                model: a.list
                Rectangle {
                    id: r
                    required property var modelData
                    required property int index
                    readonly property bool on: a.sel === index
                    width: parent.width; height: 32; radius: 7; color: on ? Theme.accent : rm.containsMouse ? Theme.fillHover : "transparent"
                    Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; visible: !fi.visible; size: 16; text: ({ search: "search", globe: "language", star: "star", history: "history", tab: "tab" })[r.modelData.kind]; color: r.on ? Theme.accentInk : Theme.text2 }
                    Favicon { id: fi; x: 9; anchors.verticalCenter: parent.verticalCenter; visible: !!r.modelData.icon; icon: r.modelData.icon ?? "" }
                    Txt { id: ti; x: 34; height: 32; width: Math.min(implicitWidth, parent.width * 0.62); text: r.modelData.title || r.modelData.url; color: r.on ? Theme.accentInk : Theme.text }
                    Txt { anchors { left: ti.right; leftMargin: 8; right: parent.right; rightMargin: 10 } height: 32; font.pixelSize: 12; color: r.on ? Theme.accentInk : Theme.text2; opacity: 0.85; text: r.modelData.kind === "tab" ? "— Switch to tab" : r.modelData.kind === "search" ? (r.index === 0 ? "— Search " + a.win.app.engineName() : "") : r.modelData.kind === "globe" ? "" : "— " + String(r.modelData.url).replace(/^https?:\/\/(www\.)?/, "") }
                    MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onPressed: e => { const m = r.modelData; if (m.tab) a.win.show(m.tab.key); else a.go(m.url, e.modifiers & Qt.ControlModifier); a.tab.view.forceActiveFocus(); } }
                }
            }
        }
    }
}
