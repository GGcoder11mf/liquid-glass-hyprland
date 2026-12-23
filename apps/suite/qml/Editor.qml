import QtQuick
import Kit
Frame {
    id: w
    width: 940; height: 640
    minimumWidth: 520
    title: (tab ? tab.file.name + (tab.file.modified ? " — Edited" : "") : "Text Editor")
    property bool wrap: Os.setting("wrap", true)
    property bool numbers: Os.setting("numbers", true)
    property int fontPx: Os.setting("fontPx", 14)
    property string font: Os.setting("font", Theme.mono)
    property var recent: Os.setting("recent", [])
    property int current: 0
    property int rev: 0
    property bool finding: false
    property bool replacing: false
    property bool leaving: false
    readonly property var tab: { rev; return tabs.count > current ? tabs.itemAt(current) : null; }
    onWrapChanged: Os.setSetting("wrap", wrap)
    onNumbersChanged: Os.setSetting("numbers", numbers)
    onFontPxChanged: Os.setSetting("fontPx", fontPx)
    onFontChanged: Os.setSetting("font", font)
    function bump() { rev++; }
    function zoom(d) { fontPx = d === 0 ? 14 : Math.max(8, Math.min(48, fontPx + d)); }
    ListModel { id: model }
    readonly property var names: { rev; const r = []; for (let i = 0; i < tabs.count; i++) { const f = tabs.itemAt(i)?.file; if (f) r.push({ name: f.name, modified: f.modified, tip: f.path.replace(Os.home, "~") }); } return r; }

    function newTab() { model.append({}); current = model.count - 1; rev++; Qt.callLater(() => { if (tab) tab.edit.forceActiveFocus(); }); return tabs.itemAt(model.count - 1); }
    function remember(p) { const r = recent.filter(x => x !== p); r.unshift(p); recent = r.slice(0, 15); Os.setSetting("recent", recent); }
    function openPath(p) {
        p = Sys.local(p);
        for (let i = 0; i < tabs.count; i++) if (tabs.itemAt(i).file.path === p) { current = i; return; }
        const reuse = tab && tab.blank && !tab.file.modified;
        const t = reuse ? tab : newTab();
        const e = t.file.load(p);
        if (e) { if (!reuse) drop(model.count - 1); ask.show({ title: `Couldn’t open “${Sys.baseName(p)}”`, text: e, buttons: [{ text: "OK", primary: true, cancel: true }] }); return; }
        t.preview = false; t.edit.cursorPosition = 0; t.upd(); remember(p); bump();
        t.edit.forceActiveFocus();
    }
    function openDialog() { picker.show({ mode: "open", multi: true, dir: tab && tab.file.path ? Sys.dirName(tab.file.path) : undefined, done: l => l.forEach(openPath) }); }
    function save(then) { const t = tab; if (!t) return; if (!t.file.path) return saveAs(then); handle(t, t.file.save(), t.file.path, then); }
    function saveAs(then) {
        const t = tab, f = t.file;
        const first = t.edit.text.split("\n").find(l => l.trim())?.trim().replace(/[\/\\:*?"<>|#]/g, "").trim().slice(0, 40);
        picker.show({ mode: "save", title: "Save As", dir: f.path ? Sys.dirName(f.path) : undefined, name: f.path ? f.name : (first || "Untitled") + (f.syntax === "Markdown" ? ".md" : ".txt"), done: l => handle(t, f.save(l[0], true), l[0], then) });
    }
    function handle(t, r, path, then) {
        if (r === "") { remember(t.file.path); bump(); if (then) then(); return; }
        if (r === "changed") return ask.show({ title: "The file has changed on disk", text: `Another program changed “${t.file.name}” after you opened it. Saving replaces those changes.`, buttons: [{ text: "Cancel", cancel: true }, { text: "Load from Disk", action: () => reload(t) }, { text: "Save Anyway", primary: true, danger: true, action: () => handle(t, t.file.save("", true), path, then) }] });
        if (r === "encoding") return ask.show({ title: `Some characters don’t exist in ${t.file.encoding}`, text: "Save the file as UTF-8 instead? Nothing is lost that way.", buttons: [{ text: "Cancel", cancel: true }, { text: "Save as UTF-8", primary: true, action: () => { t.file.encoding = "UTF-8"; handle(t, t.file.save(path, true), path, then); } }] });
        ask.show({ title: "The file couldn’t be saved", text: r + "\nYour text is kept, also if you close the editor.", buttons: [{ text: "OK", cancel: true }, { text: "Save As…", primary: true, action: () => { saveAs(then); } }] });
    }
    function reload(t) { const p = t.edit.cursorPosition; t.file.load(t.file.path); t.edit.cursorPosition = Math.min(p, t.edit.length); bump(); }
    function drop(i) { model.remove(i); if (current >= model.count) current = Math.max(0, model.count - 1); else if (i < current) current--; rev++; }
    function closeTab(i, then) {
        const t = tabs.itemAt(i); if (!t) return;
        const done = () => { t.file.forget(); drop(i); if (model.count === 0 && !leaving) { if (then) then(); else { leaving = true; w.close(); } return; } if (then) then(); };
        if (!t.file.modified || (t.file.path === "" && t.edit.length === 0)) return done();
        current = i;
        ask.show({ title: `Save changes to “${t.file.name}”?`, text: "Your changes will be lost if you don’t save them.", buttons: [{ text: "Don’t Save", danger: true, action: done }, { text: "Cancel", cancel: true, action: () => leaving = false }, { text: "Save", primary: true, action: () => save(done) }] });
    }
    function closeAll() { leaving = true; const n = () => { if (model.count === 0) { w.close(); return; } closeTab(model.count - 1, n); }; n(); }
    onClosing: e => {
        if (model.count === 0) return;
        let any = false; for (let i = 0; i < tabs.count; i++) { const t = tabs.itemAt(i); if (t.file.modified && !(t.file.path === "" && t.edit.length === 0)) any = true; }
        if (any) { e.accepted = false; closeAll(); }
    }
    onActiveChanged: if (active && tab && tab.file.path && tab.file.changedOnDisk() && !ask.open) { const t = tab; if (!t.file.modified && Sys.exists(t.file.path)) reload(t); }
    Component.onCompleted: {
        for (const id of tfi.recoverable()) { const t = newTab(); if (!t.file.restore(id)) drop(model.count - 1); else t.upd(); }
        const a = Sys.args.filter(x => !x.startsWith("-"));
        a.forEach(openArg);
        if (model.count === 0) newTab();
    }
    TextFile { id: tfi }
    function openArg(p) { if (Sys.exists(Sys.local(p))) openPath(p); else { const t = newTab(); ask.show({ title: "New file?", text: `“${Sys.baseName(p)}” doesn’t exist yet.`, buttons: [{ text: "Cancel", cancel: true }, { text: "Create", primary: true, action: () => { handle(t, t.file.save(Sys.local(p), true), p); } }] }); } }
    Connections { target: Os; function onCommand(args) { const a = args.filter(x => !x.startsWith("-")); if (a.length) a.forEach(w.openArg); } }

    // ── find ──
    property bool fCase: false
    property bool fWord: false
    property bool fRe: false
    property var hit: ({})
    function openFind(rep) { finding = true; replacing = rep; const s = tab.edit.selectedText; if (s && !s.includes("\u2029") && s.length < 200) ff.text = s; ff.input.forceActiveFocus(); ff.input.selectAll(); look(0); }
    function closeFind() { if (finding) { finding = false; tab.edit.forceActiveFocus(); } }
    function look(dir) {
        if (!tab || !finding) return;
        const e = tab.edit, r = tab.file.find(ff.text, dir > 0 ? e.selectionEnd : e.selectionStart, dir < 0, fCase, fWord, fRe);
        hit = r;
        if (r.start !== undefined) { e.select(r.start, r.end); tab.follow(); }
    }
    function replaceOne() { const e = tab.edit, n = tab.file.replaceAt(e.selectionStart, e.selectionEnd, ff.text, rf.text, fCase, fWord, fRe); if (n >= 0) e.cursorPosition = n; look(1); }
    function replaceAll() { const n = tab.file.replaceAll(ff.text, rf.text, fCase, fWord, fRe); hit = { count: 0, done: n }; }

    function goto_() { ask.show({ title: "Go to Line", field: String(tab.pos.line), buttons: [{ text: "Cancel", cancel: true }, { text: "Go", primary: true, action: v => { const n = parseInt(v); if (n > 0) tab.goLine(n); } }] }); }
    function op(o) { tab.sel(tab.file.lineOp(tab.edit.selectionStart, tab.edit.selectionEnd, o)); }
    function pdf() { picker.show({ mode: "save", title: "Export as PDF", name: tab.file.name.replace(/\.[^.]*$/, "") + ".pdf", done: l => { const r = tab.file.exportPdf(l[0], font, fontPx); if (r) ask.show({ title: "Export failed", text: r, buttons: [{ text: "OK", primary: true, cancel: true }] }); } }); }
    function editMenu() {
        const e = tab.edit, s = e.selectedText !== "";
        menu.popup([{ text: "Undo", shortcut: "⌃Z", enabled: e.canUndo, action: () => e.undo() }, { text: "Redo", shortcut: "⇧⌃Z", enabled: e.canRedo, action: () => e.redo() }, { sep: true },
            { text: "Cut", shortcut: "⌃X", enabled: s, action: () => e.cut() }, { text: "Copy", shortcut: "⌃C", enabled: s, action: () => e.copy() }, { text: "Paste", shortcut: "⌃V", action: () => e.paste() }, { text: "Select All", shortcut: "⌃A", action: () => e.selectAll() }, { sep: true },
            { text: "Lines", sub: [{ text: "Duplicate", shortcut: "⇧⌃D", action: () => op("dup") }, { text: "Delete", shortcut: "⇧⌃K", action: () => op("del") }, { text: "Move Up", shortcut: "⌥↑", action: () => op("up") }, { text: "Move Down", shortcut: "⌥↓", action: () => op("down") }, { text: "Sort", action: () => op("sort") }, { text: "Trim Trailing Spaces", action: () => op("trim") }, { text: "Comment", shortcut: "⌃/", action: () => tab.sel(tab.file.comment(e.selectionStart, e.selectionEnd)) }] },
            { text: "Change Case", sub: [{ text: "UPPER CASE", action: () => op("upper") }, { text: "lower case", action: () => op("lower") }, { text: "Title Case", action: () => op("title") }] }]);
    }
    function moreMenu(b) {
        const fonts = [Theme.mono, "Inter Variable", "Noto Serif", "Source Code Pro"];
        menu.popupAt(b, [{ text: "New", icon: "add", shortcut: "⌃N", action: newTab }, { text: "Open…", icon: "folder_open", shortcut: "⌃O", action: openDialog },
            { text: "Open Recent", icon: "history", enabled: recent.length > 0, sub: recent.map(p => ({ text: Sys.baseName(p), action: () => openPath(p) })).concat([{ sep: true }, { text: "Clear", action: () => { recent = []; Os.setSetting("recent", []); } }]) },
            { sep: true }, { text: "Save", icon: "save", shortcut: "⌃S", action: () => save() }, { text: "Save As…", icon: "save_as", shortcut: "⇧⌃S", action: () => saveAs() }, { text: "Load from Disk", icon: "refresh", enabled: tab.file.path !== "", action: () => { const t = tab; if (!t.file.modified) return reload(t); ask.show({ title: "Discard your changes?", text: "The file on disk replaces what you see.", buttons: [{ text: "Cancel", cancel: true }, { text: "Discard", danger: true, primary: true, action: () => reload(t) }] }); } },
            { text: "Export as PDF…", icon: "picture_as_pdf", action: pdf }, { text: "Print", icon: "print", shortcut: "⌃P", action: () => tab.file.print(font, fontPx) }, { text: "Show in Files", icon: "folder", enabled: tab.file.path !== "", action: () => Sys.reveal(tab.file.path) }, { sep: true },
            { text: "Find…", icon: "search", shortcut: "⌃F", action: () => openFind(false) }, { text: "Find and Replace…", icon: "find_replace", shortcut: "⌃H", action: () => openFind(true) }, { text: "Go to Line…", icon: "tag", shortcut: "⌃G", action: goto_ }, { sep: true },
            { text: "Wrap Lines", checked: wrap, action: () => wrap = !wrap }, { text: "Line Numbers", checked: numbers, action: () => numbers = !numbers }, { text: "Markdown Preview", checked: tab.preview, shortcut: "⇧⌃M", action: () => tab.preview = !tab.preview },
            { text: "Font", icon: "text_fields", sub: fonts.map(f => ({ text: f === Theme.mono ? "Monospaced" : f.replace(" Variable", ""), checked: w.font === f, action: () => w.font = f })).concat([{ sep: true }, { text: "Bigger", shortcut: "⌃+", action: () => zoom(1) }, { text: "Smaller", shortcut: "⌃−", action: () => zoom(-1) }, { text: "Actual Size", shortcut: "⌃0", action: () => zoom(0) }]) }]);
    }
    Shortcut { sequences: ["Ctrl+N", "Ctrl+T"]; onActivated: w.newTab() }
    Shortcut { sequence: "Ctrl+O"; onActivated: w.openDialog() }
    Shortcut { sequence: "Ctrl+S"; onActivated: w.save() }
    Shortcut { sequence: "Ctrl+Shift+S"; onActivated: w.saveAs() }
    Shortcut { sequence: "Ctrl+W"; onActivated: w.closeTab(w.current) }
    Shortcut { sequence: "Ctrl+P"; onActivated: w.tab.file.print(w.font, w.fontPx) }
    Shortcut { sequence: "Ctrl+F"; onActivated: w.openFind(false) }
    Shortcut { sequences: ["Ctrl+H", "Ctrl+R"]; onActivated: w.openFind(true) }
    Shortcut { sequences: ["F3", "Ctrl+G"]; onActivated: w.finding ? w.look(1) : w.goto_() }
    Shortcut { sequences: ["Shift+F3", "Ctrl+Shift+G"]; onActivated: w.look(-1) }
    Shortcut { sequence: "Ctrl+L"; onActivated: w.goto_() }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: w.zoom(1) }
    Shortcut { sequence: "Ctrl+-"; onActivated: w.zoom(-1) }
    Shortcut { sequence: "Ctrl+0"; onActivated: w.zoom(0) }
    Shortcut { sequence: "Ctrl+Shift+M"; onActivated: w.tab.preview = !w.tab.preview }
    Shortcut { sequence: "Ctrl+Tab"; onActivated: w.current = (w.current + 1) % model.count }
    Shortcut { sequence: "Ctrl+Shift+Tab"; onActivated: w.current = (w.current + model.count - 1) % model.count }
    Shortcut { sequence: "Ctrl+Shift+D"; onActivated: w.op("dup") }
    Shortcut { sequence: "Ctrl+Shift+K"; onActivated: w.op("del") }
    Shortcut { sequence: "Alt+Up"; onActivated: w.op("up") }
    Shortcut { sequence: "Alt+Down"; onActivated: w.op("down") }
    Shortcut { sequence: "Ctrl+/"; onActivated: w.tab.sel(w.tab.file.comment(w.tab.edit.selectionStart, w.tab.edit.selectionEnd)) }
    onCurrentChanged: Qt.callLater(() => { if (tab) { tab.edit.forceActiveFocus(); look(0); } })

    Rectangle { width: parent.width; height: w.barH; color: "transparent" }
    TabStrip { x: 88; y: 9; width: Math.min(parent.width - x - 92, 214 * model.count); height: 30; tabs: w.names; current: w.current; onPicked: i => w.current = i; onClosing: i => w.closeTab(i)
        onMenuFor: i => w.menu.popup([{ text: "Close", action: () => w.closeTab(i) }, { text: "Copy Path", enabled: tabs.itemAt(i).file.path !== "", action: () => Os.copyText(tabs.itemAt(i).file.path) }, { text: "Show in Files", enabled: tabs.itemAt(i).file.path !== "", action: () => Sys.reveal(tabs.itemAt(i).file.path) }]) }
    IconBtn { x: Math.min(parent.width - 84, 92 + 214 * model.count); y: 10; icon: "add"; tip: "New tab"; onClicked: w.newTab() }
    IconBtn { id: more; x: parent.width - 42; y: 10; icon: "more_horiz"; tip: "File, find and view"; onClicked: w.moreMenu(more) }
    Rectangle { y: w.barH - 1; width: parent.width; height: 1; color: Theme.separator }

    Rectangle {
        id: fbar
        y: w.barH; width: parent.width; height: w.finding ? (w.replacing ? 76 : 42) : 0; visible: height > 0; clip: true; color: "transparent"
        Behavior on height { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        Row {
            x: 12; y: 7; spacing: 6
            Field { id: ff; width: 280; icon: "search"; placeholder: "Find"; clearable: false; onTextChanged: w.look(0); onAccepted: w.look(1); onEscaped: w.closeFind(); input.Keys.onPressed: e => { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && e.modifiers & Qt.ShiftModifier) { w.look(-1); e.accepted = true; } } }
            component Opt: Hover { property string t; width: 28; height: 28; activeColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30); Txt { anchors.centerIn: parent; text: parent.t; font.pixelSize: 12; font.weight: Font.Medium } }
            Opt { t: "Aa"; tip: "Match case"; active: w.fCase; onClicked: { w.fCase = !w.fCase; w.look(0); } }
            Opt { t: "“ ”"; tip: "Whole words"; active: w.fWord; onClicked: { w.fWord = !w.fWord; w.look(0); } }
            Opt { t: ".*"; tip: "Regular expression"; active: w.fRe; onClicked: { w.fRe = !w.fRe; w.look(0); } }
            IconBtn { icon: "expand_less"; tip: "Previous"; onClicked: w.look(-1) }
            IconBtn { icon: "expand_more"; tip: "Next"; onClicked: w.look(1) }
            Txt { height: 28; color: w.hit.error ? Theme.red : Theme.text2; text: ff.text === "" ? "" : w.hit.error ? w.hit.error : w.hit.done !== undefined ? `${w.hit.done} replaced` : w.hit.count ? `${w.hit.index} of ${w.hit.count}` : "Not found" }
        }
        Row { x: 12; y: 41; spacing: 6; Field { id: rf; width: 280; icon: "edit"; placeholder: w.fRe ? "Replace with ($1 = first group)" : "Replace with"; onAccepted: w.replaceOne(); onEscaped: w.closeFind() } Btn { text: "Replace"; enabled: !!w.hit.count; onClicked: w.replaceOne() } Btn { text: "Replace All"; enabled: !!w.hit.count; onClicked: w.replaceAll() } }
        IconBtn { x: parent.width - 42; y: 7; icon: "close"; onClicked: w.closeFind() }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.separator }
    }
    Item {
        id: area
        y: w.barH + fbar.height; width: parent.width; height: parent.height - y - 28
        Repeater { id: tabs; model: model; onCountChanged: w.rev++; EditorTab { required property int index; app: w; anchors.fill: parent; visible: index === w.current } }
        DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (d.hasUrls) { d.urls.forEach(u => w.openPath(u.toString())); d.accept(); } } Rectangle { anchors { fill: parent; margins: 8 } visible: parent.containsDrag; radius: 12; color: "transparent"; border.width: 3; border.color: Theme.accent } }
    }
    Rectangle {
        anchors.bottom: parent.bottom; width: parent.width; height: 28; color: "transparent"
        Rectangle { width: parent.width; height: 1; color: Theme.separator }
        component Bit: Hover { property string t; height: 22; width: l.implicitWidth + 16; radius: 6; anchors.verticalCenter: parent.verticalCenter; Txt { id: l; anchors.centerIn: parent; text: parent.t; font.pixelSize: 12; color: Theme.text2 } }
        Row {
            x: 6; height: parent.height; spacing: 2
            Bit { t: w.tab ? `Line ${w.tab.pos.line}, Column ${w.tab.pos.column}` : ""; tip: "Go to line"; onClicked: w.goto_() }
            Bit { t: w.tab ? `${w.tab.st.words} words, ${w.tab.st.chars} characters${w.tab.edit.selectionStart !== w.tab.edit.selectionEnd ? " selected" : ""}` : "" }
            Bit { visible: !!w.tab && w.tab.file.readOnly; t: "Read-only" }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 6; height: parent.height; spacing: 2
            Bit { id: bs; t: w.tab && w.tab.file.syntax ? w.tab.file.syntax : "Plain Text"; onClicked: { syn.open = true; sq.text = ""; sq.input.forceActiveFocus(); } }
            Bit { id: bt; t: w.tab ? `Tab: ${w.tab.file.tabWidth}` : ""; onClicked: w.menu.popupAt(bt, [2, 4, 8].map(n => ({ text: `${n} spaces wide`, checked: w.tab.file.tabWidth === n, action: () => w.tab.file.tabWidth = n }))) }
            Bit { id: be; t: w.tab ? w.tab.file.eol + (w.tab.file.mixedEol ? " (mixed)" : "") : ""; tip: "Line endings"; onClicked: w.menu.popupAt(be, [["LF", "Linux and Mac (LF)"], ["CRLF", "Windows (CRLF)"], ["CR", "Classic Mac (CR)"]].map(x => ({ text: x[1], checked: w.tab.file.eol === x[0], action: () => w.tab.file.eol = x[0] }))) }
            Bit { id: bc; t: w.tab ? w.tab.file.encoding : ""; tip: "Text encoding"; onClicked: { const en = ["UTF-8", "UTF-8 BOM", "UTF-16LE", "UTF-16BE", "Windows-1252", "ISO-8859-1", "ISO-8859-15", "Windows-1251", "Shift_JIS", "GB18030"]; const t = w.tab; w.menu.popupAt(bc, [{ text: "Save with", sub: en.map(e => ({ text: e, checked: t.file.encoding === e, action: () => t.file.encoding = e })) }, { text: "Reopen with", enabled: t.file.path !== "" && !t.file.modified, sub: en.map(e => ({ text: e, action: () => { t.file.load(t.file.path, e); w.bump(); } })) }]); } }
        }
    }
    Sheet {
        id: syn
        w: 320; title: "Highlighting"
        readonly property var all: open ? ["Plain Text"].concat(tfi.syntaxes()) : []
        readonly property var found: all.filter(x => x.toLowerCase().includes(sq.text.toLowerCase()))
        function use(n) { w.tab.file.syntax = n === "Plain Text" ? "" : n; open = false; w.tab.edit.forceActiveFocus(); }
        Field { id: sq; width: parent.width; icon: "search"; placeholder: "Search languages"; onAccepted: if (syn.found.length) syn.use(syn.found[0]); onEscaped: syn.close() }
        ListView { id: sl; width: parent.width; height: 300; clip: true; model: syn.found; boundsBehavior: Flickable.StopAtBounds; delegate: SideRow { required property string modelData; width: sl.width; text: modelData; active: (w.tab.file.syntax || "Plain Text") === modelData; onClicked: syn.use(modelData) } }
    }
}
