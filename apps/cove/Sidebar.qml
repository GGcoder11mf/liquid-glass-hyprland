import QtQuick
import Kit
Item {
    id: sb
    required property var win
    readonly property var app: win.app
    readonly property string at: win.pane ? win.pane.loc : ""
    property var folded: Os.setting("folded", {})
    function fold(k) { const f = Object.assign({}, folded); f[k] = !f[k]; folded = f; Os.setSetting("folded", f); }
    readonly property var rows: {
        const r = [], sec = (k, t, l) => { if (!l.length) return; r.push({ head: k, text: t }); if (!folded[k]) r.push(...l); };
        r.push({ icon: "schedule", text: "Recents", path: "recents:" });
        sec("fav", "Favourites", Fs.places.map(p => ({ icon: p.icon, text: p.name, path: p.path, drop: true })).concat(app.cfg.favourites.filter(f => f).map(f => ({ icon: "folder", text: f.split("/").pop(), path: f, fav: true, drop: true }))));
        sec("smart", "Smart Folders", app.cfg.smart.map(s => ({ icon: "folder_managed", text: s.name, path: s.path, smart: s })));
        sec("dev", "Locations", Fs.devices.map(d => ({ icon: d.icon, text: d.name, path: d.mount, dev: d, drop: !!d.mount })).concat(win.picker ? [] : [{ icon: Fs.trashFull ? "delete" : "delete", fill: Fs.trashFull, text: "Trash", path: "trash:", drop: true }]));
        sec("tag", "Tags", ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Grey"].map(t => ({ color: { Red: Theme.red, Orange: Theme.orange, Yellow: Theme.yellow, Green: Theme.green, Blue: Theme.accents.blue, Purple: Theme.accents.purple, Grey: Theme.accents.graphite }[t], text: t, path: "tag:" + t, tag: t, drop: true })));
        return r;
    }
    ListView {
        id: l
        readonly property int sel: sb.rows.findIndex(r => r.path && (r.path === sb.at || r.smart && r.smart.id === sb.win.pane?.smartId))
        layer.enabled: true
        layer.effect: SideLens {
            tint: Theme.fillPress; corner: 7; scroll: l.contentY - l.originY
            goal: { if (l.sel < 0) return Qt.rect(0, 0, 0, 0); let y = 0; for (let i = 0; i < l.sel; i++) y += sb.rows[i].head !== undefined ? 30 : 28; return Qt.rect(9, y, l.width - 18, 28); }
        }
        anchors { fill: parent; topMargin: 52; bottomMargin: 8 }
        model: sb.rows; clip: true; boundsBehavior: Flickable.StopAtBounds; interactive: contentHeight > height
        delegate: Item {
            id: r
            required property var modelData
            required property int index
            readonly property bool head: modelData.head !== undefined
            readonly property bool cur: !head && modelData.path && sb.at === modelData.path
            width: l.width; height: head ? 30 : 28
            Txt { visible: r.head; x: 18; anchors { bottom: parent.bottom; bottomMargin: 5 } text: r.modelData.text; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.text2 }
            Sym { visible: r.head && (hm.hovered || !!sb.folded[r.modelData.head]); anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: 5 } size: 15; text: sb.folded[r.modelData.head] ? "chevron_right" : "keyboard_arrow_down"; color: Theme.text2 }
            HoverHandler { id: hm }
            Rectangle { visible: !r.head; anchors { fill: parent; leftMargin: 9; rightMargin: 9 } radius: 7; color: da.containsDrag ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : rm.pressed ? Theme.fillHover : "transparent" }
            Sym { visible: !!r.modelData.icon; x: 17; anchors.verticalCenter: parent.verticalCenter; text: r.modelData.icon ?? ""; size: 18; fill: r.modelData.fill ? 1 : 0; color: Theme.accent }
            Rectangle { visible: !!r.modelData.color; x: 20; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: r.modelData.color ?? "transparent" }
            Txt { visible: !r.head; x: 43; width: parent.width - 43 - (ej.visible ? 38 : 16); anchors.verticalCenter: parent.verticalCenter; text: r.modelData.text; color: r.modelData.dev && !r.modelData.path ? Theme.text2 : Theme.text }
            MouseArea {
                id: rm
                anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: e => {
                    const m = r.modelData;
                    if (r.head) return sb.fold(m.head);
                    if (e.button === Qt.RightButton) return sb.menu(m);
                    const open = p => e.button === Qt.MiddleButton || e.modifiers & Qt.ControlModifier ? sb.win.addTab(p) : (sb.win.pane.go(p), sb.win.pane.focusView());
                    if (m.dev && !m.path) { if (m.dev.locked) return sb.win.say("This drive is encrypted. Unlock it in a terminal: udisksctl unlock -b /dev/" + m.dev.id.split("/").pop()); return Fs.mount(m.dev.id, (p, err) => err ? sb.win.say(err) : open(p)); }
                    open(m.path);
                }
            }
            IconBtn { id: ej; visible: !!r.modelData.dev && r.modelData.dev.eject && !!r.modelData.path; anchors { right: parent.right; rightMargin: 13; verticalCenter: parent.verticalCenter } implicitWidth: 22; implicitHeight: 22; icon: "eject"; size: 15; tip: "Eject"; onClicked: sb.eject(r.modelData.dev) }
            DropArea {
                id: da
                enabled: !!r.modelData.drop; anchors.fill: parent; keys: ["text/uri-list"]
                onDropped: d => { const m = r.modelData; if (m.tag) { d.accept(Qt.CopyAction); Fs.setTags(d.urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\/[^/]*/, ""))), m.tag, true); } else sb.win.pane.dropOn(d, m.path); }
                Timer { interval: 900; running: da.containsDrag && !r.modelData.tag; onTriggered: sb.win.pane.go(r.modelData.path) }
            }
        }
    }
    DropArea {          // dropping a folder on empty sidebar space keeps it there
        anchors { fill: parent; topMargin: Math.min(parent.height, 52 + l.contentHeight) }
        keys: ["text/uri-list"]
        onDropped: d => { d.accept(Qt.CopyAction); for (const u of d.urls) { const p = decodeURIComponent(String(u).replace(/^file:\/\/[^/]*/, "")); if (Fs.isDir(p) && !sb.app.cfg.favourites.includes(p)) sb.win.favourite(p); } }
        Rectangle { anchors { fill: parent; margins: 9 } visible: parent.containsDrag; radius: 8; color: "transparent"; border.width: 1; border.color: Theme.accent; Txt { anchors.centerIn: parent; text: "Add to Sidebar"; color: Theme.text2 } }
    }
    function eject(d) { Fs.eject(d.id, err => err ? win.say("Couldn’t eject “" + d.name + "”: " + err) : Os.notify("“" + d.name + "” ejected", "You can unplug it now.")); }
    function menu(m) {
        win.menu.popup([
            { text: "Open", icon: "folder_open", enabled: !!m.path, action: () => win.pane.go(m.path) }, { text: "Open in New Tab", icon: "tab", enabled: !!m.path, action: () => win.addTab(m.path) }, { text: "Open in New Window", icon: "select_window", enabled: !!m.path, action: () => app.open(m.path) },
            m.path === "trash:" ? { sep: true } : null, m.path === "trash:" ? { text: "Empty Trash…", icon: "delete_forever", danger: true, enabled: Fs.trashFull, action: () => win.emptyTrash() } : null,
            m.fav ? { sep: true } : null, m.fav ? { text: "Move Up", icon: "arrow_upward", enabled: app.cfg.favourites.indexOf(m.path) > 0, action: () => { const f = app.cfg.favourites.slice(), i = f.indexOf(m.path); f.splice(i - 1, 0, f.splice(i, 1)[0]); app.cfg.put("favourites", f); } } : null, m.fav ? { text: "Remove from Sidebar", icon: "star", action: () => win.favourite(m.path) } : null,
            m.smart ? { sep: true } : null, m.smart ? { text: "Rename…", icon: "edit", action: () => { win.pane.go(m.path); win.pane.nameSmart(); } } : null,
            m.smart ? { text: "Move Up", icon: "arrow_upward", enabled: app.cfg.smart.findIndex(s => s.id === m.smart.id) > 0, action: () => { const f = app.cfg.smart.slice(), i = f.findIndex(s => s.id === m.smart.id); f.splice(i - 1, 0, f.splice(i, 1)[0]); app.cfg.put("smart", f); } } : null,
            m.smart ? { text: "Delete Smart Folder", icon: "delete", danger: true, action: () => app.cfg.put("smart", app.cfg.smart.filter(s => s.id !== m.smart.id)) } : null,
            m.dev && m.dev.eject && m.path ? { sep: true } : null, m.dev && m.dev.eject && m.path ? { text: "Eject", icon: "eject", action: () => eject(m.dev) } : null,
            m.path && m.path.startsWith("/") ? { sep: true } : null, m.path && m.path.startsWith("/") ? { text: "Get Info", icon: "info", action: () => win.info([m.path]) } : null]);
    }
}
