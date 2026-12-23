import QtQuick
import Kit
// The Open and Save panel other apps get (through the desktop portal, see portal.h). It is a small Cove window: same sidebar,
// views, search, Quick Look and favourites. Answers exactly once; closing it is Cancel.
AppWindow {
    id: w
    required property var app
    required property var req
    readonly property bool picker: true
    readonly property bool saving: req.kind === "save"
    readonly property bool folders: req.directory || req.kind === "saves"
    readonly property bool multiple: req.multiple && !saving && req.kind !== "saves"
    readonly property bool dirsOnly: folders
    property int filter: req.filter >= 0 ? req.filter : req.filters.length ? 0 : -1
    readonly property var accepts: folders || filter < 0 ? [] : req.filters[filter].rules
    property var picks: { const m = {}; for (const c of req.choices) m[c.id] = c.value || (c.options.length ? c.options[0].value : "false"); return m; }
    property string pickView: Os.setting("pickView", "icons")
    function setPickView(v) { pickView = v; Os.setSetting("pickView", v); }
    property Item pane: view
    property alias menu: menu
    property bool dragCopy: false
    property bool answered: false
    property string lastDir: Os.home
    width: 880; height: saving ? 580 : 560
    title: req.title || (saving || req.kind === "saves" ? "Save" : folders ? "Choose a Folder" : "Open")
    readonly property real sbw: width > 640 ? 190 : 0

    function answer(paths) {
        if (answered) return;
        answered = true;
        if (paths.length) {
            const d = Object.assign({}, Os.setting("pickDirs", {})); d[req.app || "*"] = folders && !saving ? paths[0] : up(paths[0]);
            const ks = Object.keys(d); if (ks.length > 80) delete d[ks[0]];
            Os.setSetting("pickDirs", d);
            if (!folders) for (const p of paths.slice(0, 5)) Fs.remember(p);
        }
        FilePortal.reply(req.id, paths, filter, picks);
        close();
    }
    function cancel() { answer([]); }
    onClosing: { if (!answered) { answered = true; FilePortal.reply(req.id, []); } destroy(200); }
    Connections { target: FilePortal; function onClosed(id) { if (id === w.req.id) { w.answered = true; w.close(); } } }

    function up(p) { return p.replace(/\/[^/]*$/, "") || "/"; }
    // where a new file would go
    readonly property string here: { const p = view.view === "columns" ? view.dir.path : view.loc; return p.startsWith("/") ? p : lastDir; }
    Connections { target: view; function onLocChanged() { if (view.loc.startsWith("/")) w.lastDir = view.loc; } }
    readonly property bool ready: saving ? nameF.text.trim() !== "" : folders ? (view.sel.length > 0 || view.loc.startsWith("/")) : view.sel.length > 0
    function fullName() {
        let n = nameF.text.trim();
        const g = filter >= 0 ? req.filters[filter].rules.filter(r => /^g:\*\.[\w.]+$/.test(r)) : [];
        if (n && !/\.[^.\/ ]{1,8}$/.test(n) && g.length && g.length === req.filters[filter].rules.length) n += g[0].slice(3).toLowerCase();
        return n;
    }
    function accept() {
        if (!ready) return;
        if (saving) {
            let p = Fs.expand(fullName(), here);
            if (Fs.isDir(p)) { view.go(p); nameF.text = p.split("/").pop() === nameF.text ? "" : nameF.text; return; }
            if (!Fs.isDir(up(p))) return say("The folder “" + up(p) + "” doesn’t exist.");
            if (!Fs.exists(p)) return answer([p]);
            return ask("“" + p.split("/").pop() + "” already exists. Replace it?", "Replace", () => answer([p]), "The file in “" + (up(p).split("/").pop() || "/") + "” will be overwritten.", true);
        }
        const l = view.sel;
        if (req.kind === "saves") {
            const d = l.length ? l[0] : here, out = req.files.map(f => d.replace(/\/$/, "") + "/" + f.split("/").pop()), clash = out.filter(f => Fs.exists(f));
            return clash.length ? ask(clash.length === 1 ? "“" + clash[0].split("/").pop() + "” already exists. Replace it?" : clash.length + " of these files already exist. Replace them?", "Replace", () => answer(out), "", true) : answer(out);
        }
        if (folders) return answer(l.length ? l : [here]);
        const files = l.filter(x => !Fs.isDir(x));
        if (files.length) return answer(files);
        view.go(l[0]);
    }
    // a click on a file in a Save panel takes over its name
    Connections {
        target: view
        function onSelChanged() {
            if (!w.saving || view.sel.length !== 1 || view.renaming || Fs.isDir(view.sel[0])) return;
            nameF.text = view.sel[0].split("/").pop();
        }
    }
    Component.onCompleted: {
        const f = req.file, dirs = Os.setting("pickDirs", {}), first = f ? up(f) : req.folder || dirs[req.app || "*"] || Os.home;
        if (saving) nameF.text = req.name || (f ? f.split("/").pop() : "");
        view.go(Fs.isDir(first) ? first : Os.home, f && Fs.exists(f) && !saving ? [f] : []);
        Qt.callLater(() => { if (saving) { nameF.input.forceActiveFocus(); const n = nameF.text, i = n.lastIndexOf("."); nameF.input.select(0, i > 0 ? i : n.length); } else view.forceActiveFocus(); });
    }

    // ── services the views use ──
    function say(t) { toast.text = t; toast.on = true; toastT.restart(); }
    function ask(t, btn, fn, sub, danger) { askS.title = t; askS.sub = sub ?? ""; askS.btn = btn; askS.fn = fn; askS.danger = !!danger; askS.open = true; askB.forceActiveFocus(); }
    function info(l) { ql.toggle(); }
    function renameMany(l) {}
    function openWith(l, m) {}
    function compress(l) {}
    function sizes(p) {}
    function emptyTrash() {}
    function startDrag(l, d) {}
    function quickLook() { ql.toggle(); }
    function addTab(p) { view.go(p); }
    function favourite(p) { const f = app.cfg.favourites; app.cfg.put("favourites", f.includes(p) ? f.filter(x => x !== p) : f.concat([p])); }
    function key(e) {
        const c = e.modifiers & Qt.ControlModifier;
        if (c && e.key === Qt.Key_F || e.key === Qt.Key_F3) find.input.forceActiveFocus();
        else if (c && e.key === Qt.Key_L || e.text === "/" || e.text === "~") where.edit(e.text === "/" ? "/" : e.text === "~" ? "~/" : here + "/");
        else if (c && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) cancel();
        else if (c && e.key === Qt.Key_S && saving) accept();
        else return false;
        return true;
    }

    // ── window ──
    Glass { anchors.fill: parent; side: w.sbw }
    Item { width: w.sbw; height: parent.height; clip: true; visible: w.sbw > 0; Sidebar { win: w; width: w.sbw; height: parent.height } }
    Bar { win: w; width: parent.width; height: 52 }
    Txt { visible: w.sbw > 0; x: 19; width: w.sbw - 30; height: 52; text: w.title.replace(/ [-–—] [^-–—]+$/, ""); font.weight: Font.Bold; font.pixelSize: 14; elide: Text.ElideRight }

    Item {
        id: tool
        anchors { left: parent.left; leftMargin: w.sbw + 12; right: parent.right; rightMargin: 14 } height: 52
        Group {
            id: nav
            anchors.verticalCenter: parent.verticalCenter
            IconBtn { icon: "chevron_left"; size: 22; enabled: view.past.length > 0; tip: "Back"; onClicked: view.back() }
            IconBtn { icon: "chevron_right"; size: 22; enabled: view.ahead.length > 0; tip: "Forward"; onClicked: view.forward() }
        }
        Segmented { id: vs; anchors { left: nav.right; leftMargin: 8; verticalCenter: parent.verticalCenter } value: view.view; options: [{ value: "icons", icon: "grid_view", tip: "Icons" }, { value: "list", icon: "view_list", tip: "List" }, { value: "columns", icon: "view_column", tip: "Columns" }]; onPicked: v => view.setView(v) }
        // folder: a menu of the folders above it; type a path with / ~ or ⌃L
        Item {
            id: where
            property bool editing: false
            anchors { left: vs.right; leftMargin: 12; right: find.left; rightMargin: 12; verticalCenter: parent.verticalCenter } height: 28
            function edit(t) { editing = true; pf.text = t; pf.input.forceActiveFocus(); }
            function done() { editing = false; view.focusView(); }
            Btn {
                id: wb
                visible: !where.editing; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, parent.width)
                text: view.title + "  ⌄"
                onClicked: {
                    const m = []; let p = w.here;
                    for (; ; p = w.up(p)) { const q = p; m.push({ text: q === "/" ? "Computer" : q === Os.home ? "Home" : q.split("/").pop(), icon: q === "/" ? "hard_drive" : q === Os.home ? "home" : "folder", checked: q === view.loc, action: () => view.go(q) }); if (q === "/") break; }
                    w.menu.popupAt(wb, m.concat([{ sep: true }, { text: "Go to Folder…", icon: "arrow_forward", shortcut: "⌃L", action: () => where.edit(w.here + "/") }]));
                }
            }
            Field {
                id: pf
                visible: where.editing; anchors.fill: parent; icon: "folder_open"; placeholder: "Go to a folder"
                onEscaped: where.done()
                onAccepted: { const p = Fs.expand(text, w.here); where.done(); if (Fs.isDir(p)) view.go(p); else if (Fs.exists(p)) view.go(w.up(p), [p]); else w.say("There’s nothing at “" + p + "”."); }
                input.onActiveFocusChanged: if (!input.activeFocus && where.editing) where.editing = false
                input.Keys.onTabPressed: { const c = Fs.complete(text, w.here); if (c.length) text = c[0] + "/"; }
            }
        }
        Field {
            id: find
            anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 150; icon: "search"; placeholder: "Search"; clearable: true
            onTextChanged: if (input.activeFocus) wait.restart()
            onAccepted: { wait.stop(); view.search(text.trim()); view.focusView(); }
            onEscaped: view.focusView()
            Timer { id: wait; interval: 280; onTriggered: view.search(find.text.trim()) }
            Connections { target: view; function onLocChanged() { if (!view.loc.startsWith("search:") && !find.input.activeFocus) find.text = ""; } }
        }
    }
    Item {
        id: nameRow
        visible: w.saving
        anchors { top: tool.bottom; left: tool.left; right: tool.right } height: visible ? 44 : 0
        Txt { id: sl; height: 32; text: "Save As"; color: Theme.text2 }
        Field { id: nameF; anchors { left: sl.right; leftMargin: 12; right: parent.right } height: 32; placeholder: "Name"; onAccepted: w.accept(); onEscaped: w.cancel(); input.Keys.onDownPressed: view.focusView() }
    }
    Rectangle { visible: w.saving; anchors { top: nameRow.bottom; left: tool.left; right: tool.right } height: 1; color: Theme.separator }
    Item {
        anchors { top: nameRow.bottom; topMargin: w.saving ? 1 : 0; left: parent.left; leftMargin: w.sbw; right: side.left; bottom: foot.top }
        Pane { id: view; win: w; anchors.fill: parent }
        RenameGuard { pane: view }
    }
    // what is selected
    Item {
        id: side
        readonly property bool on: !w.folders && !w.saving && view.view !== "columns" && w.width > 760           // always there: files must not move between the two clicks of a double click
        anchors { top: nameRow.bottom; bottom: foot.top; right: parent.right } width: on ? 220 : 0; clip: true
        Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Rectangle { width: 1; height: parent.height; color: Theme.separator }
        Loader { width: 220; height: parent.height; active: side.on; sourceComponent: Component { Item { Preview { anchors { fill: parent; margins: 14 } path: view.sel.length === 1 ? view.sel[0] : view.sel.length || !view.loc.startsWith("/") ? "" : view.loc; details: true } } } }
    }

    // ── bottom: filter and the app's own questions, then the buttons ──
    Item {
        id: foot
        anchors { left: parent.left; leftMargin: w.sbw; right: parent.right; bottom: parent.bottom }
        height: 52 + (ch.visible ? ch.height + 6 : 0)
        Rectangle { width: parent.width; height: 1; color: Theme.separator }
        Flow {
            id: ch
            visible: w.req.choices.length > 0; x: 16; y: 12; width: parent.width - 32; spacing: 16
            Repeater {
                model: w.req.choices
                Row {
                    id: cr
                    required property var modelData
                    readonly property bool yes: !modelData.options.length
                    spacing: 8
                    function put(v) { const m = Object.assign({}, w.picks); m[modelData.id] = v; w.picks = m; }
                    Check { visible: cr.yes; text: cr.modelData.label; checked: w.picks[cr.modelData.id] === "true"; onToggled: v => cr.put(v ? "true" : "false"); anchors.verticalCenter: parent.verticalCenter }
                    Txt { visible: !cr.yes; height: 28; text: cr.modelData.label; color: Theme.text2 }
                    Btn { id: cb; visible: !cr.yes; text: (cr.modelData.options.find(o => o.value === w.picks[cr.modelData.id])?.label ?? "") + "  ⌄"; onClicked: w.menu.popupAt(cb, cr.modelData.options.map(o => ({ text: o.label, checked: o.value === w.picks[cr.modelData.id], action: () => cr.put(o.value) }))) }
                }
            }
        }
        Row {
            anchors { left: parent.left; leftMargin: 16; bottom: parent.bottom; bottomMargin: 12 } spacing: 8
            Btn { visible: w.saving || w.folders; text: "New Folder"; enabled: !view.virt && view.dir.writable; onClicked: view.newFolder(false) }
            Btn { id: fb; visible: w.req.filters.length > 0 && !w.folders; text: w.filter >= 0 ? w.req.filters[w.filter].name + "  ⌄" : ""; width: Math.min(implicitWidth, 300); enabled: w.req.filters.length > 1; onClicked: w.menu.popupAt(fb, w.req.filters.map((f, i) => ({ text: f.name, checked: i === w.filter, action: () => w.filter = i }))) }
        }
        Row {
            anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 12 } spacing: 8
            Btn { text: "Cancel"; onClicked: w.cancel() }
            Btn { text: (w.req.accept || "").replace(/_(?=\w)/, "") || (w.saving || w.req.kind === "saves" ? "Save" : w.folders ? "Choose" : "Open"); primary: true; enabled: w.ready; onClicked: w.accept() }
        }
    }

    QuickLook { id: ql; win: w }
    Sheet {
        id: askS
        property string sub; property string btn; property var fn; property bool danger
        w: 380
        Txt { width: parent.width; visible: text !== ""; text: askS.sub; color: Theme.text2; wrapMode: Text.Wrap }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: askS.close() } Btn { id: askB; text: askS.btn; primary: true; danger: askS.danger; onClicked: { askS.close(); askS.fn(); } } }
        onDismissed: if (!w.answered) view.focusView()
    }
    Rectangle {
        id: toast
        property string text
        property bool on: false
        z: 980; anchors.horizontalCenter: parent.horizontalCenter; y: on ? parent.height - height - foot.height - 14 : parent.height + 6
        width: Math.min(parent.width - 60, tt.implicitWidth + 36); height: tt.implicitHeight + 18; radius: height / 2; color: Theme.sheet; border.width: 1; border.color: Theme.separator; visible: y < parent.height
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Txt { id: tt; anchors.centerIn: parent; width: Math.min(implicitWidth, w.width - 96); text: toast.text; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter }
        Timer { id: toastT; interval: 4200; onTriggered: toast.on = false }
    }
    Menu { id: menu }
}
