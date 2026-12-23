import QtQuick
import Kit
AppWindow {
    id: w
    required property var app
    property string start: Os.home
    property var select: []
    property int tab: 0
    readonly property bool picker: false
    property Item pane: null
    property alias menu: menu
    property bool dragCopy: false
    width: 980; height: 620
    title: pane ? pane.title : "Files"
    readonly property bool bar: app.cfg.sidebar && width > 640
    readonly property real sbw: bar ? sideW : 0
    property real sideW: Os.setting("sideW", 208)
    // the preview beside the files; Columns and Gallery bring their own
    property bool wantPreview: Os.setting("sidePreview", true)
    property real prevW: Os.setting("prevW", 280)
    readonly property bool previewOn: wantPreview && !!pane && pane.view !== "columns" && pane.view !== "gallery" && width - sbw - prevW > 330
    readonly property real pvw: previewOn ? prevW : 0
    function togglePreview() { wantPreview = !wantPreview; Os.setSetting("sidePreview", wantPreview); }

    // ── tabs ──
    ListModel { id: tabs }
    property int serial: 0
    function page(i) { return pages.count > i && i >= 0 ? pages.itemAt(i) : null; }
    function addTab(path) { tabs.append({ key: ++serial, first: path || Os.home }); tab = tabs.count - 1; activate(); }
    function activate() { Qt.callLater(() => { const p = page(tab); if (p) { pane = p.last; pane.forceActiveFocus(); } }); }
    function closeTab(i) { if (tabs.count < 2) return close(); closed = closed.concat([page(i).main.loc]); tabs.remove(i); if (tab >= tabs.count || i < tab) tab = Math.max(0, tab - 1); activate(); }
    property var closed: []
    onTabChanged: activate()
    Component.onCompleted: { addTab(start); if (select.length) Qt.callLater(() => pane?.main.selectPaths(select)); }

    // ── services for panes ──
    function say(t) { toast.text = t; toast.on = true; toastT.restart(); }
    function ask(t, btn, fn, sub, danger) { askS.title = t; askS.sub = sub ?? ""; askS.btn = btn; askS.fn = fn; askS.danger = !!danger; askS.open = true; askB.forceActiveFocus(); }
    function info(l) { infoS.show(l); }
    function customize(l) { lookS.show(l); }
    signal looked
    function renameMany(l) { renS.show(l); }
    function sizes(p) { szS.show(p); }
    function openWith(l, mime) { owS.show(l, mime); }
    function compress(l) { zipS.show(l); }
    function quickLook() { ql.toggle(); }
    function emptyTrash() { ask("Empty the Trash?", "Empty Trash", () => Ops.emptyTrash(), "Everything in it is deleted forever. You can’t undo this.", true); }
    function favourite(p) { const f = app.cfg.favourites; app.cfg.put("favourites", f.includes(p) ? f.filter(x => x !== p) : f.concat([p])); }
    function split() { const p = page(tab); if (p) p.toggleSplit(); }
    function startDrag(l, dir) {
        if (!l.length || src.Drag.active) return;
        const e = dir.get(dir.indexOf(l[0]));
        ghost.icon = e.icon; ghost.thumb = e.thumb; ghost.name = e.name; ghost.n = l.length;
        src.Drag.mimeData = { "text/uri-list": l.map(p => "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F")).join("\r\n") + "\r\n", "text/plain": l.join("\n") };
        ghost.grabToImage(r => { src.Drag.imageSource = r.url; src.Drag.active = true; });
    }
    function key(e) {
        const c = e.modifiers & Qt.ControlModifier, s = e.modifiers & Qt.ShiftModifier, k = e.key;
        if (c && k === Qt.Key_T) { if (s && closed.length) { addTab(closed[closed.length - 1]); closed = closed.slice(0, -1); } else addTab(pane.virt ? Os.home : pane.loc); }
        else if (c && k === Qt.Key_W) s ? close() : closeTab(tab);
        else if (c && k === Qt.Key_Q) Qt.quit();
        else if (c && (k === Qt.Key_Tab || k === Qt.Key_Backtab || k === Qt.Key_PageDown || k === Qt.Key_PageUp)) tab = (tab + (s || k === Qt.Key_PageUp || k === Qt.Key_Backtab ? tabs.count - 1 : 1)) % tabs.count;
        else if (c && k === Qt.Key_L || k === Qt.Key_F4 || e.text === "/" || e.text === "~") { path.edit(e.text === "/" ? "/" : e.text === "~" ? "~/" : ""); }
        else if (c && k === Qt.Key_F || k === Qt.Key_F3 && !s) find.input.forceActiveFocus();
        else if (c && s && k === Qt.Key_P) togglePreview();
        else if (c && k === Qt.Key_B) app.cfg.put("sidebar", !app.cfg.sidebar);
        else if (c && k === Qt.Key_Backslash) split();
        else if (k === Qt.Key_F6 || k === Qt.Key_Tab) { const p = page(tab); if (p.two) p.other().focusView(); }
        else if (c && k === Qt.Key_S) selS.show();
        else if (k === Qt.Key_F11) Os.fullscreen();
        else if (c && k === Qt.Key_Comma) setS.open = true;
        else if (k === Qt.Key_F1) keyS.open = true;
        else return false;
        return true;
    }

    // ── window ──
    Glass { anchors.fill: parent; side: w.sbw; Behavior on side { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } }
    Item { width: w.sbw; height: parent.height; clip: true; visible: w.sbw > 0; Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } } Sidebar { win: w; width: w.sideW; height: parent.height } }
    MouseArea { visible: w.bar; x: w.sbw - 3; width: 6; y: 52; height: parent.height - y; z: 20; cursorShape: Qt.SplitHCursor; onPositionChanged: e => w.sideW = Math.max(150, Math.min(340, mapToItem(null, e.x, 0).x)); onReleased: Os.setSetting("sideW", w.sideW) }
    Bar { win: w; width: parent.width; height: 52 }
    Lights { win: w; x: 19; y: 19 }

    Item {
        id: tool
        anchors { left: parent.left; leftMargin: Math.max(w.sbw, 88) + 8; right: parent.right; rightMargin: 12; top: parent.top }
        height: 52
        Group {
            id: nav
            anchors.verticalCenter: parent.verticalCenter
            IconBtn { icon: "side_navigation"; tip: "Sidebar (⌃B)"; onClicked: w.app.cfg.put("sidebar", !w.app.cfg.sidebar) }
            IconBtn { icon: "chevron_left"; size: 22; enabled: !!w.pane && w.pane.past.length > 0; tip: "Back"; onClicked: w.pane.back(); onRightClicked: w.menu.popup(w.pane.past.slice().reverse().slice(0, 12).map(h => ({ text: h.loc.replace(Os.home, "~"), action: () => w.pane.go(h.loc) }))) }
            IconBtn { icon: "chevron_right"; size: 22; enabled: !!w.pane && w.pane.ahead.length > 0; tip: "Forward"; onClicked: w.pane.forward() }
        }
        Item {
            id: path
            property bool editing: false
            anchors { left: nav.right; leftMargin: 8; right: acts.left; rightMargin: 8; verticalCenter: parent.verticalCenter } height: 30
            function edit(t) { editing = true; pf.text = t || (w.pane.virt ? "" : w.pane.loc + (w.pane.loc === "/" ? "" : "/")); pf.input.forceActiveFocus(); if (!t) pf.input.selectAll(); }
            function done() { editing = false; w.pane.focusView(); }
            function enter() { const p = Fs.expand(sug.idx >= 0 ? sug.list[sug.idx] : pf.text, w.pane.base); done(); if (Fs.isDir(p) || p === "trash:") w.pane.go(p); else if (Fs.exists(p)) w.pane.go(p.replace(/\/[^/]*$/, "") || "/", [p]); else w.say("There’s nothing at “" + p + "”."); }
            Txt { visible: !path.editing; anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter } text: w.pane ? w.pane.title : ""; font.pixelSize: 15; font.weight: Font.Bold; font.family: Theme.display; elide: Text.ElideMiddle }
            Bar { visible: !path.editing; win: w; anchors.fill: parent; onClicked: e => { if (!moved) dbl.restart(); } onDoubleClicked: dbl.stop(); Timer { id: dbl; interval: 260; onTriggered: path.edit("") } }
            Field {
                id: pf
                visible: path.editing; anchors.fill: parent; placeholder: "Go to a folder"; icon: "folder_open"
                onAccepted: path.enter(); onEscaped: path.done()
                input.onActiveFocusChanged: if (!input.activeFocus && path.editing) path.editing = false
                input.Keys.onDownPressed: sug.idx = Math.min(sug.list.length - 1, sug.idx + 1)
                input.Keys.onUpPressed: sug.idx = Math.max(-1, sug.idx - 1)
                input.Keys.onTabPressed: { if (sug.list.length) { pf.text = sug.list[Math.max(0, sug.idx)] + "/"; sug.idx = -1; } }
                onTextChanged: sug.idx = -1
            }
        }
        Row {
            id: acts
            anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 6
            Segmented { anchors.verticalCenter: parent.verticalCenter; visible: w.width > 780; value: w.pane ? w.pane.view : ""; options: [{ value: "icons", icon: "grid_view", tip: "Icons" }, { value: "list", icon: "view_list", tip: "List" }, { value: "columns", icon: "view_column", tip: "Columns" }, { value: "gallery", icon: "view_carousel", tip: "Gallery" }]; onPicked: v => w.pane.setView(v) }
            Group {
                IconBtn { id: vb; icon: w.width > 780 ? "sort" : "grid_view"; tip: "View options"; onClicked: w.menu.popupAt(vb, w.pane.viewMenu()) }
                IconBtn { id: nb; icon: "add"; size: 21; enabled: !!w.pane; tip: "New"; onClicked: w.menu.popupAt(nb, w.pane.newMenu()) }
                IconBtn { visible: w.width > 700; icon: "right_panel_open"; active: w.previewOn; tip: "Preview (⇧⌃P)"; onClicked: w.togglePreview() }
                IconBtn { id: mb; icon: "more_horiz"; tip: "More"; onClicked: w.menu.popupAt(mb, w.moreMenu()) }
            }
            Field {
                id: find
                anchors.verticalCenter: parent.verticalCenter
                width: input.activeFocus || text ? Math.min(230, w.width * 0.24) : 130; height: 28
                Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                icon: "search"; placeholder: "Search"; clearable: true
                onTextChanged: if (input.activeFocus) wait.restart()
                onAccepted: { wait.stop(); w.pane.search(text.trim()); w.pane.focusView(); }
                onEscaped: { w.pane.focusView(); }
                Timer { id: wait; interval: 280; onTriggered: w.pane.search(find.text.trim()) }
                Connections { target: w.pane; ignoreUnknownSignals: true; function onQueryChanged() { if (!find.input.activeFocus) find.text = w.pane.query; } }
                Connections { target: w; function onPaneChanged() { if (!find.input.activeFocus) find.text = w.pane?.query ?? ""; } }
            }
        }
    }
    function moreMenu() {
        const l = pane.sel;
        return [{ text: "Undo " + Ops.undoText, icon: "undo", shortcut: "⌃Z", enabled: Ops.undoText !== "", action: () => Ops.undo() }, { text: "Redo " + Ops.redoText, icon: "redo", shortcut: "⇧⌃Z", enabled: Ops.redoText !== "", action: () => Ops.redo() }, { sep: true },
            { text: "New Tab", icon: "tab", shortcut: "⌃T", action: () => addTab(pane.virt ? Os.home : pane.loc) }, { text: "New Window", icon: "select_window", shortcut: "⌃N", action: () => app.open(pane.virt ? "" : pane.loc) }, { text: page(tab)?.two ? "Close Split View" : "Split View", icon: "splitscreen_right", shortcut: "⌃\\", action: () => split() }, { sep: true },
            { text: "Select All", icon: "select_all", shortcut: "⌃A", action: () => pane.dir.selectAll() }, { text: "Select by Pattern…", icon: "filter_alt", shortcut: "⌃S", action: () => selS.show() }, { text: "Invert Selection", icon: "flip", shortcut: "⇧⌃I", action: () => pane.dir.invert() }, { sep: true },
            { text: "Go to Folder…", icon: "arrow_forward", shortcut: "⌃L", action: () => path.edit("") }, { text: "Open in Terminal", icon: "terminal", enabled: !pane.virt, action: () => Fs.terminal(pane.loc) }, { text: "Get Info", icon: "info", shortcut: "⌃I", action: () => info(l.length ? l : [pane.loc]) },
            pane.trashView ? { text: "Empty Trash…", icon: "delete_forever", danger: true, enabled: pane.dir.count > 0, action: () => emptyTrash() } : null, { sep: true },
            { text: "Preview", icon: "right_panel_open", shortcut: "⇧⌃P", checked: wantPreview, action: () => togglePreview() }, { text: "Path Bar", icon: "bottom_navigation", checked: app.cfg.pathBar, action: () => app.cfg.put("pathBar", !app.cfg.pathBar) }, { text: "Keyboard Shortcuts", icon: "keyboard", shortcut: "F1", action: () => keyS.open = true }, { text: "Settings…", icon: "settings", shortcut: "⌃,", action: () => setS.open = true }];
    }
    Rectangle {     // folder suggestions while typing a path
        id: sug
        property int idx: -1
        property var list: path.editing ? Fs.complete(pf.text, w.pane.base) : []
        visible: path.editing && list.length > 0; z: 50
        x: tool.x + path.x; y: 46; width: path.width; height: list.length * 26 + 10; radius: 10; color: Theme.sheet; border.width: 1; border.color: Theme.separator
        Column { x: 5; y: 5; Repeater { model: sug.list; Rectangle { required property string modelData; required property int index; width: sug.width - 10; height: 26; radius: 6; color: sug.idx === index ? Theme.accent : hv.hovered ? Theme.fill : "transparent"; HoverHandler { id: hv } Txt { x: 10; width: parent.width - 20; height: 26; text: parent.modelData.replace(Os.home, "~"); elide: Text.ElideMiddle; color: sug.idx === parent.index ? Theme.accentInk : Theme.text } TapHandler { gesturePolicy: TapHandler.WithinBounds; onPressedChanged: if (pressed) { sug.idx = parent.index; path.enter(); } } } } }
    }

    Item {
        id: strip
        x: w.sbw; y: 52; width: parent.width - x; height: tabs.count > 1 ? 32 : 0; visible: height > 0
        Row {
            x: 8; y: 1; spacing: 4
            Repeater {
                model: tabs
                Hover {
                    id: tb
                    required property int index
                    width: Math.min(200, (strip.width - 48) / tabs.count - 4); height: 28
                    active: w.tab === index; activeColor: Theme.fillHover
                    Txt { anchors { fill: parent; leftMargin: 26; rightMargin: 26 } horizontalAlignment: Text.AlignHCenter; text: w.page(tb.index)?.main?.title ?? ""; font.pixelSize: 12; color: tb.active ? Theme.text : Theme.text2 }
                    onClicked: w.tab = index
                    onMiddleClicked: w.closeTab(index)
                    onRightClicked: w.menu.popup([{ text: "Close Tab", icon: "close", shortcut: "⌃W", action: () => w.closeTab(tb.index) }, { text: "Close Other Tabs", action: () => { for (let i = tabs.count - 1; i >= 0; i--) if (i !== tb.index) w.closeTab(i); } }, { text: "Move to New Window", icon: "select_window", action: () => { const l = w.page(tb.index).main.loc; w.closeTab(tb.index); w.app.open(l); } }])
                    IconBtn { visible: tb.hovered || hovered; x: 4; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 20; implicitHeight: 20; radius: 5; icon: "close"; size: 14; onClicked: w.closeTab(tb.index) }
                    DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => w.pane.dropOn(d, w.page(tb.index).main.loc); Timer { interval: 600; running: parent.containsDrag; onTriggered: w.tab = tb.index } }
                }
            }
            IconBtn { icon: "add"; size: 17; onClicked: w.addTab(w.pane.virt ? Os.home : w.pane.loc) }
        }
    }
    Item {
        id: body
        x: w.sbw; y: 52 + strip.height; width: parent.width - x - side.width; height: parent.height - y - foot.height
        Repeater {
            id: pages
            model: tabs
            Item {
                id: pg
                required property int index
                required property string first
                property alias main: a
                property Item last: a
                property bool two: false
                property real cut: 0.5
                function other() { return last === a ? b.item : a; }
                function toggleSplit() { if (two) { const keep = last.loc; two = false; last = a; w.pane = a; a.go(keep); a.focusView(); } else { two = true; Qt.callLater(() => { b.item.go(a.virt ? Os.home : a.loc); b.item.focusView(); }); } }
                anchors.fill: parent; visible: w.tab === index
                Connections { target: w; function onPaneChanged() { if (w.pane === a || w.pane === b.item) pg.last = w.pane; } }
                Pane { id: a; win: w; width: pg.two ? parent.width * pg.cut - 1 : parent.width; height: parent.height; Component.onCompleted: go(pg.first) }
                Loader { id: b; active: pg.two; x: parent.width * pg.cut; width: parent.width - x; height: parent.height; sourceComponent: Component { Pane { win: w } } }
                Rectangle { visible: pg.two; x: parent.width * pg.cut - 1; width: 1; height: parent.height; color: Theme.separator }
                Rectangle { visible: pg.two; height: 2; y: 0; x: w.pane === b.item ? b.x : 0; width: w.pane === b.item ? b.width : a.width; color: Theme.accent; opacity: 0.8 }
                MouseArea { visible: pg.two; x: parent.width * pg.cut - 4; width: 8; height: parent.height; cursorShape: Qt.SplitHCursor; onPositionChanged: e => pg.cut = Math.max(0.2, Math.min(0.8, mapToItem(pg, e.x, 0).x / pg.width)) }
            }
        }
    }
    Item {
        id: side
        anchors.right: parent.right
        y: body.y; height: body.height; width: w.pvw; clip: true; visible: width > 0
        Timer { id: settled; interval: 500; running: true }
        Behavior on width { enabled: !grip.pressed && !settled.running; NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Rectangle { width: 1; height: parent.height; color: Theme.separator }
        Loader { width: w.prevW; height: parent.height; active: side.visible; sourceComponent: Component { SidePreview { win: w } } }
        MouseArea { id: grip; x: -3; width: 8; height: parent.height; cursorShape: Qt.SplitHCursor; onPositionChanged: e => w.prevW = Math.max(220, Math.min(460, w.width - mapToItem(null, e.x, 0).x)); onReleased: Os.setSetting("prevW", w.prevW) }
    }
    PathBar { id: foot; win: w; visible: w.app.cfg.pathBar; height: visible ? 28 : 0; x: w.sbw; width: parent.width - x; anchors.bottom: parent.bottom }

    // drag source and its picture
    Item { id: src; width: 1; height: 1; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction; Drag.proposedAction: Qt.CopyAction; Drag.hotSpot: Qt.point(24, 24); Drag.onDragFinished: Drag.active = false }
    Item {
        id: ghost
        property alias icon: gi.icon
        property alias thumb: gi.thumb
        property string name
        property int n
        x: -500; width: 180; height: 60
        FileIcon { id: gi; width: 48; height: 48 }
        Rectangle { x: 52; y: 13; width: Math.min(126, gt.implicitWidth + 14); height: 22; radius: 6; color: Theme.accent; Txt { id: gt; x: 7; width: parent.width - 14; height: 22; text: ghost.name; color: Theme.accentInk; font.pixelSize: 12; elide: Text.ElideMiddle } }
        Rectangle { visible: ghost.n > 1; x: 34; y: 34; width: Math.max(20, gn.implicitWidth + 10); height: 20; radius: 10; color: Theme.red; Txt { id: gn; anchors.centerIn: parent; text: ghost.n; color: "white"; font.pixelSize: 12; font.weight: Font.Bold } }
    }
    HoverHandler { id: mods; onPointChanged: w.dragCopy = !!(point.modifiers & Qt.ControlModifier) }

    RenameGuard { pane: w.pane }
    QuickLook { id: ql; win: w }
    JobsPanel { win: w; z: 950; anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: foot.height + 14 } }
    InfoSheet { id: infoS; win: w }
    CustomizeSheet { id: lookS; win: w }
    RenameSheet { id: renS; win: w }
    OpenWithSheet { id: owS; win: w }
    SettingsSheet { id: setS; win: w }
    // what fills a folder, biggest first; click a folder to look inside
    Sheet {
        id: szS
        property string at: ""
        property var rows: []
        property bool busy: false
        readonly property real total: rows.reduce((a, r) => a + r.n, 0)
        w: 520; title: "What Takes Up Space"
        function show(p) { at = p; rows = []; busy = true; open = true; Os.quick("sizes", [p], (ok, out) => { if (p !== at) return; busy = false; rows = out.split("\n").filter(x => x).map(x => { const i = x.indexOf("\t"); return { n: Number(x.slice(0, i)), path: x.slice(i + 1) }; }); }); }
        Item { width: parent.width; height: 28
            IconBtn { id: szUp; icon: "arrow_upward"; tip: "Up"; enabled: szS.at !== "/"; onClicked: szS.show(szS.at.replace(/\/[^\/]*$/, "") || "/") }
            Txt { x: 36; height: 28; width: parent.width - 130; elide: Text.ElideMiddle; text: szS.at.replace(Os.home, "~") }
            Txt { anchors.right: parent.right; height: 28; color: Theme.text2; text: szS.busy ? "Adding up…" : Os.bytes(szS.total) } }
        ListView {
            id: szL
            width: parent.width; height: 380; clip: true; model: szS.rows; boundsBehavior: Flickable.StopAtBounds; spacing: 2
            delegate: Hover {
                id: sz
                required property var modelData
                readonly property bool dir: Fs.isDir(modelData.path)
                readonly property real part: szS.rows.length ? modelData.n / Math.max(1, szS.rows[0].n) : 0
                width: szL.width; height: 34
                Rectangle { x: 34; y: 26; width: parent.width - 44; height: 4; radius: 2; color: Theme.fill; Rectangle { width: Math.max(3, parent.width * sz.part); height: 4; radius: 2; color: sz.part > 0.6 ? Theme.accents.red : sz.part > 0.25 ? Theme.accents.orange : Theme.accent } }
                Sym { x: 8; y: 7; text: sz.dir ? "folder" : "draft"; size: 18; fill: sz.dir ? 1 : 0; color: sz.dir ? Theme.accent : Theme.text2 }
                Txt { x: 34; y: 3; height: 20; width: parent.width - 130; elide: Text.ElideMiddle; text: sz.modelData.path.replace(/^.*\//, "") }
                Txt { anchors { right: parent.right; rightMargin: 10 } y: 3; height: 20; text: Os.bytes(sz.modelData.n); color: Theme.text2; font.pixelSize: 12 }
                onClicked: dir ? szS.show(modelData.path) : (szS.close(), w.pane.go(modelData.path.replace(/\/[^\/]*$/, "") || "/", [modelData.path]))
            }
        }
        Row { anchors.right: parent.right; Btn { text: "Done"; primary: true; onClicked: szS.close() } }
    }
    Sheet {
        id: askS
        property string sub; property string btn; property var fn; property bool danger
        w: 380
        Txt { width: parent.width; visible: text !== ""; text: askS.sub; color: Theme.text2; wrapMode: Text.Wrap }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: askS.close() } Btn { id: askB; text: askS.btn; primary: true; danger: askS.danger; onClicked: { askS.close(); askS.fn(); } } }
        onDismissed: w.pane.focusView()
    }
    Sheet {
        id: zipS
        property var list: []
        property string fmt: "zip"
        title: "Compress"; w: 400
        function show(l) { list = l; zn.text = l.length === 1 ? l[0].split("/").pop() : "Archive"; zp.text = ""; open = true; zn.input.forceActiveFocus(); zn.input.selectAll(); }
        function run() { const n = zn.text.trim(); if (!n || n.includes("/")) return; Ops.compress(list, n, fmt, fmt === "zip" || fmt === "7z" ? zp.text : ""); close(); }
        Row { spacing: 8; width: parent.width; Field { id: zn; width: parent.width - 236; onAccepted: zipS.run(); onEscaped: zipS.close() } Segmented { value: zipS.fmt; options: [{ value: "zip", label: "zip" }, { value: "7z", label: "7z" }, { value: "tar.gz", label: "gz" }, { value: "tar.zst", label: "zst" }]; onPicked: v => zipS.fmt = v } }
        Field { id: zp; visible: zipS.fmt === "zip" || zipS.fmt === "7z"; width: parent.width; secret: true; icon: "key"; placeholder: "Password (optional)"; onAccepted: zipS.run(); onEscaped: zipS.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: zipS.close() } Btn { text: "Compress"; primary: true; onClicked: zipS.run() } }
        onDismissed: w.pane.focusView()
    }
    Sheet {
        id: pwS
        property string archive
        title: "Password needed"; w: 380
        function run() { Ops.extract(archive, archive.replace(/\/[^/]*$/, ""), pw.text); pw.text = ""; close(); }
        Txt { width: parent.width; wrapMode: Text.Wrap; color: Theme.text2; text: "“" + pwS.archive.split("/").pop() + "” is encrypted." }
        Field { id: pw; width: parent.width; secret: true; icon: "key"; placeholder: "Password"; onAccepted: pwS.run(); onEscaped: pwS.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: pwS.close() } Btn { text: "Extract"; primary: true; onClicked: pwS.run() } }
        onDismissed: w.pane.focusView()
    }
    Sheet {
        id: selS
        title: "Select by pattern"; w: 360
        function show() { open = true; sp.text = "*"; sp.input.forceActiveFocus(); sp.input.selectAll(); }
        function run() { w.pane.dir.selectPattern(sp.text); close(); }
        Field { id: sp; width: parent.width; placeholder: "*.png"; onAccepted: selS.run(); onEscaped: selS.close() }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: selS.close() } Btn { text: "Select"; primary: true; onClicked: selS.run() } }
        onDismissed: w.pane.focusView()
    }
    Sheet {
        id: keyS
        title: "Keyboard shortcuts"; w: 620
        readonly property var keys: [["Open", "↩"], ["Quick Look", "Space"], ["Rename", "F2"], ["Get Info", "⌃I"], ["Move to Trash", "Del"], ["Delete forever", "⇧Del"], ["Copy / Cut / Paste", "⌃C ⌃X ⌃V"], ["Copy path", "⇧⌃C"], ["Duplicate", "⌃D"], ["Undo / Redo", "⌃Z ⇧⌃Z"], ["New folder", "⇧⌃N"], ["Folder with selection", "⌃G"], ["Back / Forward", "⌥← ⌥→"], ["Parent folder", "⌥↑"], ["Go to folder", "⌃L or /"], ["Search", "⌃F"], ["New tab / window", "⌃T ⌃N"], ["Next tab", "⌃⇥"], ["Reopen closed tab", "⇧⌃T"], ["Split view", "⌃\\"], ["Other pane", "⇥"], ["Views", "⌃1 – ⌃4"], ["Icon size", "⌃+ ⌃−"], ["Hidden files", "⌃H"], ["Sidebar", "⌃B"], ["Preview beside the files", "⇧⌃P"], ["Select by pattern", "⌃S"]]
        Grid { columns: 2; columnSpacing: 28; Repeater { model: keyS.keys; Item { required property var modelData; width: 278; height: 25; Txt { text: parent.modelData[0]; height: 25 } Txt { anchors.right: parent.right; height: 25; text: parent.modelData[1]; color: Theme.text2 } Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: Theme.separator } } } }
        Txt { width: parent.width; wrapMode: Text.Wrap; color: Theme.text2; font.pixelSize: 12; text: "Search understands kind:pdf, ext:png, size:>10mb, modified:week, tag:red and in:contents. Hold ⌃ while dropping to copy instead of move." }
        onDismissed: w.pane.focusView()
    }
    Rectangle {
        id: toast
        property string text
        property bool on: false
        z: 980; anchors.horizontalCenter: parent.horizontalCenter; y: on ? parent.height - height - foot.height - 16 : parent.height + 6
        width: Math.min(parent.width - 60, tt.implicitWidth + 36); height: tt.implicitHeight + 18; radius: 14; color: Theme.sheet; border.width: 1; border.color: Theme.separator; visible: y < parent.height
        Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Txt { id: tt; anchors.centerIn: parent; width: Math.min(implicitWidth, w.width - 96); text: toast.text; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter }
        Timer { id: toastT; interval: 4200; onTriggered: toast.on = false }
    }
    Connections { target: Ops; function onFailed(m) { if (!w.active) return; if (m.startsWith("PASSWORD:")) { pwS.archive = m.slice(9); pwS.open = true; pw.input.forceActiveFocus(); } else w.say(m); } }
    Menu { id: menu }
}
