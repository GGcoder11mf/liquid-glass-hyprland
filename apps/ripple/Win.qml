import QtQuick
import QtQuick.Dialogs
import QtWebEngine
import Kit
import "js/Topics.js" as Topics
AppWindow {
    id: w
    required property var app
    property bool secret: false
    property bool gone: false
    readonly property alias menu: ctx
    readonly property alias lib: library
    readonly property var cfg: app.cfg
    property ListModel model: ListModel {}
    property var pages: ({})
    property int serial: 0
    property int curKey: -1
    readonly property var cur: pages[curKey] ?? null
    property bool side: !secret && cfg.vertical
    property bool full: false                       // a page asked for the whole screen
    property bool overview: false
    property int found: 0
    property int foundAt: 0
    title: (cur?.title ?? "Ripple") + (secret ? " — Private" : "")
    width: 1240; height: 800
    // ── tabs ──
    readonly property Component tabC: Component { Tab {} }
    function all() { const l = []; for (let i = 0; i < model.count; i++) l.push(pages[model.get(i).key]); return l; }
    function indexOf(key) { for (let i = 0; i < model.count; i++) if (model.get(i).key === key) return i; return -1; }
    function add(url, o) {
        const key = ++serial, lazy = o.lazy ?? false;
        const t = tabC.createObject(stack, { win: w, key, pinned: !!o.pinned, group: o.group ?? pages[o.after]?.group ?? "", opened: !!o.opened, pending: lazy ? url : "", savedTitle: o.title ?? "", savedIcon: o.icon ?? "" });
        if (url && !lazy) t.view.url = url;
        pages[key] = t; pagesChanged();
        const at = o.after ? indexOf(o.after) + 1 : model.count; model.insert(at, { key });
        if (!o.bg) { show(key); if (!url && !o.opened) Qt.callLater(() => addr.focusIt()); }
        save(); if (url) sortSoon(); return t;
    }
    function show(key) { if (!pages[key]) return; overview = false; const old = cur; curKey = key; if (old && old !== cur) old.active = false; cur.active = true; if (bar.on) bar.on = false; if (!addr.editing || !cur.blank) cur.view.forceActiveFocus(); strip.positionViewAtIndex(indexOf(key), ListView.Contain); save(); }
    function closeKey(key) {
        const i = indexOf(key), t = pages[key]; if (i < 0) return;
        if (t.url && !secret) app.closedTabs = app.closedTabs.concat([{ url: t.url, title: t.title, icon: t.icon }]).slice(-30);
        if (model.count === 1) { if (secret || !t.url) return close(); const n = add("", {}); return closeKey(key); }
        if (key === curKey) show(model.get(i + 1 < model.count ? i + 1 : i - 1).key);
        model.remove(i); delete pages[key]; pagesChanged(); t.destroy(); save();
    }
    // ── tab groups: a colour with a name ──
    property var groupNames: ({})
    property var folded: ({})
    property int order: 0                            // counts changes in the model, for the bindings below
    Connections { target: w.model; function onRowsMoved() { w.order++; } function onRowsInserted() { w.order++; } function onRowsRemoved() { w.order++; } }
    readonly property var heads: { w.order; const h = {}, seen = {}; for (const t of all()) if (t && t.group && !t.pinned && groupNames[t.group] && !seen[t.group]) { seen[t.group] = 1; h[t.key] = t.group; } return h; }      // first tab of a named group → its colour
    function hiddenTab(t) { return !!t && !!t.group && !t.pinned && !!folded[t.group] && !!groupNames[t.group] && t !== cur; }
    function groupName(g) { return groupNames[g] || g[0].toUpperCase() + g.slice(1); }
    function nameGroup(g, n) { const o = Object.assign({}, groupNames); if (n) o[g] = n; else delete o[g]; groupNames = o; if (!n) fold(g, false); save(); }
    function fold(g, on) { const o = Object.assign({}, folded); if (on) o[g] = true; else delete o[g]; folded = o; save(); }
    function ungroup(g) { for (const t of all()) if (!g || t.group === g) { t.group = ""; t.hand = true; } if (g) nameGroup(g, ""); else { groupNames = {}; folded = {}; save(); } }
    function groupMenu(g, it) {
        const l = [{ text: folded[g] ? "Show Tabs" : "Hide Tabs", icon: folded[g] ? "unfold_more" : "unfold_less", action: () => fold(g, !folded[g]) }, { text: "Rename…", icon: "edit", action: () => gs.show(g) }, { text: "New Tab in Group", icon: "add", action: () => { const m = all().filter(t => t.group === g); add("", { after: m[m.length - 1].key, group: g }); } }, { sep: true },
            { text: "Ungroup", icon: "layers_clear", action: () => ungroup(g) }, { text: "Close Group", icon: "close", danger: true, action: () => { for (const t of all()) if (t.group === g) closeKey(t.key); } }];
        ctx.popupAt(it, l);
    }
    // after a tab was dragged: it joins the group it landed in, or leaves its own
    function settle(key) {
        const i = indexOf(key), l = all(), t = l[i]; if (!t || t.pinned) return;
        const a = l[i - 1]?.pinned ? "" : l[i - 1]?.group ?? "", b = l[i + 1]?.group ?? "";
        if (a && a === b) { if (t.group !== a) { t.group = a; t.hand = true; } } else if (t.group && a !== t.group && b !== t.group && l.some(x => x !== t && x.group === t.group)) { t.group = ""; t.hand = true; }
        save();
    }
    // by topic: the well-known sites from a list, the others by their title
    property var asked: ({})
    property string sorted: ""
    function topicOf(t) { return !t.host ? "" : Topics.site(t.host) || (secret ? "" : app.cfg.topics[t.host]) || asked[t.host + "\t" + t.title] || ""; }
    function sortSoon() { if (cfg.autoGroup && !secret && model.count > 2) sorter.restart(); }
    Timer { id: sorter; interval: 4000; onTriggered: w.sortTabs(true) }
    function sortTabs(auto_) {
        const l = all().filter(t => t && !t.pinned && t.url && !t.blank), free = l.filter(t => !t.group && !(auto_ && t.hand));
        const sign = free.map(t => t.host + t.title).join("|") + Object.keys(groupNames).length;
        if (auto_ && (sign === sorted || !free.length)) return;
        sorted = sign;
        const open_ = free.filter(t => t.host && !topicOf(t) && asked[t.host + "\t" + t.title] === undefined && !t.view.loading);
        if (!open_.length) return place(l, auto_);
        const rows = open_.map(t => t.host + "\t" + t.title.replace(/\s+/g, " "));
        Os.topics(rows.join("\n") + "\n", (ok, out) => {
            if (w.gone) return;
            const r = out.split("\n"), a = Object.assign({}, asked), k = Object.assign({}, cfg.topics);
            open_.forEach((t, i) => { const v = ok ? (r[i] ?? "").trim() : ""; a[rows[i]] = v; a[t.host + "\t" + t.title] = v; if (v && !secret) k[t.host] = v; });
            asked = a; if (!secret) { const n = Object.keys(k); if (n.length > 500) delete k[n[0]]; cfg.put("topics", k); }
            place(all().filter(t => t && !t.pinned && t.url && !t.blank), auto_);
        });
    }
    function place(l, auto_) {
        const p = Topics.plan(l.map(t => ({ key: t.key, topic: topicOf(t), site: Rip.site(t.host).replace(/^www\./, ""), group: t.group, hand: t.hand })).filter(t => t.group || !(auto_ && t.hand)), groupNames, auto_ ? 3 : 2);
        if (!p.put.length) { if (!auto_) toast("No tabs to group: no two are about the same thing"); return; }
        library.still();
        groupNames = p.groups;
        for (const [key, g] of p.put) if (pages[key]) { setGroup(pages[key], g); pages[key].hand = false; }
        const n = new Set(p.put.map(x => x[1])).size;
        if (!auto_) toast("Sorted " + p.put.length + (p.put.length === 1 ? " tab into " : " tabs into ") + n + (n === 1 ? " group" : " groups"));
        strip.positionViewAtIndex(indexOf(curKey), ListView.Contain);
    }
    // ── split view: two tabs side by side ──
    property var pair: []                           // [left key, right key]
    property real cutAt: Os.setting("splitAt", 0.5)
    readonly property bool halves: pair.length === 2 && pair.includes(curKey) && !full && !!pages[pair[0]] && !!pages[pair[1]]
    function split(key) {
        if (halves && key === undefined) { pair = []; return; }
        let k = key;
        if (k === undefined) { const i = indexOf(curKey); k = model.count > 1 ? model.get(i + 1 < model.count ? i + 1 : i - 1).key : add("", { bg: true, after: curKey }).key; }
        const keep = curKey; pair = [keep, k]; pages[k].wake(); show(keep);
    }
    function swap() { pair = [pair[1], pair[0]]; }
    function toWall(v, action, how) { app.wallNext = how; app.wallWait.restart(); v.triggerWebAction(action); }
    function depthPick() { dp.open(); }
    function zap() { cur.zap(); }
    function commands() {
        const c = cur, page = !!c && !c.blank;
        return [
            { text: "New Tab", icon: "add", keys: "⌃T", run: () => add("", {}) }, { text: "New Window", icon: "web_asset", keys: "⌃N", run: () => Os.command(["--new-window"], "/") }, { text: "New Private Window", icon: "domino_mask", keys: "⇧⌃N", run: () => Os.command(["--private"], "/") },
            { text: "Reopen Closed Tab", icon: "undo", keys: "⇧⌃T", on: app.closedTabs.length > 0, run: () => reopen() },
            { text: halves ? "Leave Split View" : "Split View", icon: "splitscreen_right", keys: "⇧⌃E", run: () => split() }, { text: "Swap Sides", icon: "swap_horiz", on: halves, run: () => swap() },
            { text: "Make a Depth Wallpaper…", icon: "layers", run: () => depthPick() },
            { text: "Hide Something on This Page…", icon: "ink_eraser", on: page, run: () => zap() }, { text: "Show Hidden Things Again", icon: "visibility", on: page && c.zapped, run: () => c.unzap() },
            { text: "Reader", icon: "article", keys: "⇧⌃R", on: page, run: () => c.read() }, { text: "Picture in Picture", icon: "picture_in_picture_alt", on: page, run: () => c.pop() },
            { text: "Screenshot of the Page", icon: "screenshot_region", keys: "⇧⌃S", on: page, run: () => shoot() }, { text: "Print or Save as PDF…", icon: "print", keys: "⌃P", on: page, run: () => printPage() },
            { text: "Copy Address", icon: "link", on: page, run: () => { Os.copyText(c.url); toast("Address copied"); } }, { text: "Add Bookmark…", icon: "star", keys: "⌃D", on: page, run: () => mark() },
            { text: "Put Other Tabs to Sleep", icon: "bedtime", on: model.count > 1, run: () => { let n = 0; for (const t of all()) if (!t.shown && t.nap()) n++; toast(n ? n + (n === 1 ? " tab is" : " tabs are") + " asleep and out of memory" : "Every other tab is in use or asleep already"); } },
            { text: "Group Tabs by Topic", icon: "auto_awesome", on: model.count > 1, run: () => sortTabs(false) }, { text: "Ungroup All Tabs", icon: "layers_clear", on: Object.keys(groupNames).length > 0, run: () => ungroup("") },
            { text: "Close Other Tabs", icon: "tab_close", on: model.count > 1, run: () => { for (const x of all()) if (x !== c && !x.pinned) closeKey(x.key); } }, { text: "All Tabs", icon: "grid_view", keys: "⇧⌃A", run: () => { c.snap(); overview = true; } },
            { text: c?.view.audioMuted ? "Unmute Tab" : "Mute Tab", icon: "volume_off", keys: "⌃M", on: page, run: () => c.view.audioMuted = !c.view.audioMuted },
            { text: "Bookmarks", icon: "star", keys: "⌃B", run: () => library_("marks") }, { text: "History", icon: "history", keys: "⌃H", run: () => library_("history") }, { text: "Downloads", icon: "download", keys: "⌃J", run: () => library_("downloads") },
            { text: cfg.vertical ? "Tabs Across the Top" : "Tabs in the Sidebar", icon: "dock_to_right", run: () => cfg.put("vertical", !cfg.vertical) }, { text: "Developer Tools", icon: "code", keys: "F12", on: page, run: () => c.dev = !c.dev },
            { text: "Passwords", icon: "key", run: () => prefs("passwords") }, { text: "Extensions", icon: "extension", run: () => prefs("extensions") }, { text: "Settings…", icon: "settings", keys: "⌃,", run: () => prefs() }];
    }
    function step(d) { show(model.get((indexOf(curKey) + d + model.count) % model.count).key); }
    function reopen() { const l = app.closedTabs.slice(), t = l.pop(); if (t) { app.closedTabs = l; add(t.url, {}); } }
    function pin(t) { t.pinned = !t.pinned; const n = all().filter(x => x.pinned && x !== t).length; model.move(indexOf(t.key), n, 1); save(); }
    function setGroup(t, g) { t.group = g; t.hand = true; if (g) { const l = all(); let last = -1; l.forEach((x, i) => { if (x !== t && x.group === g) last = i; }); if (last >= 0) { const i = indexOf(t.key); model.move(i, i < last ? last : last + 1, 1); } } save(); }
    function tabMenu(t) {
        const groups = Topics.order;
        ctx.popup([{ text: "Open Beside This Tab", icon: "splitscreen_right", hidden: t === cur, action: () => split(t.key) }, { text: "Reload", icon: "refresh", action: () => t.reload(false) }, { text: "Duplicate", icon: "content_copy", action: () => add(t.url, { after: t.key }) }, { text: t.pinned ? "Unpin Tab" : "Pin Tab", icon: "keep", action: () => pin(t) }, { text: t.view.audioMuted ? "Unmute Tab" : "Mute Tab", icon: "volume_off", action: () => t.view.audioMuted = !t.view.audioMuted },
            { text: "Group", icon: "palette", sub: groups.map(g => ({ text: groupName(g), color: Theme.accents[g], checked: t.group === g, action: () => { const on = t.group !== g; setGroup(t, on ? g : ""); if (on && !groupNames[g]) gs.show(g); } })) }, { text: "Group Tabs by Topic", icon: "auto_awesome", enabled: model.count > 1, action: () => sortTabs(false) }, { text: "Ungroup All Tabs", icon: "layers_clear", hidden: !Object.keys(groupNames).length, action: () => ungroup("") }, { sep: true },
            { text: "Move to New Window", icon: "select_window", enabled: model.count > 1 && !!t.url, action: () => { const u = t.url; closeKey(t.key); app.cfg.restore ? app.open([u], secret) : app.open([u], secret); } }, { text: "Copy Address", icon: "link", enabled: !!t.url, action: () => Os.copyText(t.url) }, { sep: true },
            { text: "Close Tab", icon: "close", shortcut: "⌃W", action: () => closeKey(t.key) }, { text: "Close Other Tabs", enabled: model.count > 1, action: () => { for (const x of all()) if (x !== t && !x.pinned) closeKey(x.key); } }, { text: "Close This Group", hidden: !t.group, action: () => { const g = t.group; for (const x of all()) if (x.group === g) closeKey(x.key); } }]);
    }
    function save() { if (!secret && !gone) keep.restart(); }
    function saveNow() { Os.setSetting("groupNames", groupNames); Os.setSetting("groupsFolded", folded); Os.setSetting("session", all().filter(t => t.url).map(t => ({ url: t.url, title: t.title, icon: t.icon, pinned: t.pinned, group: t.group, on: t === cur }))); }
    Timer { id: keep; interval: 900; onTriggered: if (w.app.windows.find(x => !x.secret) === w) w.saveNow() }
    // ── actions ──
    function toast(m) { note.text = m; note.on = true; noteT.restart(); }
    function zoom(d) { const v = cur.view, s = [0.25, 0.33, 0.5, 0.67, 0.75, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4, 5]; let z = cfg.zoom; if (d) z = d > 0 ? s.find(x => x > v.zoomFactor + 0.01) ?? 5 : [...s].reverse().find(x => x < v.zoomFactor - 0.01) ?? 0.25; v.zoomFactor = z; if (cur.host && !secret) { const m = Object.assign({}, cfg.zooms); if (Math.abs(z - cfg.zoom) < 0.01) delete m[cur.host]; else m[cur.host] = z; cfg.put("zooms", m); } }
    function mark(b) { const o = b ?? Rip.bookmarkOf(cur.url); if (!b && !cur.url) return; ms.url = o.url ?? cur.url; ms.had = !!o.url; mt.text = o.title ?? cur.title; mf.text = o.folder ?? ""; ms.icon = o.icon ?? cur.icon; ms.open = true; mt.input.forceActiveFocus(); mt.input.selectAll(); }
    function printPage() { ps.open = true; }
    function printed(path, ok) { if (!ok) return toast("Couldn’t make the PDF."); if (ps.paper) { Os.run("lp", ["-t", cur.title.slice(0, 80), path]); toast("Sent to the printer"); } else toast("Saved to " + path.replace(Os.home, "~")); }
    function shoot() { const p = Rip.shotPath(cur.title); cur.view.grabToImage(r => toast(r.saveToFile(p) ? "Saved to " + p.replace(Os.home, "~") : "Couldn’t save the screenshot.")); }
    function library_(p) { if (side && library.page === p) side = false; else { library.page = p; side = true; } }
    function prefs(p) { ss.page = p ?? "general"; ss.open = true; }
    function immerse(on, host) { full = on; Os.fullscreen(); if (on) toast(host + " is full screen. Press Esc to leave."); }
    function askSave(r) { sd.req = r; sd.currentFile = "file://" + r.downloadDirectory + "/" + encodeURIComponent(r.downloadFileName); sd.open(); }
    function siteMenu(it) {
        if (!cur || cur.blank) return addr.focusIt();
        const h = cur.host, off = Rip.siteAllowed(h);
        ctx.popupAt(it, [{ header: cur.secure ? "Encrypted connection" : cur.url.startsWith("http") ? "Not encrypted: others could read this" : "Local file" }, { header: cur.cut + " ads and trackers blocked here", hidden: !Rip.blocking || off }, { sep: true },
            { text: "Block Ads and Trackers Here", checked: Rip.blocking && !off, enabled: Rip.blocking && !!h, action: () => { Rip.toggleSite(h); cur.reload(false); } }, { text: "JavaScript", checked: cfg.js, action: () => { cfg.put("js", !cfg.js); cur.reload(false); } }, { text: "Dark Websites", checked: cfg.forceDark, action: () => cfg.put("forceDark", !cfg.forceDark) }, { sep: true },
            { text: "Permissions", icon: "tune", enabled: perms().length > 0, sub: perms().map(p => ({ text: permName(p.permissionType) + ": " + (p.state === WebEnginePermission.State.Granted ? "allowed" : "blocked"), action: () => { p.reset(); toast("Ripple will ask again next time."); } })) }, { text: "Copy Address", icon: "link", action: () => Os.copyText(cur.url) }, { text: "Settings…", icon: "settings", action: () => prefs("privacy") }]);
    }
    function perms() { return cur?.origin ? (secret ? Rip.secret : Rip.profile).listPermissionsForOrigin(cur.origin) : []; }
    function permName(t) { const T = WebEnginePermission.PermissionType; return new Map([[T.MediaAudioCapture, "Microphone"], [T.MediaVideoCapture, "Camera"], [T.MediaAudioVideoCapture, "Camera and microphone"], [T.DesktopVideoCapture, "Screen sharing"], [T.DesktopAudioVideoCapture, "Screen and sound sharing"], [T.Notifications, "Notifications"], [T.Geolocation, "Location"], [T.MouseLock, "Pointer lock"], [T.ClipboardReadWrite, "Clipboard"], [T.LocalFontsAccess, "Installed fonts"]]).get(t) ?? "Extra access"; }
    function context(t, r) {
        const v = t.view, M = WebEngineView, link = String(r.linkUrl), media = String(r.mediaUrl), img = r.mediaType === ContextMenuRequest.MediaTypeImage, vid = r.mediaType === ContextMenuRequest.MediaTypeVideo, sel = r.selectedText, ed = r.isContentEditable, l = [];
        if (r.misspelledWord) { for (const s of r.spellCheckerSuggestions.slice(0, 4)) l.push({ text: s, icon: "spellcheck", action: () => v.replaceMisspelledWord(s) }); l.push({ sep: true }); }
        if (link) l.push({ text: "Open Link in New Tab", icon: "tab", action: () => add(link, { bg: true, after: t.key }) }, { text: "Open Link in Private Window", icon: "domino_mask", action: () => Os.command(["--private", link], "/") }, { text: "Copy Link", icon: "link", action: () => Os.copyText(link) }, { text: "Download Link", icon: "download", action: () => v.triggerWebAction(M.DownloadLinkToDisk) }, { sep: true });
        if (img) l.push({ text: "Open Image in New Tab", icon: "image", action: () => add(media, { bg: true, after: t.key }) }, { text: "Save Image", icon: "download", action: () => v.triggerWebAction(M.DownloadImageToDisk) }, { text: "Copy Image", icon: "content_copy", action: () => v.triggerWebAction(M.CopyImageToClipboard) },
            { text: "Make Depth Wallpaper…", icon: "layers", action: () => toWall(v, M.DownloadImageToDisk, p => dw.make(p)) }, { text: "Set as Wallpaper", icon: "wallpaper", action: () => toWall(v, M.DownloadImageToDisk, p => { Os.shell(["wall", "set", p]); toast("It’s on your desktop now"); }) }, { sep: true });
        if (vid) l.push({ text: "Picture in Picture", icon: "picture_in_picture_alt", action: () => t.pop() }, { text: "Loop", action: () => v.triggerWebAction(M.ToggleMediaLoop) }, { text: "Save Video", icon: "download", enabled: !media.startsWith("blob"), action: () => v.triggerWebAction(M.DownloadMediaToDisk) }, { sep: true });
        if (ed) l.push({ text: "Undo", icon: "undo", shortcut: "⌃Z", action: () => v.triggerWebAction(M.Undo) }, { text: "Cut", icon: "content_cut", shortcut: "⌃X", enabled: !!sel, action: () => v.triggerWebAction(M.Cut) });
        if (ed || sel) l.push({ text: "Copy", icon: "content_copy", shortcut: "⌃C", enabled: !!sel, action: () => v.triggerWebAction(M.Copy) });
        if (ed) l.push({ text: "Paste", icon: "content_paste", shortcut: "⌃V", action: () => v.triggerWebAction(M.Paste) }, { text: "Paste as Plain Text", action: () => v.triggerWebAction(M.PasteAndMatchStyle) }, { text: "Select All", shortcut: "⌃A", action: () => v.triggerWebAction(M.SelectAll) });
        if (sel) l.push({ text: "Search “" + sel.slice(0, 28) + (sel.length > 28 ? "…" : "") + "”", icon: "search", action: () => add(Rip.resolve(sel + " ", cfg.engine), { after: t.key }) });
        if (!link && !img && !vid && !ed && !sel) l.push({ text: "Back", icon: "arrow_back", enabled: v.canGoBack, action: () => v.goBack() }, { text: "Forward", icon: "arrow_forward", enabled: v.canGoForward, action: () => v.goForward() }, { text: "Reload", icon: "refresh", shortcut: "⌃R", action: () => t.reload(false) }, { sep: true }, { text: "Reader", icon: "article", action: () => t.read() }, { text: "Save Page", icon: "download", action: () => v.triggerWebAction(M.SavePage) }, { text: "Screenshot", icon: "screenshot_region", action: () => shoot() }, { text: "Print or Save as PDF…", icon: "print", shortcut: "⌃P", action: () => printPage() }, { text: "View Source", icon: "code", action: () => add("view-source:" + t.url, { after: t.key }) });
        l.push({ sep: true }, { text: "Hide This Element…", icon: "ink_eraser", action: () => zap() }, { text: "Inspect", icon: "frame_inspect", action: () => { t.dev = true; Qt.callLater(() => v.triggerWebAction(M.InspectElement)); } });
        const p = v.mapToItem(null, r.position.x, r.position.y); ctx.show(l, p.x, p.y, 1, 1);
    }
    function more(it) { ctx.popupAt(it, [{ text: "Commands…", icon: "bolt", shortcut: "⌃K", action: () => pal.show() }, { sep: true }, { text: halves ? "Leave Split View" : "Split View", icon: "splitscreen_right", shortcut: "⇧⌃E", action: () => split() }, { text: "Group Tabs by Topic", icon: "auto_awesome", enabled: model.count > 1, action: () => sortTabs(false) }, { text: "Make a Depth Wallpaper…", icon: "layers", action: () => depthPick() }, { sep: true }, { text: "New Tab", icon: "add", shortcut: "⌃T", action: () => add("", {}) }, { text: "New Window", icon: "web_asset", shortcut: "⌃N", action: () => Os.command(["--new-window"], "/") }, { text: "New Private Window", icon: "domino_mask", shortcut: "⇧⌃N", action: () => Os.command(["--private"], "/") }, { text: "Reopen Closed Tab", icon: "undo", shortcut: "⇧⌃T", enabled: app.closedTabs.length > 0, action: () => reopen() }, { sep: true },
        { text: "Bookmarks", icon: "star", shortcut: "⌃B", action: () => library_("marks") }, { text: "History", icon: "history", shortcut: "⌃H", action: () => library_("history") }, { text: "Downloads", icon: "download", shortcut: "⌃J", action: () => library_("downloads") }, { sep: true }, { text: "Find in Page", icon: "search", shortcut: "⌃F", action: () => find() }, { text: "Zoom In", icon: "zoom_in", shortcut: "⌃+", action: () => zoom(1) }, { text: "Zoom Out", icon: "zoom_out", shortcut: "⌃−", action: () => zoom(-1) },
        { text: "Picture in Picture", icon: "picture_in_picture_alt", action: () => cur.pop() }, { text: "Screenshot", icon: "screenshot_region", shortcut: "⇧⌃S", action: () => shoot() }, { text: "Print or Save as PDF…", icon: "print", shortcut: "⌃P", action: () => printPage() }, { text: "Developer Tools", icon: "code", shortcut: "F12", action: () => cur.dev = !cur.dev }, { sep: true }, { text: "Settings…", icon: "settings", shortcut: "⌃,", action: () => prefs() }]); }
    function find() { bar.on = true; ff.input.forceActiveFocus(); ff.input.selectAll(); if (ff.text) cur.view.findText(ff.text); }
    component Key: Shortcut { property var run; context: Qt.WindowShortcut; onActivated: run() }
    Key { sequence: "Ctrl+T"; run: () => w.add("", {}) }
    Key { sequence: "Ctrl+W"; run: () => w.closeKey(w.curKey) }
    Key { sequence: "Ctrl+Shift+T"; run: () => w.reopen() }
    Key { sequence: "Ctrl+N"; run: () => Os.command(["--new-window"], "/") }
    Key { sequence: "Ctrl+Shift+N"; run: () => Os.command(["--private"], "/") }
    Key { sequences: ["Ctrl+L", "Alt+D", "F6"]; run: () => addr.focusIt() }
    Key { sequences: ["Ctrl+R", "F5"]; run: () => w.cur.reload(false) }
    Key { sequences: ["Ctrl+F5"]; run: () => w.cur.reload(true) }
    Key { sequence: "Ctrl+Shift+R"; run: () => w.cur.read() }
    Key { sequence: "Alt+Left"; run: () => w.cur.view.goBack() }
    Key { sequence: "Alt+Right"; run: () => w.cur.view.goForward() }
    Key { sequences: ["Ctrl+K"]; run: () => pal.open ? pal.shut() : pal.show() }
    Key { sequence: "Ctrl+Shift+E"; run: () => w.split() }
    Key { sequence: "Ctrl+F"; run: () => w.find() }
    Key { sequences: ["Ctrl+G", "F3"]; run: () => w.cur.view.findText(ff.text) }
    Key { sequence: "Ctrl+D"; run: () => w.mark() }
    Key { sequence: "Ctrl+B"; run: () => w.library_("marks") }
    Key { sequence: "Ctrl+H"; run: () => w.library_("history") }
    Key { sequence: "Ctrl+J"; run: () => w.library_("downloads") }
    Key { sequence: "Ctrl+P"; run: () => w.printPage() }
    Key { sequence: "Ctrl+,"; run: () => w.prefs() }
    Key { sequence: "Ctrl+Shift+S"; run: () => w.shoot() }
    Key { sequences: ["Ctrl++", "Ctrl+="]; run: () => w.zoom(1) }
    Key { sequence: "Ctrl+-"; run: () => w.zoom(-1) }
    Key { sequence: "Ctrl+0"; run: () => w.zoom(0) }
    Key { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; run: () => w.step(1) }
    Key { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; run: () => w.step(-1) }
    Key { sequence: "Ctrl+M"; run: () => w.cur.view.audioMuted = !w.cur.view.audioMuted }
    Key { sequence: "Ctrl+Shift+A"; run: () => { w.cur.snap(); w.overview = !w.overview; } }
    Key { sequences: ["F12", "Ctrl+Shift+I"]; run: () => w.cur.dev = !w.cur.dev }
    Key { sequence: "F11"; run: () => Os.fullscreen() }
    Key { sequence: "Esc"; enabled: w.full || bar.on || w.overview; run: () => { if (w.full) w.cur.view.fullScreenCancelled(); else if (w.overview) w.overview = false; else bar.shut(); } }
    Instantiator { model: 9; delegate: Shortcut { required property int index; sequence: "Ctrl+" + (index + 1); onActivated: { const i = index === 8 ? w.model.count - 1 : index; if (i < w.model.count) w.show(w.model.get(i).key); } } }
    // ── chrome ──
    Glass { anchors.fill: parent; tint: !w.secret ? Theme.window : Theme.dark ? Qt.rgba(0.17, 0.08, 0.28, Math.min(1, Theme.sheetA + 0.1)) : Qt.rgba(0.86, 0.80, 0.98, Math.min(1, Theme.sheetA + 0.1)); visible: !w.full }
    Item {
        id: top_
        width: parent.width; height: w.full ? 0 : 52; visible: !w.full; z: 40
        Bar { anchors.fill: parent; win: w }
        Lights { x: 19; anchors.verticalCenter: parent.verticalCenter; win: w }
        Row {
            id: nav; x: 88; anchors.verticalCenter: parent.verticalCenter; spacing: 2
            IconBtn { icon: "dock_to_right"; active: w.side; tip: "Sidebar"; onClicked: w.side = !w.side }
            IconBtn { id: back; icon: "arrow_back"; enabled: w.cur?.view.canGoBack ?? false; tip: "Back"; onClicked: w.cur.view.goBack(); onRightClicked: w.jump(back, w.cur.view.history.backItems, -1) }
            IconBtn { id: fwd; icon: "arrow_forward"; enabled: w.cur?.view.canGoForward ?? false; tip: "Forward"; onClicked: w.cur.view.goForward(); onRightClicked: w.jump(fwd, w.cur.view.history.forwardItems, 1) }
        }
        Address { id: addr; win: w; width: Math.max(160, Math.min(660, parent.width - 2 * Math.max(nav.x + nav.width, rt.width + 16) - 16)); height: 32; anchors.centerIn: parent }
        Row {
            id: rt; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 2
            Item { width: 30; height: 28; visible: w.app.downs.length > 0; readonly property var d: w.app.downs.find(x => x.live) ?? null
                IconBtn { anchors.fill: parent; icon: "download"; ink: parent.d ? Theme.accent : Theme.text; tip: "Downloads  ⌃J"; onClicked: w.library_("downloads") } Rectangle { visible: !!parent.d; x: 5; y: 26; width: 20; height: 3; radius: 2; color: Theme.fill; Rectangle { height: 3; radius: 2; color: Theme.accent; width: 20 * (parent.parent.d?.part ?? 0) } } }
            IconBtn { icon: "add"; tip: "New tab  ⌃T"; onClicked: w.add("", {}) }
            IconBtn { icon: "grid_view"; tip: "All tabs  ⇧⌃A"; active: w.overview; onClicked: { w.cur.snap(); w.overview = !w.overview; } }
            IconBtn { id: mr; icon: "more_horiz"; tip: "More"; onClicked: w.more(mr) }
        }
    }
    function jump(it, m, dir) { const l = []; for (let i = 0; i < Math.min(12, m.rowCount()); i++) { const ix = m.index(i, 0); l.push({ text: m.data(ix, 257) || String(m.data(ix, 256)) || "Page", action: () => cur.view.goBackOrForward(m.data(ix, 258)) }); } if (l.length) ctx.popupAt(it, l); }
    readonly property int sw: side && !full ? 250 : 0
    Library { id: library; win: w; y: top_.height; width: 250; height: parent.height - y; x: w.sw - 250; visible: x > -250; Behavior on x { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
    Item {
        id: main
        anchors { fill: parent; topMargin: top_.height; leftMargin: library.x + 250 }
        clip: true
        Item {
            id: tabbar
            readonly property bool on: !w.full && !w.cfg.vertical && w.model.count > 1
            width: parent.width; height: on ? 34 : 0; visible: on; z: 3
            ListView {
                id: strip
                x: 8; width: parent.width - 16; height: 30; orientation: ListView.Horizontal; model: w.model; spacing: 4; clip: true; boundsBehavior: Flickable.StopAtBounds
                readonly property int pins: { w.pages; let n = 0; for (let i = 0; i < w.model.count; i++) if (w.pages[w.model.get(i).key]?.pinned) n++; return n; }
                readonly property int hid: { w.order; w.curKey; let n = 0; for (const t of w.all()) if (w.hiddenTab(t)) n++; return n; }
                readonly property real chips: Object.keys(w.heads).reduce((n, k) => n + chip(w.heads[k]) + 4, 0)
                function chip(g) { return Math.ceil(Math.min(130, fm.advanceWidth(w.groupName(g)) + (w.folded[g] ? 38 : 20))); }
                FontMetrics { id: fm; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold }
                readonly property real each: Math.max(96, Math.min(230, (width - pins * 42 - chips) / Math.max(1, count - pins - hid) - 4))
                add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0.4; to: 1; duration: Theme.med; easing.type: Easing.OutCubic } }
                displaced: Transition { NumberAnimation { properties: "x"; duration: Theme.med; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: 0 } }
                delegate: Item {
                    id: cell
                    required property int key
                    required property int index
                    readonly property string head: w.heads[key] ?? ""
                    readonly property bool gone: w.hiddenTab(tb.p)
                    width: (head ? strip.chip(head) + (gone ? 0 : 4) : 0) + (gone ? head ? 0 : -strip.spacing : tb.p?.pinned ? 38 : strip.each); height: 28
                    Behavior on width { enabled: !Theme.still; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                    Hover {              // the name of the group; a click hides or shows its tabs
                        id: hd
                        visible: cell.head !== ""; y: 3; width: visible ? strip.chip(cell.head) : 0; height: 22; radius: 11
                        color: Qt.alpha(Theme.accents[cell.head] ?? "gray", hovered ? 0.95 : 0.8)
                        Txt { x: 10; width: parent.width - 18 - (nn.visible ? 18 : 0); height: 22; text: cell.head ? w.groupName(cell.head) : ""; font.pixelSize: 11; font.weight: Font.Bold; color: ["yellow", "orange", "green"].includes(cell.head) ? "#1d1d1f" : "white" }
                        Txt { id: nn; visible: !!w.folded[cell.head]; anchors { right: parent.right; rightMargin: 9 } height: 22; font.pixelSize: 11; font.weight: Font.Bold; opacity: 0.75; color: ["yellow", "orange", "green"].includes(cell.head) ? "#1d1d1f" : "white"; text: { w.order; return cell.head ? w.all().filter(t => t?.group === cell.head).length : ""; } }
                        onClicked: w.fold(cell.head, !w.folded[cell.head]); onRightClicked: w.groupMenu(cell.head, hd)
                    }
                Hover {
                    id: tb
                    readonly property int key: cell.key
                    readonly property int index: cell.index
                    readonly property var p: w.pages[key]
                    anchors { right: parent.right; left: parent.left; leftMargin: hd.width ? hd.width + 4 : 0 } visible: !cell.gone && width > 20; clip: cell.width < strip.each
                    height: 28; active: w.curKey === key
                    activeColor: Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(1, 1, 1, 0.92)
                    tip: p?.pinned ? p.title : ""
                    onClicked: w.show(key); onMiddleClicked: w.closeKey(key); onRightClicked: w.tabMenu(p)
                    mouse.drag.target: ghost; mouse.drag.axis: Drag.XAxis; mouse.drag.threshold: 8
                    Item { id: ghost; property real x0; onXChanged: if (tb.mouse.drag.active) { const i = strip.indexAt(cell.x + tb.x + tb.mouse.mouseX, 10); if (i >= 0 && i !== tb.index && w.pages[w.model.get(i).key].pinned === tb.p.pinned) w.model.move(tb.index, i, 1); } }
                    Connections { target: tb.mouse.drag; function onActiveChanged() { if (!tb.mouse.drag.active) w.settle(tb.key); } }
                    Rectangle { visible: !!tb.p?.group; x: 8; width: parent.width - 16; height: 2; radius: 1; anchors.bottom: parent.bottom; color: Theme.accents[tb.p?.group] ?? "transparent" }
                    Favicon { id: fi; x: tb.p?.pinned ? 11 : 9; anchors.verticalCenter: parent.verticalCenter; visible: !(tb.p?.view.loading ?? false); icon: tb.p?.icon ?? ""; host: tb.p?.host ?? ""; opacity: tb.p?.pending ? 0.5 : 1 }
                    Sym { id: ld; x: fi.x; anchors.verticalCenter: parent.verticalCenter; visible: !fi.visible; text: "progress_activity"; size: 16; color: Theme.accent; RotationAnimator on rotation { running: ld.visible; from: 0; to: 360; duration: 800; loops: Animation.Infinite } }
                    Txt { visible: !tb.p?.pinned; x: 32; height: 28; width: parent.width - 32 - (cl.visible ? 24 : 8) - (snd.visible ? 20 : 0); text: tb.p?.title ?? ""; font.pixelSize: 12; color: tb.active ? Theme.text : Theme.text2 }
                    Sym { id: snd; visible: !tb.p?.pinned && ((tb.p?.view.recentlyAudible ?? false) || (tb.p?.view.audioMuted ?? false)); anchors { right: parent.right; rightMargin: cl.visible ? 26 : 8; verticalCenter: parent.verticalCenter } size: 14; text: tb.p?.view.audioMuted ? "volume_off" : "volume_up"; color: Theme.text2; MouseArea { anchors.fill: parent; onClicked: tb.p.view.audioMuted = !tb.p.view.audioMuted } }
                    IconBtn { id: cl; visible: !tb.p?.pinned && (tb.hovered || hovered || tb.active); anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } width: 20; height: 20; radius: 6; size: 13; icon: "close"; onClicked: w.closeKey(tb.key) }
                }
                }
            }
        }
        Item {
            id: marks
            readonly property bool on: !w.full && w.cfg.marksBar && Rip.bookmarks.length > 0
            y: tabbar.height; width: parent.width; height: on ? 30 : 0; visible: on; clip: true
            Row { x: 8; spacing: 2; Repeater { model: marks.on ? Rip.bookmarks.filter(b => !b.folder).slice(0, 20) : []; Hover { id: mb; required property var modelData; width: Math.min(160, mbt.implicitWidth + 34); height: 26; onClicked: w.cur.go(modelData.url); onMiddleClicked: w.add(modelData.url, { bg: true }); Favicon { x: 8; y: 5; icon: mb.modelData.icon ?? ""; host: mb.modelData.url.replace(/^[a-z]+:\/\/([^\/:]+).*/, "$1") } Txt { id: mbt; x: 29; height: 26; width: parent.width - 36; text: mb.modelData.title; font.pixelSize: 12 } } } }
        }
        // small bars above the page
        Column {
            id: bars
            y: tabbar.height + marks.height; width: parent.width; z: 2
            component Strip: Rectangle { property bool on: false; width: bars.width; height: on ? 42 : 0; visible: height > 0; clip: true; color: "transparent"; Behavior on height { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.separator } }
            Strip {
                id: bar
                function shut() { on = false; w.cur.view.findText(""); w.cur.view.forceActiveFocus(); }
                Field { id: ff; x: 12; y: 7; width: 260; icon: "search"; placeholder: "Find in page"; onTextChanged: if (bar.on) w.cur.view.findText(text); onAccepted: w.cur.view.findText(text); onEscaped: bar.shut() }
                Txt { x: 284; y: 7; height: 28; color: Theme.text2; text: !ff.text ? "" : w.found ? w.foundAt + " of " + w.found : "Not found" }
                Row { anchors { right: parent.right; rightMargin: 12 } y: 7; IconBtn { icon: "keyboard_arrow_up"; onClicked: w.cur.view.findText(ff.text, WebEngineView.FindBackward) } IconBtn { icon: "keyboard_arrow_down"; onClicked: w.cur.view.findText(ff.text) } Btn { text: "Done"; onClicked: bar.shut() } }
            }
            Strip {
                on: !!w.cur?.login?.ready
                Sym { x: 14; y: 12; text: "key"; color: Theme.accent }
                Txt { x: 42; y: 7; height: 28; width: parent.width - 320; text: "Save the password" + (w.cur?.login?.user ? " for " + w.cur.login.user : "") + " on " + (w.cur?.login?.origin ?? "").replace(/^https?:\/\//, "") + "?" }
                Row { anchors { right: parent.right; rightMargin: 12 } y: 7; spacing: 8; Btn { text: "Not Now"; onClicked: w.cur.login = null } Btn { text: "Save"; primary: true; onClicked: { const l = w.cur.login; Rip.savePassword(l.origin, l.user, l.pass); w.cur.login = null; w.toast("Saved in the system keyring"); } } }
            }
            Strip {
                on: !!w.cur?.asking
                Sym { x: 14; y: 12; text: "front_hand"; color: Theme.orange }
                Txt { x: 42; y: 7; height: 28; width: parent.width - 260; text: w.cur?.asking ? String(w.cur.asking.origin).replace(/^https?:\/\/|\/$/g, "") + " wants to use: " + w.permName(w.cur.asking.permissionType).toLowerCase() : "" }
                Row { anchors { right: parent.right; rightMargin: 12 } y: 7; spacing: 8; Btn { text: "Block"; onClicked: { w.cur.asking.deny(); w.cur.asking = null; } } Btn { text: "Allow"; primary: true; onClicked: { w.cur.asking.grant(); w.cur.asking = null; } } }
            }
        }
        Rectangle { anchors { fill: parent; topMargin: bars.y } color: w.cur?.blank || w.cur?.failure ? "transparent" : Theme.dark ? "#1c1c1e" : "white" }
        Item {
            id: stack; anchors { fill: parent; topMargin: bars.y + bars.height }
            Rectangle {
                visible: w.halves; z: 5; x: Math.round(parent.width * w.cutAt) - 3; width: 6; height: parent.height; color: Theme.window
                Rectangle { anchors.centerIn: parent; width: 3; height: 34; radius: 2; color: Theme.text3 }
                MouseArea { anchors { fill: parent; margins: -4 } cursorShape: Qt.SplitHCursor; onPositionChanged: m => w.cutAt = Math.max(0.2, Math.min(0.8, (mapToItem(stack, m.x, 0).x) / stack.width)); onReleased: Os.setSetting("splitAt", w.cutAt); onDoubleClicked: w.cutAt = 0.5 }
            }
        }
        // every tab at a glance
        Rectangle {
            anchors.fill: parent; z: 6; color: Theme.dark ? "#f0161619" : "#f0ececf0"; opacity: w.overview ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.med } }
            MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: w.overview = false; onWheel: e => e.accepted = false }
            GridView {
                id: gv
                readonly property int cols: Math.max(1, Math.floor((parent.width - 40) / 280))
                anchors { fill: parent; margins: 20 } cellWidth: Math.floor(width / cols); cellHeight: Math.round(cellWidth * 0.68) + 16; model: w.overview ? w.model : null; clip: true; boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    id: g
                    required property int key
                    readonly property var p: w.pages[key]
                    width: gv.cellWidth; height: gv.cellHeight
                    Rectangle {
                        anchors { fill: parent; margins: 8; bottomMargin: 28 } radius: 10; clip: true; color: Theme.dark ? "#2a2a2e" : "white"; scale: gm.containsMouse ? 1.02 : 1; Behavior on scale { NumberAnimation { duration: Theme.fast } }
                        Image { anchors { fill: parent; margins: 1 } source: g.p?.shot ? g.p.shot.url : ""; fillMode: Image.PreserveAspectCrop; verticalAlignment: Image.AlignTop; mipmap: true }
                        Favicon { anchors.centerIn: parent; size: 36; visible: !g.p?.shot; icon: g.p?.icon ?? ""; host: g.p?.host ?? "" }
                        Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: w.curKey === g.key ? 3 : 1; border.color: w.curKey === g.key ? Theme.accent : Theme.separator }
                        MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.MiddleButton; onClicked: m => m.button === Qt.MiddleButton ? w.closeKey(g.key) : w.show(g.key) }
                        Rectangle { visible: gm.containsMouse || xm.containsMouse; anchors { right: parent.right; top: parent.top; margins: 7 } width: 22; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.6); Sym { anchors.centerIn: parent; text: "close"; size: 14; color: "white" } MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onClicked: w.closeKey(g.key) } }
                    }
                    Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 } spacing: 6; Rectangle { visible: !!g.p?.group; y: 5; width: 8; height: 8; radius: 4; color: Theme.accents[g.p?.group] ?? "transparent" } Favicon { size: 14; icon: g.p?.icon ?? ""; host: g.p?.host ?? "" } Txt { width: Math.min(implicitWidth, gv.cellWidth - 60); text: g.p?.title ?? ""; font.pixelSize: 12 } }
                }
            }
        }
    }
    Rectangle { id: note; property string text; property bool on: false; z: 1500; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - (on ? 62 : -10); Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack } } width: Math.min(w.width - 60, nt.implicitWidth + 32); height: 36; radius: 18; color: Theme.dark ? "#f0343438" : "#f0ffffff"; border.width: 1; border.color: Theme.separator; Txt { id: nt; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; leftPadding: 16; rightPadding: 16; text: note.text } Timer { id: noteT; interval: 3200; onTriggered: note.on = false } }
    DropArea { anchors { fill: parent; bottomMargin: parent.height - 90 } onDropped: d => { if (d.hasUrls) for (const u of d.urls) w.add(u, {}); else if (d.hasText) w.add(Rip.resolve(d.text, w.cfg.engine), {}); } }
    // ── sheets ──
    Sheet { id: gs; property string g; w: 340; title: "Name This Group"; onDismissed: w.cur.view.forceActiveFocus()
        function show(c) { g = c; gn.text = w.groupNames[c] ?? ""; open = true; gn.input.forceActiveFocus(); gn.input.selectAll(); }
        function ok() { w.nameGroup(g, gn.text.trim() || w.groupName(g)); close(); }
        Field { id: gn; width: parent.width; placeholder: "Name"; onAccepted: gs.ok(); onEscaped: gs.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: gs.close() } Btn { text: "Save"; primary: true; onClicked: gs.ok() } } }
    Sheet { id: ms; property string url; property string icon; property bool had; w: 380; title: had ? "Edit Bookmark" : "Add Bookmark"; onDismissed: w.cur.view.forceActiveFocus()
        function ok() { Rip.bookmark(url, mt.text.trim() || url, icon, mf.text.trim()); close(); }
        Field { id: mt; width: parent.width; placeholder: "Name"; onAccepted: ms.ok(); onEscaped: ms.close() }
        Field { id: mf; width: parent.width; icon: "folder"; placeholder: "Folder (optional)"; onAccepted: ms.ok(); onEscaped: ms.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { visible: ms.had; text: "Remove"; danger: true; onClicked: { Rip.unbookmark(ms.url); ms.close(); } } Btn { text: "Cancel"; onClicked: ms.close() } Btn { text: "Save"; primary: true; onClicked: ms.ok() } } }
    Sheet { id: ps; property bool paper; property bool wide; w: 360; title: "Print"; onDismissed: w.cur.view.forceActiveFocus()
        function go(p) { paper = p; const n = w.cur.title.replace(/[\/\x00-\x1f]/g, "-").slice(0, 70) || "Page", dir = p ? "/tmp" : Os.home + "/Downloads"; w.cur.view.printToPdf(dir + "/" + Rip.uniqueDownload(dir, n + ".pdf"), WebEngineView.A4, wide ? WebEngineView.Landscape : WebEngineView.Portrait); close(); }
        Item { width: parent.width; height: 30; Txt { text: "Orientation"; height: 28 } Segmented { anchors.right: parent.right; value: ps.wide; options: [{ value: false, label: "Portrait" }, { value: true, label: "Landscape" }]; onPicked: v => ps.wide = v } }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: ps.close() } Btn { text: "Print"; onClicked: ps.go(true) } Btn { text: "Save as PDF"; primary: true; onClicked: ps.go(false) } } }
    Sheet {
        id: js
        readonly property var d: w.cur?.dialog ?? null
        readonly property bool cert: !!d && d.type === "cert"
        readonly property int kind: d && !cert ? d.type : -1
        open: !!d; dismissable: false; w: 400
        title: !d ? "" : cert ? "This connection isn’t private" : kind === JavaScriptDialogRequest.DialogTypeBeforeUnload ? "Leave this page?" : (w.cur.host || "This page") + " says"
        onDChanged: if (d && d.type === JavaScriptDialogRequest.DialogTypePrompt) { jf.text = d.defaultText; jft.start(); }
        Timer { id: jft; interval: 60; onTriggered: { jf.input.forceActiveFocus(); jf.input.selectAll(); } }
        function end(ok) { if (!d) return; const x = d, c = cert; w.cur.dialog = null; if (c) { if (ok) { x.cert.acceptCertificate(); w.cur.badCert = true; } else { x.cert.rejectCertificate(); } } else ok ? x.dialogAccept(jf.text) : x.dialogReject(); w.cur.view.forceActiveFocus(); }
        Keys.onReturnPressed: if (!cert) end(true)
        Keys.onEscapePressed: end(false)
        Txt { width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 14; text: js.cert ? "Someone may be pretending to be " + w.cur.host + " to steal passwords or messages. (" + js.d.message + ")" : js.kind === JavaScriptDialogRequest.DialogTypeBeforeUnload ? "Changes you made may not be saved." : js.d?.message ?? "" }
        Field { id: jf; visible: js.kind === JavaScriptDialogRequest.DialogTypePrompt; width: parent.width; onAccepted: js.end(true); onEscaped: js.end(false) }
        Row { anchors.right: parent.right; spacing: 8; Btn { visible: js.kind !== JavaScriptDialogRequest.DialogTypeAlert; text: js.cert ? "Go Back" : js.kind === JavaScriptDialogRequest.DialogTypeBeforeUnload ? "Stay" : "Cancel"; primary: js.cert; onClicked: js.end(false) } Btn { text: js.cert ? "Continue Anyway" : js.kind === JavaScriptDialogRequest.DialogTypeBeforeUnload ? "Leave" : "OK"; danger: js.cert; primary: !js.cert; onClicked: js.end(true) } }
    }
    Sheet { id: au; readonly property var d: w.cur?.auth ?? null; open: !!d; dismissable: false; w: 360; title: "Sign in"
        function end(ok) { if (!d) return; const x = d; w.cur.auth = null; ok ? x.dialogAccept(auu.text, aup.text) : x.dialogReject(); aup.text = ""; }
        onDChanged: if (d) Qt.callLater(() => auu.input.forceActiveFocus())
        Txt { width: parent.width; wrapMode: Text.Wrap; color: Theme.text2; text: au.d ? String(au.d.url).replace(/^(https?:\/\/[^\/]+).*/, "$1") + " asks for a name and password." : "" }
        Field { id: auu; width: parent.width; icon: "person"; placeholder: "Name"; onAccepted: aup.input.forceActiveFocus(); onEscaped: au.end(false) }
        Field { id: aup; width: parent.width; icon: "key"; secret: true; placeholder: "Password"; onAccepted: au.end(true); onEscaped: au.end(false) }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: au.end(false) } Btn { text: "Sign In"; primary: true; onClicked: au.end(true) } } }
    Prefs { id: ss; win: w }
    Commands { id: pal; win: w }
    Depth { id: dw; win: w; onDismissed: w.cur.view.forceActiveFocus() }
    FileDialog { id: dp; title: "Choose a Picture"; currentFolder: "file://" + Rip.wallpapers(); nameFilters: ["Pictures (*.jpg *.jpeg *.png *.webp *.avif *.bmp)"]; onAccepted: dw.make(decodeURIComponent(String(selectedFile).slice(7))) }
    FileDialog { id: sd; property var req; fileMode: FileDialog.SaveFile; onAccepted: { const p = decodeURIComponent(String(selectedFile).slice(7)), i = p.lastIndexOf("/"); req.downloadDirectory = p.slice(0, i); req.downloadFileName = p.slice(i + 1); w.app.take(req); } onRejected: req.cancel() }
    Menu { id: ctx; onClosed: if (!addr.editing && w.cur && !w.cur.blank && !ms.open && !ss.open && !ps.open && !bar.on) w.cur.view.forceActiveFocus() }
    Component.onCompleted: if (secret) side = false
    onClosing: { for (const t of all()) if (t.popped) t.pop(); }
}
