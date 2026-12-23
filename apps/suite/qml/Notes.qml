import QtQuick
import Kit
Frame {
    id: w
    width: 1000; height: 640; minimumWidth: 720
    title: "Notes"
    readonly property real listW: 270
    property bool folders: Os.setting("folders", true)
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
        const old = path, txt = ed.getText(0, ed.length);
        saver.stop();
        if (old && txt.trim() === "" && Sys.exists(old)) { dirty = false; path = ""; st.remove(old); }      // empty notes don't pile up
        else if (old) flush(true);
        loading = true; path = p; saved = p ? st.read(p) : ""; touched = false; ed.text = saved; st.style(ed.textDocument, Theme.dark, Theme.accent); ed.cursorPosition = 0; dirty = false; loading = false; fl.contentY = 0;
        Os.setSetting("last", p);
    }
    function create(text) { const p = st.create(st.folder, text ?? ""); if (!p) return; st.filter = ""; sf.text = ""; open(p); ed.forceActiveFocus(); ed.cursorPosition = ed.length; }
    function trash(p) { const i = st.notes.findIndex(n => n.path === p), nx = st.notes[i + 1] ?? st.notes[i - 1]; if (p === path) { saver.stop(); dirty = false; path = ""; loading = true; ed.text = ""; loading = false; } st.remove(p); if (!path && nx) open(nx.path); }
    function fmt(kind) { sel(st.prefix(ed.textDocument, ed.selectionStart, ed.selectionEnd, kind)); }
    function wrap(m) { sel(st.wrap(ed.textDocument, ed.selectionStart, ed.selectionEnd, m)); }
    function sel(r) { ed.select(r[0], r[1]); ed.forceActiveFocus(); }
    Timer { id: saver; interval: 500; onTriggered: w.flush(false) }
    onClosing: { saver.stop(); if (path && ed.length === 0) { const p = path; path = ""; st.remove(p); } else flush(true); }
    onActiveChanged: if (!active && dirty) flush(false)
    Component.onCompleted: { st.sort = Os.setting("sort", "modified"); const l = Os.setting("last", ""); if (Sys.args[0] === "--new") create(); else open(l && Sys.exists(l) ? l : st.notes[0]?.path ?? ""); }
    Connections { target: Os; function onCommand(a) { if (a[0] === "--new") w.create(); } }
    Connections { target: Theme; function onDarkChanged() { st.style(ed.textDocument, Theme.dark, Theme.accent); } function onAccentChanged() { st.style(ed.textDocument, Theme.dark, Theme.accent); } }
    Shortcut { sequence: "Ctrl+N"; onActivated: w.create() }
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
            x: 8; y: w.barH + 6; width: parent.width - 16; height: parent.height - y - 40; clip: true; spacing: 1; boundsBehavior: Flickable.StopAtBounds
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
        SideRow { x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; width: 174; icon: "create_new_folder"; tint: Theme.text2; text: "New Folder"; onClicked: w.ask.show({ title: "New Folder", field: "", placeholder: "Name", buttons: [{ text: "Cancel", cancel: true }, { text: "Create", primary: true, action: n => { const f = st.addFolder(n); if (f) st.folder = f; } }] }) }
    }
    Rectangle { x: 190; visible: w.folders; width: 1; height: parent.height; color: Theme.separator }
    // list
    Item {
        x: w.folders ? 190 : 0; width: w.listW; height: parent.height
        Row { x: w.folders ? 10 : 84; y: 10; spacing: 2; IconBtn { icon: "side_navigation"; tip: "Folders"; onClicked: { w.folders = !w.folders; Os.setSetting("folders", w.folders); } } }
        Row { anchors.right: parent.right; anchors.rightMargin: 8; y: 10; spacing: 2
            IconBtn { id: so; icon: "sort"; tip: "Sort"; onClicked: w.menu.popupAt(so, [["modified", "Date Edited"], ["title", "Title"]].map(x => ({ text: x[1], checked: st.sort === x[0], action: () => { st.sort = x[0]; Os.setSetting("sort", x[0]); } }))) }
            IconBtn { icon: "edit_square"; tip: "New note"; ink: "#ff9f0a"; onClicked: w.create() } }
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
        Row {
            x: 12; y: 10; spacing: 2; enabled: w.path !== ""; opacity: enabled ? 1 : 0.4
            IconBtn { id: aa; icon: "match_case"; tip: "Style"; onClicked: w.menu.popupAt(aa, [{ text: "Title", action: () => w.fmt("h1") }, { text: "Heading", action: () => w.fmt("h2") }, { text: "Subheading", action: () => w.fmt("h3") }, { text: "Quote", action: () => w.fmt("quote") }, { sep: true }, { text: "Strikethrough", shortcut: "⇧⌃X", action: () => w.wrap("~~") }, { text: "Code", action: () => w.wrap("`") }]) }
            IconBtn { icon: "format_bold"; tip: "Bold"; onClicked: w.wrap("**") }
            IconBtn { icon: "format_italic"; tip: "Italic"; onClicked: w.wrap("*") }
            IconBtn { icon: "format_underlined"; tip: "Underline"; onClicked: w.wrap("<u>") }
            IconBtn { icon: "checklist"; tip: "Checklist"; onClicked: w.fmt("check") }
            IconBtn { icon: "format_list_bulleted"; tip: "Bullets"; onClicked: w.fmt("bullet") }
            IconBtn { icon: "format_list_numbered"; tip: "Numbers"; onClicked: w.fmt("number") }
        }
        Row { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 2; enabled: w.path !== ""; opacity: enabled ? 1 : 0.4
            IconBtn { icon: "keep"; fill: w.note && w.note.pinned ? 1 : 0; ink: w.note && w.note.pinned ? "#ff9f0a" : Theme.text; tip: "Pin"; onClicked: st.pin(w.path, !w.note.pinned) }
            IconBtn { icon: "ios_share"; tip: "Export"; onClicked: w.exp(w.note ?? { path: w.path }) }
            IconBtn { icon: "delete"; tip: "Move to Trash"; onClicked: w.trash(w.path) } }
        Txt { visible: !!w.note; y: w.barH; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Theme.text3; text: w.note ? Qt.formatDateTime(w.note.time, "d MMMM yyyy 'at' h:mm AP") : "" }
        Flickable {
            id: fl
            y: w.barH + 18; width: parent.width; height: parent.height - y; visible: w.path !== ""
            clip: true; acceptedButtons: Qt.NoButton; boundsBehavior: Flickable.StopAtBounds
            contentHeight: Math.max(height, ed.height + 80)
            TapHandler { onTapped: { ed.forceActiveFocus(); if (point.position.y > ed.height) ed.cursorPosition = ed.length; } }
            TextEdit {
                id: ed
                x: Math.max(28, (fl.width - 720) / 2); width: fl.width - 2 * x
                topPadding: 8; textFormat: TextEdit.PlainText; wrapMode: TextEdit.Wrap; selectByMouse: true; persistentSelection: true
                font.family: Theme.font; font.pixelSize: 15; color: Theme.text; selectionColor: Theme.dark ? "#7a5410" : "#ffd98a"; selectedTextColor: Theme.text; renderType: Text.NativeRendering
                cursorDelegate: Rectangle { width: 2; radius: 1; color: "#ff9f0a"; visible: ed.activeFocus; SequentialAnimation on opacity { running: ed.activeFocus; loops: Animation.Infinite; PauseAnimation { duration: 530 } PropertyAction { value: 0 } PauseAnimation { duration: 470 } PropertyAction { value: 1 } } }
                onTextChanged: if (!w.loading) { w.dirty = ed.getText(0, ed.length) !== w.saved; if (w.dirty) { w.touched = true; saver.restart(); } }
                onCursorRectangleChanged: if (activeFocus) { const y = cursorRectangle.y; if (y < fl.contentY) fl.contentY = Math.max(0, y - 20); else if (y + cursorRectangle.height > fl.contentY + fl.height - 20) fl.contentY = y + cursorRectangle.height - fl.height + 50; }
                Keys.onReturnPressed: { if (selectionStart !== selectionEnd) remove(selectionStart, selectionEnd); cursorPosition = st.newline(textDocument, cursorPosition); }
                Keys.onTabPressed: insert(cursorPosition, "    ")
                HoverHandler { cursorShape: Qt.IBeamCursor }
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
                TapHandler { onTapped: p => { const i = ed.positionAt(point.position.x, point.position.y); if (st.toggleCheck(ed.textDocument, i)) return; if (point.modifiers & Qt.ControlModifier) { const t = ed.getText(0, ed.length), a = t.lastIndexOf("\n", i - 1) + 1, l = t.slice(a, (t.indexOf("\n", i) + t.length + 1) % (t.length + 1)); for (const m of l.matchAll(/\]\(([^)]+)\)|(https?:\/\/[^\s)>]+)/g)) if (i - a >= m.index - 60 && i - a <= m.index + m[0].length) { Os.open(m[1] ?? m[2]); break; } } } }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: { const s = ed.selectedText !== ""; w.menu.popup([{ text: "Undo", enabled: ed.canUndo, action: () => ed.undo() }, { text: "Redo", enabled: ed.canRedo, action: () => ed.redo() }, { sep: true }, { text: "Cut", enabled: s, action: () => ed.cut() }, { text: "Copy", enabled: s, action: () => ed.copy() }, { text: "Paste", action: () => ed.paste() }, { text: "Select All", action: () => ed.selectAll() }]); } }
            }
        }
        ScrollBar { flick: fl }
        Column { anchors.centerIn: parent; visible: w.path === ""; spacing: 10; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "sticky_note_2"; size: 54; color: Theme.text3 } Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "New Note"; primary: true; onClicked: w.create() } }
    }
}
