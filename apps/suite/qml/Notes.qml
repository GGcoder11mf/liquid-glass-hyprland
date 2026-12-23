import QtQuick
import Kit
Frame {
    id: w
    width: 1000; height: 640; minimumWidth: 600
    title: "Notes"
    readonly property real listW: 270
    property bool wantFolders: Os.setting("folders", true)
    readonly property bool folders: wantFolders && width >= 880       // half a Split View: list and note only
    side: (folders ? 190 : 0) + listW
    property string path: ""
    property bool dirty: false
    property string saved: ""            // what is in the file
    property bool touched: false         // edited since it was opened: its file gets the title as its name when left
    property bool loading: false
    NoteStore { id: st; onChanged: w.sync() }
    readonly property var note: st.notes.find(n => n.path === path) ?? null
    function sync() { if (path && !dirty && Sys.exists(path) && st.stale(path)) { const p = ed.cursorPosition; loading = true; saved = st.read(path); ed.text = saved; loading = false; ed.cursorPosition = Math.min(p, ed.length); } if (path && !dirty && !Sys.exists(path)) open(st.notes[0]?.path ?? ""); }
    function flush(rename) {
        if (!path || (!dirty && !(rename && touched))) return;
        const t = ed.getText(0, ed.length), n = st.write(path, t, !!rename);
        if (n) { path = n; saved = t; dirty = false; touched = touched && !rename; }
        else ask.show({ title: "The note couldn’t be saved", text: "Check that there is free space and that the Notes folder is writable. Your text is still here.", buttons: [{ text: "OK", primary: true, cancel: true }] });
    }
    function open(p) {
        if (p === path) return;
        endDraw();
        const old = path, txt = ed.getText(0, ed.length);
        saver.stop();
        if (old && txt.trim() === "" && Sys.exists(old)) { dirty = false; path = ""; st.remove(old); }      // empty notes don't pile up
        else if (old) flush(true);
        loading = true; path = p; saved = p ? st.read(p) : ""; touched = false; st.style(ed.textDocument, Theme.dark, Theme.accent); ed.text = saved; st.style(ed.textDocument, Theme.dark, Theme.accent); ed.cursorPosition = 0; dirty = false; loading = false; fl.contentY = 0;
        Os.setSetting("last", p);
    }
    function create(text) { const p = st.create(st.folder, text ?? ""); if (!p) return; st.filter = ""; sf.text = ""; open(p); ed.forceActiveFocus(); ed.cursorPosition = ed.length; }
    function trash(p) { const i = st.notes.findIndex(n => n.path === p), nx = st.notes[i + 1] ?? st.notes[i - 1]; if (p === path) { saver.stop(); dirty = false; path = ""; loading = true; ed.text = ""; loading = false; } st.remove(p); if (!path && nx) open(nx.path); }
    // ── daily note, links between notes, templates ──
    readonly property string todayT: Qt.formatDate(new Date(), "d MMMM yyyy")
    function daily() {
        const t = Qt.formatDate(new Date(), "d MMMM yyyy"), p = st.find(t);
        sf.text = "";
        if (p) return open(p);
        if (!st.folders.some(f => f.name === "Daily")) st.addFolder("Daily");
        st.folder = "Daily"; create("# " + t + "\n\n- [ ] ");
    }
    function follow(t) { const p = st.find(t); if (p) return open(p); create("# " + t + "\n\n"); }
    // a picture or drawing always has a line for itself
    function putLine(t) { if (!t) return; const a = ed.getText(0, ed.length), p = ed.cursorPosition; let e = a.indexOf("\n", p); if (e < 0) e = a.length; const empty = a.slice(a.lastIndexOf("\n", p - 1) + 1, e) === ""; ed.insert(e, (empty && e > 0 ? "" : "\n") + t + "\n"); ed.cursorPosition = Math.min(ed.length, e + t.length + (empty && e > 0 ? 1 : 2)); }
    property int rev: 0
    property var drawing: null              // the one being edited: { file, at }
    function draw(pic) {
        if (drawing) endDraw();
        if (pic) { pad.load(st.drawing(pic.file)); drawing = { file: pic.file, at: pic.at }; return; }
        pad.load(""); const l = st.saveDrawing("", pad.svg()); if (!l) return;
        const before = ed.getText(0, ed.length); putLine(l); const at = ed.getText(0, ed.length).indexOf(l);
        const f = st.pictures(ed.textDocument).find(x => x.at === at); if (f) drawing = { file: f.file, at: f.at };
    }
    function endDraw() {
        const d = drawing; if (!d) return; drawing = null;
        if (!pad.strokes.length) { const p = st.pictures(ed.textDocument).find(x => x.at === d.at); if (p) ed.remove(p.at, Math.min(ed.length, p.to + 1)); }
        else { st.saveDrawing(d.file, pad.svg()); const p = ed.cursorPosition; st.style(ed.textDocument, Theme.dark, Theme.accent); }
        rev++; ed.forceActiveFocus();
    }
    function paste() { const l = st.addPicture(); l ? putLine(l) : ed.paste(); }
    function put(t) { ed.insert(ed.cursorPosition, t); ed.forceActiveFocus(); }
    readonly property var templates: [["Meeting", "# Meeting\n\n**Who:** \n**When:** " + todayT + "\n\n## Notes\n\n- \n\n## To do\n\n- [ ] "], ["To-Do List", "# To do\n\n- [ ] \n- [ ] \n- [ ] "], ["Journal", "# " + todayT + "\n\n## What happened\n\n\n## What was good\n\n\n## Tomorrow\n\n- [ ] "], ["Project", "# Project\n\n**Goal:** \n**Until:** \n\n## Steps\n\n- [ ] \n\n## Ideas\n\n- "], ["Recipe", "# Recipe\n\n**For:** 2\n\n## Ingredients\n\n- [ ] \n\n## Steps\n\n1. "]]
    function extras(b) {
        const t = note?.title ?? "", all = st.titles().filter(x => x !== t);
        menu.popupAt(b, [{ text: "Link to a Note", icon: "link", enabled: all.length > 0, sub: all.slice(0, 30).map(x => ({ text: x, action: () => put("[[" + x + "]]") })) }, { text: "Notes That Link Here", icon: "account_tree", enabled: !!t, action: () => { st.folder = ""; sf.text = "[[" + Sys.baseName(path).replace(/\.[^.]+$/, "") + "]]"; } }, { sep: true },
            { text: "Drawing", icon: "draw", shortcut: "⌃D", action: () => w.draw(null) }, { text: "Picture…", icon: "image", action: () => w.picker.show({ mode: "open", multi: true, title: "Insert Picture", dir: Sys.folder("pictures"), globs: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.bmp", "*.svg"], done: l => l.forEach(x => w.putLine(st.addPicture(x))) }) }, { text: "Table", icon: "table", action: () => put("\n| Name | Value |\n| --- | --- |\n|  |  |\n") }, { text: "Divider", icon: "horizontal_rule", action: () => put("\n---\n") }, { text: "Today’s Date", icon: "today", action: () => put(todayT) }, { text: "Time", icon: "schedule", action: () => put(Qt.formatTime(new Date(), "h:mm AP")) }]);
    }
    function fmt(kind) { sel(st.prefix(ed.textDocument, ed.selectionStart, ed.selectionEnd, kind)); }
    function wrap(m) { sel(st.wrap(ed.textDocument, ed.selectionStart, ed.selectionEnd, m)); }
    function sel(r) { ed.select(r[0], r[1]); ed.forceActiveFocus(); }
    Timer { id: saver; interval: 500; onTriggered: w.flush(false) }
    onClosing: { endDraw(); saver.stop(); if (path && ed.length === 0) { const p = path; path = ""; st.remove(p); } else flush(true); }
    onActiveChanged: if (!active && dirty) flush(false)
    Component.onCompleted: { st.sort = Os.setting("sort", "modified"); const l = Os.setting("last", ""); if (Sys.args[0] === "--new") create(Sys.args[1]); else open(l && Sys.exists(l) ? l : st.notes[0]?.path ?? ""); }
    Connections { target: Os; function onCommand(a) { if (a[0] === "--new") w.create(a[1]); } }
    Connections { target: Theme; function onDarkChanged() { st.style(ed.textDocument, Theme.dark, Theme.accent); } function onAccentChanged() { st.style(ed.textDocument, Theme.dark, Theme.accent); } }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.create() }
    Shortcut { sequence: "Ctrl+D"; onActivated: w.drawing ? w.endDraw() : w.draw(null) }
    Shortcut { sequence: "Escape"; enabled: !!w.drawing; onActivated: w.endDraw() }
    Shortcut { sequence: "Ctrl+Z"; enabled: !!w.drawing; onActivated: pad.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; enabled: !!w.drawing; onActivated: pad.redo() }
    Shortcut { sequence: "Ctrl+T"; onActivated: w.daily() }
    Shortcut { sequence: "Ctrl+F"; onActivated: sf.input.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+B"; onActivated: w.wrap("**") }
    Shortcut { sequence: "Ctrl+I"; onActivated: w.wrap("*") }
    Shortcut { sequence: "Ctrl+U"; onActivated: w.wrap("<u>") }
    Shortcut { sequence: "Ctrl+Shift+X"; onActivated: w.wrap("~~") }
    Shortcut { sequence: "Ctrl+Shift+L"; onActivated: w.fmt("check") }
    Shortcut { sequence: "Ctrl+Shift+B"; onActivated: w.fmt("bullet") }
    Shortcut { sequences: ["Ctrl+Backspace"]; enabled: list.activeFocus; onActivated: w.trash(w.path) }

    // folders
    Item {
        visible: w.folders; width: 190; height: parent.height
        ListView {
            id: fv
            x: 8; y: w.barH + 6; width: parent.width - 16; height: Math.min(contentHeight, parent.height - y - 40 - Math.min(tagc.implicitHeight, parent.height * 0.4)); clip: true; spacing: 1; boundsBehavior: Flickable.StopAtBounds
            model: [{ name: "", count: st.folders.reduce((a, f) => a + f.count, 0) }].concat(st.folders)
            delegate: SideRow {
                required property var modelData
                icon: modelData.name === "" ? "notes" : "folder"; text: modelData.name || "All Notes"; note: String(modelData.count); active: st.folder === modelData.name; tint: "#ff9f0a"; activeColor: Theme.dark ? "#b87a10" : "#e8a33a"
                onClicked: st.folder = modelData.name
                onRightClicked: if (modelData.name) w.menu.popup([{ text: "Rename…", icon: "edit", action: () => w.ask.show({ title: "Rename Folder", field: modelData.name, buttons: [{ text: "Cancel", cancel: true }, { text: "Rename", primary: true, action: n => { w.flush(false); const r = w.path.startsWith(st.root + "/" + modelData.name + "/"), k = Sys.baseName(w.path), f = st.renameFolder(modelData.name, n); if (r) w.path = st.root + "/" + f + "/" + k; } }] }) },
                    { text: "Move to Trash", icon: "delete", danger: true, action: () => w.ask.show({ title: `Move “${modelData.name}” to the Trash?`, text: modelData.count ? `Its ${modelData.count} notes go with it. You can restore them from the Trash.` : "", buttons: [{ text: "Cancel", cancel: true }, { text: "Move to Trash", danger: true, primary: true, action: () => { w.flush(false); if (w.path.startsWith(st.root + "/" + modelData.name + "/")) { w.path = ""; w.loading = true; ed.text = ""; w.loading = false; } st.removeFolder(modelData.name); if (!w.path) w.open(st.notes[0]?.path ?? ""); } }] }) }])
                DropArea { anchors.fill: parent; keys: ["note"]; enabled: modelData.name !== ""; onDropped: d => { const p = d.source.notePath; const n = st.move(p, modelData.name); if (p === w.path) w.path = n; } Rectangle { anchors.fill: parent; radius: 8; visible: parent.containsDrag; color: "transparent"; border.width: 2; border.color: "#ff9f0a" } }
            }
        }
        Column {
            id: tagc
            visible: st.tags.length > 0
            x: 8; y: fv.y + fv.height + 10; width: parent.width - 16; spacing: 6
            Txt { x: 8; text: "Tags"; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.text2; height: 18 }
            Flow { x: 6; width: parent.width - 12; spacing: 5
                Repeater { model: st.tags.slice(0, 24); Hover { id: tg; required property var modelData; readonly property bool on: sf.text === "#" + modelData.name; width: tt.implicitWidth + 16; height: 22; radius: 11; color: on ? "#ff9f0a" : Theme.fill; Txt { id: tt; anchors.centerIn: parent; text: "#" + tg.modelData.name; font.pixelSize: 12; color: tg.on ? "white" : Theme.text } onClicked: { st.folder = ""; sf.text = on ? "" : "#" + modelData.name; } } } }
        }
        SideRow { x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; width: 174; icon: "create_new_folder"; tint: Theme.text2; text: "New Folder"; onClicked: w.ask.show({ title: "New Folder", field: "", placeholder: "Name", buttons: [{ text: "Cancel", cancel: true }, { text: "Create", primary: true, action: n => { const f = st.addFolder(n); if (f) st.folder = f; } }] }) }
    }
    Rectangle { x: 190; visible: w.folders; width: 1; height: parent.height; color: Theme.separator }
    // list
    Item {
        x: w.folders ? 190 : 0; width: w.listW; height: parent.height
        Row { x: w.folders ? 10 : 84; y: 10; spacing: 2; IconBtn { icon: "side_navigation"; tip: "Folders"; onClicked: { w.wantFolders = !w.wantFolders; Os.setSetting("folders", w.wantFolders); } } }
        Row { anchors.right: parent.right; anchors.rightMargin: 8; y: 10; spacing: 2
            IconBtn { id: so; icon: "sort"; tip: "Sort"; onClicked: w.menu.popupAt(so, [["modified", "Date Edited"], ["title", "Title"]].map(x => ({ text: x[1], checked: st.sort === x[0], action: () => { st.sort = x[0]; Os.setSetting("sort", x[0]); } }))) }
            IconBtn { icon: "today"; tip: "Today’s note  ⌃T"; onClicked: w.daily() }
            IconBtn { id: nn; icon: "edit_square"; tip: "New note  (right-click: templates)"; ink: "#ff9f0a"; onClicked: w.create(); onRightClicked: w.menu.popupAt(nn, [{ text: "Empty Note", action: () => w.create() }, { sep: true }].concat(w.templates.map(t => ({ text: t[0], action: () => w.create(t[1]) })))) } }
        Field { id: sf; x: 10; y: w.barH; width: parent.width - 20; icon: "search"; placeholder: "Search notes"; clearable: true; onTextChanged: { w.flush(false); st.filter = text; } onEscaped: ed.forceActiveFocus(); input.Keys.onDownPressed: list.forceActiveFocus() }
        ListView {
            id: list
            x: 8; y: w.barH + 38; width: parent.width - 16; height: parent.height - y; clip: true; spacing: 2; bottomMargin: 8; boundsBehavior: Flickable.StopAtBounds
            model: st.notes
            currentIndex: st.notes.findIndex(n => n.path === w.path)
            Keys.onUpPressed: if (currentIndex > 0) w.open(st.notes[currentIndex - 1].path)
            Keys.onDownPressed: if (currentIndex < count - 1) w.open(st.notes[currentIndex + 1].path)
            Keys.onDeletePressed: w.trash(w.path)
            Keys.onReturnPressed: ed.forceActiveFocus()
            delegate: Hover {
                id: n
                required property var modelData
                property string notePath: modelData.path
                width: list.width; height: 62; radius: 10
                active: modelData.path === w.path; activeColor: Theme.dark ? Qt.rgba(1, 0.62, 0.04, 0.34) : Qt.rgba(1, 0.75, 0.2, 0.50)
                Txt { x: 12; y: 8; width: parent.width - 24 - (pin.visible ? 18 : 0); text: n.modelData.title; font.weight: Font.DemiBold; height: 18 }
                Sym { id: pin; visible: n.modelData.pinned; x: parent.width - 26; y: 9; size: 14; fill: 1; text: "keep"; color: "#ff9f0a" }
                Txt { x: 12; y: 26; width: parent.width - 24; height: 16; font.pixelSize: 12; color: Theme.text2; readonly property bool today: Qt.formatDate(n.modelData.time, "yyyyMMdd") === Qt.formatDate(new Date(), "yyyyMMdd"); text: (today ? Qt.formatTime(n.modelData.time, "h:mm AP") : Qt.formatDate(n.modelData.time, "d MMM")) + "  " + (n.modelData.preview || "No additional text") }
                Txt { x: 12; y: 42; width: parent.width - 24; height: 14; font.pixelSize: 11; color: Theme.text3; text: (st.folder === "" ? n.modelData.folder || "Notes" : "") + (n.modelData.total ? `${st.folder === "" ? "  ·  " : ""}${n.modelData.done} of ${n.modelData.total} done` : "") }
                onClicked: { w.open(modelData.path); list.forceActiveFocus(); }
                onRightClicked: w.menu.popup([{ text: modelData.pinned ? "Unpin" : "Pin", icon: "keep", action: () => st.pin(modelData.path, !modelData.pinned) }, { text: "Move To", icon: "drive_file_move", sub: st.folders.map(f => ({ text: f.name, checked: f.name === modelData.folder, action: () => { const c = modelData.path === w.path, r = st.move(modelData.path, f.name); if (c) w.path = r; } })) }, { text: "Duplicate", icon: "content_copy", action: () => st.duplicate(modelData.path) }, { text: "Export…", icon: "ios_share", action: () => w.exp(modelData) }, { text: "Show in Files", icon: "folder", action: () => Sys.reveal(modelData.path) }, { sep: true }, { text: "Move to Trash", icon: "delete", danger: true, action: () => w.trash(modelData.path) }])
                Drag.active: dh.active; Drag.keys: ["note"]; Drag.source: n; Drag.hotSpot.x: 20; Drag.hotSpot.y: 20
                z: dh.active ? 5 : 0; opacity: dh.active ? 0.8 : 1
                DragHandler { id: dh; xAxis.enabled: true; onActiveChanged: if (!active) { n.Drag.drop(); n.x = 0; list.forceLayout(); } }
            }
        }
        ScrollBar { flick: list }
        Txt { anchors.centerIn: parent; visible: st.notes.length === 0; text: st.filter ? "No matching notes" : "No notes yet"; color: Theme.text3 }
    }
    function exp(n) { w.flush(false); picker.show({ mode: "save", title: "Export Note", name: Sys.baseName(n.path), done: l => st.exportNote(n.path, l[0]) }); }
    // editor
    Item {
        x: w.side + 1; width: parent.width - x; height: parent.height
        readonly property int room: width - 130        // buttons that don't fit are in the Style menu too
        id: pane
        Row {
            x: 12; y: 10; spacing: 2; enabled: w.path !== ""; opacity: enabled ? 1 : 0.4
            IconBtn { id: aa; icon: "match_case"; tip: "Style"; onClicked: w.menu.popupAt(aa, [{ text: "Title", action: () => w.fmt("h1") }, { text: "Heading", action: () => w.fmt("h2") }, { text: "Subheading", action: () => w.fmt("h3") }, { text: "Quote", action: () => w.fmt("quote") }, { sep: true }, { text: "Strikethrough", shortcut: "⇧⌃X", action: () => w.wrap("~~") }, { text: "Code", action: () => w.wrap("`") }].concat(pane.room > 290 ? [] : [{ sep: true }, { text: "Bold", shortcut: "⌃B", action: () => w.wrap("**") }, { text: "Italic", shortcut: "⌃I", action: () => w.wrap("*") }, { text: "Underline", shortcut: "⌃U", action: () => w.wrap("<u>") }, { text: "Bulleted List", action: () => w.fmt("bullet") }, { text: "Numbered List", action: () => w.fmt("number") }])) }
            IconBtn { visible: pane.room > 160; icon: "format_bold"; tip: "Bold"; onClicked: w.wrap("**") }
            IconBtn { visible: pane.room > 192; icon: "format_italic"; tip: "Italic"; onClicked: w.wrap("*") }
            IconBtn { visible: pane.room > 224; icon: "format_underlined"; tip: "Underline"; onClicked: w.wrap("<u>") }
            IconBtn { icon: "checklist"; tip: "Checklist"; onClicked: w.fmt("check") }
            IconBtn { visible: pane.room > 256; icon: "format_list_bulleted"; tip: "Bullets"; onClicked: w.fmt("bullet") }
            IconBtn { visible: pane.room > 290; icon: "format_list_numbered"; tip: "Numbers"; onClicked: w.fmt("number") }
            IconBtn { icon: "draw"; tip: "Draw  ⌃D"; active: !!w.drawing; onClicked: w.drawing ? w.endDraw() : w.draw(null) }
            IconBtn { id: xb; icon: "add_circle"; tip: "Insert"; onClicked: w.extras(xb) }
        }
        Row { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 2; enabled: w.path !== ""; opacity: enabled ? 1 : 0.4
            IconBtn { icon: "keep"; fill: w.note && w.note.pinned ? 1 : 0; ink: w.note && w.note.pinned ? "#ff9f0a" : Theme.text; tip: "Pin"; onClicked: st.pin(w.path, !w.note.pinned) }
            IconBtn { icon: "ios_share"; tip: "Export"; onClicked: w.exp(w.note ?? { path: w.path }) }
            IconBtn { icon: "delete"; tip: "Move to Trash"; onClicked: w.trash(w.path) } }
        Txt { visible: !!w.note; y: w.barH; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Theme.text3; text: w.note ? Qt.formatDateTime(w.note.time, "d MMMM yyyy 'at' h:mm AP") + "   ·   " + words + (words === 1 ? " word" : " words") : ""; readonly property int words: { ed.length; return ed.getText(0, ed.length).split(/[^A-Za-z0-9\u00c0-\uffff'’]+/).filter(x => x).length; } }
        Flickable {
            id: fl
            y: w.barH + 18; width: parent.width; height: parent.height - y; visible: w.path !== ""
            clip: true; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds
            contentHeight: Math.max(height, ed.height + 80, w.drawing ? pad.y + pad.height + 80 : 0)
            DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { for (const u of d.urls) { const l = st.addPicture(Sys.local(u.toString())); if (l) w.putLine(l); } d.accept(Qt.CopyAction); } }
            TapHandler { onTapped: { ed.forceActiveFocus(); if (point.position.y > ed.height) ed.cursorPosition = ed.length; } }
            TextEdit {
                id: ed
                x: Math.max(28, (fl.width - 720) / 2); width: fl.width - 2 * x
                topPadding: 8; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; selectByMouse: true; persistentSelection: true
                font.family: Theme.font; font.pixelSize: 15; color: Theme.text; selectionColor: Theme.dark ? "#7a5410" : "#ffd98a"; selectedTextColor: Theme.text; renderType: Text.NativeRendering
                cursorDelegate: Rectangle { width: 2; radius: 1; color: "#ff9f0a"; visible: ed.activeFocus && !w.drawing && height < 60; SequentialAnimation on opacity { running: ed.activeFocus; loops: Animation.Infinite; PauseAnimation { duration: 530 } PropertyAction { value: 0 } PauseAnimation { duration: 470 } PropertyAction { value: 1 } } }
                onTextChanged: if (!w.loading) { w.dirty = ed.getText(0, ed.length) !== w.saved; if (w.dirty) { w.touched = true; saver.restart(); } }
                onCursorRectangleChanged: if (activeFocus) { const y = cursorRectangle.y; if (y < fl.contentY) fl.contentY = Math.max(0, y - 20); else if (y + cursorRectangle.height > fl.contentY + fl.height - 20) fl.contentY = y + cursorRectangle.height - fl.height + 50; }
                Keys.onReturnPressed: { if (selectionStart !== selectionEnd) remove(selectionStart, selectionEnd); cursorPosition = st.newline(textDocument, cursorPosition); }
                // a picture is one thing: deleting any part of it takes all of it
                Keys.onPressed: e => {
                    if (e.matches(StandardKey.Paste)) { w.paste(); e.accepted = true; return; }
                    if (selectionStart !== selectionEnd || e.key !== Qt.Key_Backspace && e.key !== Qt.Key_Delete) return;
                    const c = cursorPosition, bk = e.key === Qt.Key_Backspace, p = st.pictures(textDocument).find(x => bk ? c > x.at && c <= x.to + 1 : c >= x.at && c < x.to);
                    if (p) { remove(p.at, Math.min(length, p.to + (bk && c === p.to + 1 ? 0 : 1))); e.accepted = true; }
                }
                Keys.onTabPressed: insert(cursorPosition, "    ")
                HoverHandler { cursorShape: Qt.IBeamCursor }
                Repeater {
                    model: { ed.text; ed.width; ed.contentHeight; w.rev; return st.pictures(ed.textDocument); }
                    Item {
                        id: pv
                        required property var modelData
                        readonly property rect r: { ed.contentHeight; ed.width; return ed.positionToRectangle(modelData.at); }
                        x: 0; y: r.y + 6; width: Math.min(ed.width, modelData.w); height: modelData.h * width / modelData.w
                        visible: !(w.drawing && w.drawing.at === modelData.at)
                        Rectangle { visible: pv.modelData.draw; anchors.fill: parent; radius: 12; color: pm.containsMouse ? Theme.fill : "transparent" }
                        DrawPad { visible: pv.modelData.draw; width: parent.width; Component.onCompleted: if (pv.modelData.draw) load(st.drawing(pv.modelData.file)) }
                        Image { visible: !pv.modelData.draw; anchors.fill: parent; source: pv.modelData.draw ? "" : Sys.url(pv.modelData.file); sourceSize: Qt.size(1360, 1360); fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignLeft; asynchronous: true; mipmap: true }
                        MouseArea {
                            id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => { if (m.button === Qt.RightButton) w.menu.popup([pv.modelData.draw ? { text: "Edit Drawing", icon: "draw", action: () => w.draw(pv.modelData) } : { text: "Open in Preview", icon: "visibility", action: () => Qt.openUrlExternally(Sys.url(pv.modelData.file)) }, { text: "Show in Files", icon: "folder_open", action: () => Sys.reveal(pv.modelData.file) }, { sep: true }, { text: "Remove", icon: "delete", danger: true, action: () => ed.remove(pv.modelData.at, Math.min(ed.length, pv.modelData.to + 1)) }]); else if (pv.modelData.draw) w.draw(pv.modelData); }
                            onDoubleClicked: if (!pv.modelData.draw) Qt.openUrlExternally(Sys.url(pv.modelData.file))
                        }
                    }
                }
                DrawPad {
                    id: pad
                    editing: true; visible: !!w.drawing
                    readonly property rect r: { ed.contentHeight; ed.width; return ed.positionToRectangle(w.drawing ? w.drawing.at : 0); }
                    y: r.y + 6; width: Math.min(ed.width, 680); z: 5
                }
                Rectangle {                  // the pens, right under it
                    visible: pad.visible; z: 6; x: (pad.width - width) / 2; y: pad.y + pad.height + 8
                    width: pens.width + 20; height: 44; radius: 22; color: Theme.popup; border.width: 1; border.color: Theme.separator
                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.ArrowCursor }
                    Row {
                        id: pens
                        anchors.centerIn: parent; spacing: 2
                        Repeater { model: [["pen", "stylus", "Pen"], ["marker", "ink_highlighter", "Highlighter"], ["eraser", "ink_eraser", "Eraser"]]; IconBtn { required property var modelData; anchors.verticalCenter: parent.verticalCenter; icon: modelData[1]; tip: modelData[2]; active: pad.tool === modelData[0]; onClicked: pad.tool = modelData[0] } }
                        Item { width: 6; height: 1 }
                        Repeater { model: ["", "#ff3b30", "#ff9f0a", "#ffd60a", "#34c759", "#0a84ff", "#bf5af2"]
                            Item { id: pc; required property string modelData; width: 26; height: 44; Rectangle { anchors.centerIn: parent; width: pad.col === pc.modelData ? 24 : 18; height: width; radius: width / 2; color: pad.ink(pc.modelData); border.width: pad.col === pc.modelData ? 3 : 0; border.color: Theme.fill } TapHandler { onTapped: { pad.col = pc.modelData; if (pad.tool === "eraser") pad.tool = "pen"; } } } }
                        Item { width: 6; height: 1 }
                        Repeater { model: [2, 3.5, 6]; Item { id: pw; required property real modelData; width: 24; height: 44; Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: pad.thick === pw.modelData ? Theme.fill : "transparent" } Rectangle { anchors.centerIn: parent; width: pw.modelData * 2; height: width; radius: width / 2; color: Theme.text } TapHandler { onTapped: pad.thick = pw.modelData } } }
                        Item { width: 6; height: 1 }
                        IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "undo"; tip: "Undo"; enabled: pad.past.length > 0; onClicked: pad.undo() }
                        IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "redo"; tip: "Redo"; enabled: pad.undone.length > 0; onClicked: pad.redo() }
                        Btn { anchors.verticalCenter: parent.verticalCenter; text: "Done"; primary: true; implicitWidth: 58; onClicked: w.endDraw() }
                    }
                }
                Repeater {
                    model: { ed.text; ed.width; ed.contentHeight; return st.checks(ed.textDocument); }
                    Rectangle {
                        required property var modelData
                        readonly property rect r: { ed.contentHeight; ed.width; return ed.positionToRectangle(modelData.to); }
                        x: r.x - 25; y: r.y + (r.height - 18) / 2; width: 18; height: 18; radius: 9
                        color: modelData.on ? "#ff9f0a" : "transparent"; border.width: 1.5; border.color: modelData.on ? "#ff9f0a" : Theme.text3
                        Sym { visible: parent.modelData.on; anchors.centerIn: parent; text: "check"; size: 14; weight: 700; color: "white" }
                    }
                }
                TapHandler { onTapped: p => { const i = ed.positionAt(point.position.x, point.position.y); if (st.toggleCheck(ed.textDocument, i)) return; { const a_ = ed.getText(0, ed.length), o = a_.lastIndexOf("[[", i), e_ = a_.indexOf("]]", o); if (point.modifiers & Qt.ControlModifier && o >= 0 && e_ >= i && !a_.slice(o, e_).includes("\n")) return w.follow(a_.slice(o + 2, e_)); } if (point.modifiers & Qt.ControlModifier) { const t = ed.getText(0, ed.length), a = t.lastIndexOf("\n", i - 1) + 1, l = t.slice(a, (t.indexOf("\n", i) + t.length + 1) % (t.length + 1)); for (const m of l.matchAll(/\]\(([^)]+)\)|(https?:\/\/[^\s)>]+)/g)) if (i - a >= m.index - 60 && i - a <= m.index + m[0].length) { Os.open(m[1] ?? m[2]); break; } } } }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: { const s = ed.selectedText !== ""; w.menu.popup([{ text: "Undo", enabled: ed.canUndo, action: () => ed.undo() }, { text: "Redo", enabled: ed.canRedo, action: () => ed.redo() }, { sep: true }, { text: "Cut", enabled: s, action: () => ed.cut() }, { text: "Copy", enabled: s, action: () => ed.copy() }, { text: "Paste", action: () => ed.paste() }, { text: "Select All", action: () => ed.selectAll() }]); } }
            }
        }
        ScrollBar { flick: fl }
        Column { anchors.centerIn: parent; visible: w.path === ""; spacing: 10; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "sticky_note_2"; size: 54; color: Theme.text3 } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "New Note"; primary: true; onClicked: w.create() } }
    }
}
