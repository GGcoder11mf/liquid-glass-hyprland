import QtQuick
import Kit
// One folder view with its own history. All commands on files start here.
FocusScope {
    id: p
    required property var win
    readonly property var app: win.app
    property string loc: ""
    property string view: app.cfg.view
    property var past: []
    property var ahead: []
    property string renaming: ""
    property var pendingSelect: []
    readonly property bool focused: win.active && win.pane === p
    readonly property alias main: mainDir
    readonly property var dir: view === "columns" && ld.item ? ld.item.dir : mainDir
    readonly property bool trashView: loc === "trash:"
    readonly property bool virt: !loc.startsWith("/")
    readonly property string title: loc === "trash:" ? "Trash" : loc === "recents:" ? "Recents" : loc.startsWith("tag:") ? loc.slice(4) : smart ? smart.name : searching ? (words ? "Searching “" + words + "”" : query ? "Search" : "New Smart Folder") : loc === "/" ? "Computer" : loc.split("/").pop()
    // a search is a place: "search:FOLDER?words kind:pdf modified:week". A smart folder is a search with a name.
    readonly property bool searching: loc.startsWith("search:")
    readonly property string query: searching ? loc.split("?").slice(1).join("?") : ""
    readonly property string words: query.split(" ").filter(x => x && !/^(kind|size|ext|modified|tag|in):/i.test(x)).join(" ")
    property string smartId: ""
    readonly property var smart: searching ? app.cfg.smart.find(s => s.id === smartId) ?? app.cfg.smart.find(s => s.path === loc) ?? null : null
    property string home: ""                                    // where the search was started
    function term(k) { return query.split(" ").find(x => x.startsWith(k + ":"))?.slice(k.length + 1) ?? ""; }
    function setTerm(k, v) { const l = query.split(" ").filter(x => x && !x.startsWith(k + ":")); if (v) l.push(k + ":" + v); focusView(); jump("search:" + base + "?" + l.join(" ")); }
    function setScope(d) { focusView(); jump("search:" + d + "?" + query); }
    function nameSmart() { sbar.name(); }
    function newSmart() { home = virt ? "" : loc; smartId = ""; go("search:" + Os.home + "?"); }
    function saveSmart(name) {
        const l = app.cfg.smart.slice(), i = smart ? l.findIndex(s => s.id === smart.id) : -1, id = i >= 0 ? smart.id : "s" + Date.now().toString(36);
        const o = { id: id, name: name.trim() || smart?.name || "Smart Folder", path: loc };
        i >= 0 ? l[i] = o : l.push(o); app.cfg.put("smart", l); smartId = id;
    }
    readonly property string base: loc.startsWith("search:") ? loc.slice(7).split("?")[0] : virt ? Os.home : loc
    signal jumped
    function activeFocusOK() { return focused && !renaming; }
    function focusView() { win.pane = p; if (!renaming) p.forceActiveFocus(); }

    // ── moving around ──
    function go(path, select) {
        if (!path) return;
        if (path.startsWith("/") && !Fs.isDir(path)) { win.say("“" + path + "” isn’t there any more."); return; }
        if (path !== loc && loc) { past = past.concat([{ loc: loc, at: mainDir.current >= 0 ? mainDir.get(mainDir.current).path : "" }]).slice(-100); ahead = []; }
        jump(path, select);
    }
    function jump(path, select) {
        renaming = ""; const sm = app.cfg.smart.find(s => s.path === path); if (sm) smartId = sm.id; else if (!path.startsWith("search:")) smartId = ""; loc = path;
        const o = app.cfg.dirViews[path];
        view = win.picker ? (path.startsWith("/") || win.pickView !== "columns" ? win.pickView : "list") : o?.view ?? (path.startsWith("search:") || path === "recents:" || path === "trash:" ? "list" : app.cfg.view === "columns" && !path.startsWith("/") ? "list" : app.cfg.view);
        mainDir.sortKey = o?.sort ?? (path === "trash:" ? "modified" : path.startsWith("/") ? app.cfg.sort : "name");
        mainDir.sortDesc = o?.desc ?? (path === "trash:" ? true : path.startsWith("/") ? app.cfg.desc : false);
        mainDir.groupBy = o?.group ?? "";
        mainDir.path = path;
        if (select && select.length) mainDir.selectPaths(select);
        jumped();
    }
    function synced(path) { if (path !== loc) { past = past.concat([{ loc: loc, at: "" }]).slice(-100); ahead = []; loc = path; mainDir.path = path; } }
    function back() { if (!past.length) return; const h = past[past.length - 1]; ahead = [{ loc: loc, at: "" }].concat(ahead); past = past.slice(0, -1); jump(h.loc, h.at ? [h.at] : [loc]); }
    function forward() { if (!ahead.length) return; const h = ahead[0]; past = past.concat([{ loc: loc, at: "" }]); ahead = ahead.slice(1); jump(h.loc, h.at ? [h.at] : []); }
    function up() { if (loc.startsWith("search:")) return go(base); if (virt || loc === "/") return; go(loc.replace(/\/[^/]*$/, "") || "/", [loc]); }
    function search(q) { if (!q) { if (loc.startsWith("search:")) go(base); return; } if (!searching) home = virt ? "" : loc; const t = "search:" + base + "?" + q; loc.startsWith("search:") ? jump(t) : go(t); }
    function openTab(path) { win.addTab(path); }
    function setView(v) { if (v === "columns" && virt) return win.say("Columns only work inside folders."); view = v; remember("view", v); if (v === "columns") Qt.callLater(jumped); p.forceActiveFocus(); }
    // a view choice is remembered for this folder, and becomes the default for folders without their own
    function remember(k, v) {
        if (win.picker) { if (k === "view") win.setPickView(v); return; }
        const d = Object.assign({}, app.cfg.dirViews), o = Object.assign({}, d[loc] ?? {});
        o[k] = v; d[loc] = o; const ks = Object.keys(d); if (ks.length > 400) delete d[ks[0]];
        app.cfg.put("dirViews", d);
    }
    function sortBy(k) { if (mainDir.sortKey === k) mainDir.sortDesc = !mainDir.sortDesc; else { mainDir.sortKey = k; mainDir.sortDesc = ["modified", "created", "opened", "size"].includes(k); } remember("sort", mainDir.sortKey); remember("desc", mainDir.sortDesc); }
    function zoom(d) { app.cfg.put("iconSize", Math.max(32, Math.min(256, app.cfg.iconSize + d))); }

    // ── files ──
    readonly property var sel: dir.selected
    function openSelected() {
        const l = sel; if (win.picker) return win.accept(); if (!l.length) return;
        if (trashView) return win.say("Put items back before opening them.");
        const dirs = l.filter(x => Fs.isDir(x)), files = l.filter(x => !Fs.isDir(x));
        if (files.length > 12) return win.ask("Open " + files.length + " files at once?", "Open", () => Fs.open(files));
        if (files.length === 1 && /\.(zip|7z|rar|tar|tgz|tbz2?|txz|tar\.\w+|gz|xz|zst)$/i.test(files[0])) { Ops.extract(files[0], files[0].replace(/\/[^/]*$/, "")); return; }
        if (files.length) Fs.open(files);
        if (dirs.length === 1 && !files.length) go(dirs[0]); else for (const d of dirs) win.addTab(d);
    }
    function beginRename() { const l = sel; if (trashView || !l.length) return; if (l.length > 1) return win.renameMany(l); renaming = l[0]; }
    function commitRename(path, to) { renaming = ""; const e = Ops.rename(path, to); if (e) win.say(e); p.forceActiveFocus(); }
    function trash() {
        const l = sel; if (!l.length || win.picker) return;
        if (trashView) return erase();
        const next = Math.min(...l.map(x => dir.indexOf(x))), rest = dir.count - l.length;
        const run = () => { Ops.trash(l); after.next = rest > 0 ? Math.min(next, rest - 1) : -1; after.restart(); };
        if (app.cfg.confirmTrash) win.ask(l.length === 1 ? "Move “" + l[0].split("/").pop() + "” to the Trash?" : "Move " + l.length + " items to the Trash?", "Move to Trash", run); else run();
    }
    Timer { id: after; property int next: -1; interval: 260; onTriggered: if (next >= 0 && p.dir.selCount === 0 && next < p.dir.count) p.dir.click(next, false, false) }
    function erase() { const l = sel; if (l.length && !win.picker) win.ask(l.length === 1 ? "Delete “" + dir.get(dir.indexOf(l[0])).name + "” forever?" : "Delete " + l.length + " items forever?", "Delete", () => Ops.erase(l), "You can’t undo this.", true); }
    function newFolder(withSel) { if (virt) return; const r = Ops.makeFolder(loc, withSel ? "New Folder With Items" : "untitled folder", withSel ? sel : []); if (r.startsWith("!")) win.say(r.slice(1)); else { nameIt.path = r; nameIt.tries = 0; nameIt.restart(); } }
    function newFile(templ) { if (virt) return; const r = Ops.makeFile(loc, templ ? templ.split("/").pop() : "untitled.txt", templ ?? ""); if (r.startsWith("!")) win.say(r.slice(1)); else { nameIt.path = r; nameIt.tries = 0; nameIt.restart(); } }
    Timer { id: nameIt; property string path; property int tries; interval: 60; repeat: true; onTriggered: { if (p.dir.indexOf(path) >= 0) { stop(); p.dir.selectPaths([path]); p.renaming = path; } else if (++tries > 30) stop(); } }
    function paste() { if (!virt) Ops.paste(loc); }
    function dropOn(d, target) {
        if (!target.startsWith("/") && target !== "trash:") return;
        const l = d.urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\/[^/]*/, ""))).filter(u => u.startsWith("/"));
        if (!l.length) { d.accepted = false; return; }
        d.accept(Qt.CopyAction);                         // the source must never delete: moving is done here
        if (target === "trash:") return Ops.trash(l);
        if (win.dragCopy || !(d.supportedActions & Qt.MoveAction) || !l.every(x => Ops.sameDrive(x, target))) return Ops.copy(l, target);
        const m = l.filter(x => (x.replace(/\/[^/]*$/, "") || "/") !== target);
        if (m.length) Ops.move(m, target);
    }
    function startDrag() { win.startDrag(sel, dir); }

    // ── keyboard ──
    function moveCurrent(d) { const i = Math.max(0, Math.min(dir.count - 1, dir.current + d)); dir.click(i, false, false); ld.item?.show(i); }
    function navigate(e) {
        const shift = e.modifiers & Qt.ShiftModifier, ctrl = e.modifiers & Qt.ControlModifier, v = ld.item;
        const to = i => { if (i < 0 || !dir.count) return; ctrl ? dir.current = i : dir.click(i, false, shift); v.show(i); if (view === "columns") v.picked(v.active); };
        switch (e.key) {
        case Qt.Key_Left: to(v.step(-1, 0)); return true;
        case Qt.Key_Right: to(v.step(1, 0)); return true;
        case Qt.Key_Up: to(v.step(0, -1)); return true;
        case Qt.Key_Down: to(v.step(0, 1)); return true;
        case Qt.Key_Home: to(0); return true;
        case Qt.Key_End: to(dir.count - 1); return true;
        case Qt.Key_PageUp: to(Math.max(0, dir.current - 20)); return true;
        case Qt.Key_PageDown: to(Math.min(dir.count - 1, dir.current + 20)); return true;
        }
        return false;
    }
    Keys.onPressed: e => {
        const c = e.modifiers & Qt.ControlModifier, s = e.modifiers & Qt.ShiftModifier, a = e.modifiers & Qt.AltModifier, k = e.key;
        e.accepted = true;
        if (a && k === Qt.Key_Left || k === Qt.Key_Back) back();
        else if (a && k === Qt.Key_Right || k === Qt.Key_Forward) forward();
        else if ((a || c) && k === Qt.Key_Up) up();
        else if ((a || c) && k === Qt.Key_Down) openSelected();
        else if (k === Qt.Key_Backspace && !c) up();
        else if (navigate(e)) ;
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) a ? win.info(sel) : openSelected();
        else if (k === Qt.Key_F2) beginRename();
        else if (k === Qt.Key_Delete || (c && k === Qt.Key_Backspace)) s ? erase() : trash();
        else if (k === Qt.Key_Space) c ? dir.click(dir.current, true, false) : win.quickLook();
        else if (k === Qt.Key_Escape && win.picker) win.cancel();
        else if (k === Qt.Key_Escape) { if (Ops.cutPaths.length) Ops.clip(Ops.cutPaths, false); typed = ""; dir.clear(); }
        else if (k === Qt.Key_F5) dir.reload();
        else if (c && k === Qt.Key_A) s ? dir.clear() : dir.selectAll();
        else if (c && k === Qt.Key_I) s ? dir.invert() : win.info(sel.length ? sel : [loc]);
        else if (c && k === Qt.Key_C) s ? Os.copyText((sel.length ? sel : [loc]).join("\n")) : Ops.clip(sel, false);
        else if (c && k === Qt.Key_X) Ops.clip(sel, true);
        else if (c && k === Qt.Key_V) paste();
        else if (c && k === Qt.Key_D) Ops.duplicate(sel);
        else if (c && k === Qt.Key_Z) s ? Ops.redo() : Ops.undo();
        else if (c && k === Qt.Key_Y) Ops.redo();
        else if (c && k === Qt.Key_N) s ? newFolder(false) : app.open(virt ? "" : loc);
        else if (c && k === Qt.Key_G) newFolder(true);
        else if (c && k === Qt.Key_H) toggleHidden();
        else if (c && k === Qt.Key_1) setView("icons");
        else if (c && k === Qt.Key_2) setView("list");
        else if (c && k === Qt.Key_3) setView("columns");
        else if (c && k === Qt.Key_4) setView("gallery");
        else if (c && (k === Qt.Key_Plus || k === Qt.Key_Equal)) zoom(16);
        else if (c && k === Qt.Key_Minus) zoom(-16);
        else if (win.key(e)) ;
        else if (!c && !a && e.text && e.text > " ") { typed += e.text; clear.restart(); const i = dir.typeAhead(typed); if (i >= 0) { dir.click(i, false, false); ld.item.show(i); } }
        else e.accepted = false;
    }
    property string typed: ""
    Timer { id: clear; interval: 900; onTriggered: p.typed = "" }
    function toggleHidden() { app.cfg.put("hidden", !app.cfg.hidden); }

    // ── menus ──
    readonly property var tagNames: ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Grey"]
    readonly property var tagColors: ({ Red: Theme.red, Orange: Theme.orange, Yellow: Theme.yellow, Green: Theme.green, Blue: Theme.accents.blue, Purple: Theme.accents.purple, Grey: Theme.accents.graphite })
    function sortMenu() {
        const s = (k, t) => ({ text: t, checked: mainDir.sortKey === k, action: () => sortBy(k) });
        return [s("name", "Name"), s("kind", "Kind"), s("modified", "Date Modified"), s("created", "Date Created"), s("opened", "Last Opened"), s("size", "Size"), s("tags", "Tags"), { sep: true }, { text: "Reversed", checked: mainDir.sortDesc, action: () => { mainDir.sortDesc = !mainDir.sortDesc; remember("desc", mainDir.sortDesc); } }, { text: "Folders First", checked: app.cfg.foldersFirst, action: () => app.cfg.put("foldersFirst", !app.cfg.foldersFirst) }];
    }
    function groupMenu() { const g = (k, t) => ({ text: t, checked: mainDir.groupBy === k, action: () => { mainDir.groupBy = k; remember("group", k); if (k && view !== "list") setView("list"); } }); return [g("", "None"), { sep: true }, g("kind", "Kind"), g("date", "Date Modified"), g("size", "Size"), g("tags", "Tags"), g("letter", "First Letter")]; }
    function columnMenu() { const n = { modified: "Date Modified", created: "Date Created", size: "Size", kind: "Kind", tags: "Tags" }; win.menu.popup(Object.keys(n).map(k => ({ text: n[k], checked: app.cfg.columns.includes(k), action: () => app.cfg.put("columns", app.cfg.columns.includes(k) ? app.cfg.columns.filter(x => x !== k) : Object.keys(n).filter(x => x === k || app.cfg.columns.includes(x))) }))); }
    function viewMenu() {
        const v = (k, t, i, sc) => ({ text: t, icon: i, checked: view === k, shortcut: sc, action: () => setView(k) });
        return [v("icons", "as Icons", "grid_view", "⌃1"), v("list", "as List", "view_list", "⌃2"), v("columns", "as Columns", "view_column", "⌃3"), v("gallery", "as Gallery", "view_carousel", "⌃4"), { sep: true },
            { text: "Sort By", icon: "sort", sub: sortMenu() }, { text: "Group By", icon: "splitscreen", sub: groupMenu() }, { sep: true },
            { text: "Use This View Everywhere", action: () => { app.cfg.put("view", view); app.cfg.put("sort", mainDir.sortKey); app.cfg.put("desc", mainDir.sortDesc); app.cfg.put("dirViews", {}); } },
            { text: "Hidden Files", checked: app.cfg.hidden, shortcut: "⌃H", action: () => toggleHidden() }, { text: "File Extensions", checked: app.cfg.extensions, action: () => app.cfg.put("extensions", !app.cfg.extensions) }, { text: "Preview Pictures on Icons", checked: app.cfg.previews, action: () => app.cfg.put("previews", !app.cfg.previews) }];
    }
    function tagMenu(l) { const all = l.map(x => Fs.stat(x).tags ?? []); return tagNames.map(t => { const on = all.every(a => a.includes(t)); return { text: t, color: tagColors[t], checked: on, action: () => Fs.setTags(l, t, !on) }; }).concat([{ sep: true }, { text: "Remove All Tags", enabled: all.some(a => a.length), action: () => Fs.clearTags(l) }]); }
    function newMenu() { return [{ text: "Folder", icon: "create_new_folder", shortcut: "⇧⌃N", enabled: !virt, action: () => newFolder(false) }, { text: "Smart Folder", icon: "folder_managed", action: () => newSmart() }, { text: "Text File", icon: "note_add", enabled: !virt, action: () => newFile() }].concat(Fs.templates().length ? [{ sep: true }] : []).concat(Fs.templates().map(t => ({ text: t.split("/").pop(), icon: "draft", action: () => newFile(t) }))); }
    function contextMenu(i) {
        const l = sel, n = l.length, one = n === 1, e = i >= 0 ? dir.get(i) : null, folder = one && e?.isDir;
        if (win.picker) return win.menu.popup([e ? { text: "Quick Look", icon: "visibility", shortcut: "Space", action: () => win.quickLook() } : null, e && one ? { text: "Rename", icon: "edit", shortcut: "F2", action: () => beginRename() } : null, e && folder ? { text: app.cfg.favourites.includes(e.path) ? "Remove from Sidebar" : "Add to Sidebar", icon: "star", action: () => win.favourite(e.path) } : null, e ? { sep: true } : null,
            { text: "New Folder", icon: "create_new_folder", shortcut: "⇧⌃N", enabled: !virt && dir.writable, action: () => newFolder(false) }, { sep: true }, { text: "Sort By", icon: "sort", sub: sortMenu() }, { text: "Hidden Files", checked: app.cfg.hidden, shortcut: "⌃H", action: () => toggleHidden() }]);
        if (trashView) return win.menu.popup(e ? [{ text: "Put Back", icon: "undo", action: () => Ops.restore(l) }, { text: "Quick Look", icon: "visibility", shortcut: "Space", action: () => win.quickLook() }, { sep: true }, { text: "Delete Immediately…", icon: "delete_forever", danger: true, action: () => erase() }] : [{ text: "Put Everything Back", icon: "undo", enabled: dir.count > 0, action: () => { dir.selectAll(); Ops.restore(dir.selected); } }, { text: "Empty Trash…", icon: "delete_forever", danger: true, enabled: dir.count > 0, action: () => win.emptyTrash() }]);
        if (!e) return win.menu.popup([
            { text: "New", icon: "add", enabled: !virt && dir.writable, sub: newMenu() },
            { text: "Paste", icon: "content_paste", shortcut: "⌃V", enabled: Ops.canPaste && !virt && dir.writable, action: () => paste() }, { sep: true },
            { text: "View", icon: "visibility", sub: viewMenu().filter(x => !x.sub) }, { text: "Sort By", icon: "sort", sub: sortMenu() }, { text: "Group By", icon: "splitscreen", sub: groupMenu() }, { sep: true },
            { text: "Select All", icon: "select_all", shortcut: "⌃A", action: () => dir.selectAll() }, { text: "Open in Terminal", icon: "terminal", enabled: !virt, action: () => Fs.terminal(loc) }, { text: "Browse Backups…", icon: "history", enabled: !virt, action: () => Os.run(Os.home + "/.local/bin/rice-suite", ["timemachine", loc]) }, { text: "Get Info", icon: "info", shortcut: "⌃I", enabled: !virt, action: () => win.info([loc]) }]);
        const archive = one && e.kind === "archive";
        const items = apps => [
            { text: "Open", icon: folder ? "folder_open" : "open_in_new", action: () => openSelected() },
            folder ? { text: "Open in New Tab", icon: "tab", action: () => win.addTab(e.path) } : null,
            folder ? { text: "Add to Dock", icon: "dock_to_bottom", action: () => Os.shell(["shell", "stack", e.path]) } : null,
            folder ? { text: "Open in New Window", icon: "select_window", action: () => app.open(e.path) } : null,
            !folder ? { text: "Open With", icon: "apps", sub: apps.map(a => ({ text: a.name + (a.isDefault ? " (default)" : ""), image: a.icon ? "image://icon/" + encodeURIComponent(a.icon) : "", action: () => Fs.openWith(a.id, l) })).concat(apps.length ? [{ sep: true }] : []).concat([{ text: "Other…", action: () => win.openWith(l, e.mime) }]) } : null,
            loc.startsWith("search:") || loc.includes(":") ? { text: "Show in Folder", icon: "folder_open", action: () => go(e.path.replace(/\/[^/]*$/, "") || "/", [e.path]) } : null,
            { sep: true },
            { text: "Quick Look", icon: "visibility", shortcut: "Space", action: () => win.quickLook() }, { text: "Get Info", icon: "info", shortcut: "⌃I", action: () => win.info(l) }, { sep: true },
            { text: "Cut", icon: "content_cut", shortcut: "⌃X", action: () => Ops.clip(l, true) }, { text: "Copy", icon: "content_copy", shortcut: "⌃C", action: () => Ops.clip(l, false) },
            { text: "Copy Path", icon: "link", shortcut: "⇧⌃C", action: () => Os.copyText(l.join("\n")) },
            { text: "Duplicate", icon: "file_copy", shortcut: "⌃D", action: () => Ops.duplicate(l) }, { text: "Make Link", icon: "shortcut", enabled: !virt, action: () => Ops.makeLink(l, loc) },
            { text: one ? "Rename" : "Rename " + n + " Items…", icon: "edit", shortcut: "F2", action: () => beginRename() },
            { text: "New Folder with Selection", icon: "create_new_folder", enabled: !virt, hidden: one, action: () => newFolder(true) }, { sep: true },
            archive ? { text: "Extract Here", icon: "unarchive", action: () => Ops.extract(e.path, e.path.replace(/\/[^/]*$/, "")) } : null,
            { text: "Compress…", icon: "folder_zip", action: () => win.compress(l) },
            e.kind === "image" && one ? { text: "Set as Wallpaper", icon: "wallpaper", action: () => Os.shell(["wall", "set", e.path]) } : null,
            e.kind === "image" && one ? { text: "Make Depth Wallpaper", icon: "layers", action: () => { Os.shell(["wall", "depth", e.path]); win.say("The clock will stand behind this picture in a few seconds"); } } : null,
            quickMenu(l),
            { text: "Tags", icon: "sell", sub: tagMenu(l) },
            l.every(x => Fs.stat(x).isDir) ? { text: one ? "Customize Folder…" : "Customize Folders…", icon: "palette", action: () => win.customize(l) } : null,
            folder ? { text: app.cfg.favourites.includes(e.path) ? "Remove from Sidebar" : "Add to Sidebar", icon: "star", action: () => win.favourite(e.path) } : null,
            folder ? { text: "Open in Terminal", icon: "terminal", action: () => Fs.terminal(e.path) } : null,
            one ? { text: "Browse Backups…", icon: "history", action: () => Os.run(Os.home + "/.local/bin/rice-suite", ["timemachine", e.path]) } : null,
            { sep: true }, { text: "Move to Trash", icon: "delete", shortcut: "Del", danger: true, action: () => trash() }];
        if (folder) return win.menu.popup(items([]));
        const at = win.menu.point(); Fs.appsFor(e.mime, r => win.menu.show(items(r.slice(0, 9)), at.x, at.y, 1, 1));
    }

    // things to do with these files without opening an app; new files land beside the originals
    function quickMenu(l) {
        const ext = x => (x.match(/\.([^.\/]+)$/)?.[1] ?? "").toLowerCase(), every = re => l.every(x => re.test(ext(x)));
        const run = (a, then) => () => { win.say("Working…"); Os.quick(a, l, (ok, out, err) => { if (!ok) return win.say(err || "That didn’t work"); then ? then(out) : (win.say("Done"), p.dir.selectPaths(out.split("\n"))); }); };
        const m = [];
        if (every(/^(jpe?g|png|webp|avif|heic|heif|bmp|tiff?|gif|jxl|svg)$/)) m.push({ text: "Rotate Left", icon: "rotate_left", action: run("left") }, { text: "Rotate Right", icon: "rotate_right", action: run("right") }, { text: "Half Size", icon: "photo_size_select_small", action: run("half") }, { sep: true },
            { text: "Remove Background", icon: "background_replace", action: run("cutout") }, { text: "Copy Text in Picture", icon: "text_fields", action: run("text", t => { if (!t) return win.say("No text found"); Os.copyText(t); win.say("Text copied"); }) }, { sep: true },
            { text: "Convert to JPEG", action: run("jpeg") }, { text: "Convert to PNG", action: run("png") }, { text: "Convert to WebP", action: run("webp") }, { text: "Convert to AVIF", action: run("avif") }, { text: "Create PDF", icon: "picture_as_pdf", action: run("pdf") }, { text: "Copy Without Location and Details", icon: "shield", action: run("clean") }, { sep: true });
        if (every(/^(mp4|mkv|webm|mov|avi|m4v)$/)) m.push({ text: "Save Sound as MP3", icon: "music_note", action: run("mp3") }, { text: "Make a Smaller Copy", icon: "compress", action: run("smaller") }, { text: "Make an Animated GIF", icon: "gif_box", action: run("gif") }, { sep: true });
        if (every(/^(flac|wav|m4a|ogg|opus|aac)$/)) m.push({ text: "Convert to MP3", icon: "music_note", action: run("mp3") }, { sep: true });
        if (l.length > 1 && every(/^pdf$/)) m.push({ text: "Merge PDFs", icon: "picture_as_pdf", action: run("merge") }, { sep: true });
        if (l.length === 1 && Fs.isDir(l[0])) m.push({ text: "What Takes Up Space…", icon: "data_usage", action: () => win.sizes(l[0]) });
        else if (!l.some(x => Fs.isDir(x))) m.push({ text: l.length > 1 ? "Copy Checksums" : "Copy Checksum", icon: "tag", action: run("sum", t => { Os.copyText(t); win.say("SHA-256 copied"); }) });
        // the user's own shortcuts that work with what they are given
        const own = Os.shortcuts().filter(s => s.files);
        if (own.length && m.length) m.push({ sep: true });
        for (const s of own) m.push({ text: s.name, icon: s.icon, action: () => { win.say("Running “" + s.name + "”"); Os.job(["python3", Os.rice + "/scripts/shortcuts.py", "run", s.id].concat(l), (ok, out, err) => { if (!ok && err) win.say(err); }); } });
        return { text: "Quick Actions", icon: "bolt", sub: m, hidden: m.length === 0 };
    }

    DirModel {
        id: mainDir
        foldersFirst: p.app.cfg.foldersFirst; showHidden: p.app.cfg.hidden
        accept: p.win.accepts ?? []; dirsOnly: !!p.win.dirsOnly; single: !!p.win.picker && !p.win.multiple
        onRevealed: i => { if (p.view !== "columns") ld.item?.show(i); }
        onGone: { let d = p.loc; while (d && d !== "/" && !Fs.isDir(d)) d = d.replace(/\/[^/]*$/, "") || "/"; if (d !== p.loc) p.jump(d); }
    }
    Connections { target: Ops; function onCreated(paths) { if (p.win.pane === p) p.dir.selectPaths(paths.filter(x => (x.replace(/\/[^/]*$/, "") || "/") === p.dir.path)); } }
    Loader {
        id: ld
        anchors { fill: parent; topMargin: sbar.height }
        sourceComponent: p.view === "list" ? rows : p.view === "columns" ? cols : p.view === "gallery" ? gal : icons
        opacity: status === Loader.Ready ? 1 : 0
    }
    SearchBar { id: sbar; pane: p; width: parent.width }
    Timer { id: stale; interval: 4000; running: p.searching && p.win.active }
    Connections { target: p.win; function onActiveChanged() { if (p.win.active && p.searching && !stale.running) mainDir.refresh(); } }        // files may have changed meanwhile
    Component { id: icons; IconView { pane: p } }
    Component { id: rows; RowsView { pane: p } }
    Component { id: cols; ColumnsView { pane: p } }
    Component { id: gal; GalleryView { pane: p } }
    Column {
        anchors.centerIn: parent; spacing: 8; visible: p.view !== "columns" && mainDir.count === 0 && !quiet.running
        Timer { id: quiet; interval: 160; running: mainDir.loading }
        Sym { anchors.horizontalCenter: parent.horizontalCenter; size: 46; color: Theme.text3; text: mainDir.error ? "lock" : mainDir.loading ? "progress_activity" : p.searching ? (p.query ? "search_off" : "folder_managed") : p.trashView ? "delete" : "folder_open"; rotation: mainDir.loading ? spin.a : 0; NumberAnimation { id: spin; property real a; target: spin; property: "a"; running: mainDir.loading && !quiet.running; from: 0; to: 360; duration: 900; loops: Animation.Infinite } }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.text2; text: mainDir.error ? mainDir.error : mainDir.loading ? "Looking…" : p.searching ? (p.query ? "Nothing found" : "Choose what belongs in it, or type in the search field") : p.trashView ? "The Trash is empty" : p.loc === "recents:" ? "No recent files" : p.loc.startsWith("tag:") ? "Nothing has this tag yet" : "This folder is empty" }
    }
}
