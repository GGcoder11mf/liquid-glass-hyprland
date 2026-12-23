import QtQuick
import Kit
import "."
// Shortcuts: chains of actions, by hand, from the menu bar, from Spotlight or by themselves. scripts/shortcuts.py runs them.
Frame {
    id: w
    width: 1040; height: 680; minimumWidth: 820; minimumHeight: 480
    title: "Shortcuts"
    side: ed.visible ? 0 : 200
    readonly property var py: ["python3", Os.rice + "/scripts/shortcuts.py"]
    property var catalog: []
    property var kinds: ({})
    property var apps: []
    property var all: []
    property var auto: []
    property var busy: ({})
    property string page: "all"
    signal stepped(string id, int n)
    readonly property var colors: ["#ff453a", "#ff9f0a", "#e6b800", "#30b84f", "#14b8a6", "#32ade6", "#0a84ff", "#5e5ce6", "#bf5af2", "#ff375f", "#7d7d85"]
    readonly property var symbols: ["bolt", "star", "favorite", "home", "work", "bedtime", "wb_sunny", "dark_mode", "music_note", "headphones", "volume_up", "photo_camera", "image", "movie", "folder", "description", "edit_note", "content_paste", "text_fields", "translate", "calculate", "casino", "timer", "alarm", "calendar_month", "task_alt", "shopping_cart", "fitness_center", "restaurant", "local_cafe", "directions_run", "flight", "sports_esports", "code", "terminal", "language", "cloud", "wifi", "bluetooth", "lock", "mail", "chat_bubble", "notifications", "palette", "auto_awesome", "rocket_launch", "cleaning_services", "school"]
    function tell(t: string): void { ask.show({ title: "Shortcuts", text: t, buttons: [{ text: "OK", primary: true, cancel: true }] }); }
    function say(t: string): void { note.text = t; toast.restart(); }
    property bool loaded: false
    function load(): void { Os.job(py.concat(["list"]), (ok, out, err) => { if (!ok) return tell(err); const j = JSON.parse(out), b = {}; all = j.list; auto = j.auto; for (const s of j.list) if (s.run?.on) b[s.id] = true; busy = b; if (!loaded) { loaded = true; const a = Sys.args[0]; if (a) goTo(a); } }); }
    function goTo(a: string): void { if (a === "automations" || a === "gallery") page = a; else { const s = all.find(x => x.id === a); if (s) edit(s); } }
    property bool leaving: false
    function save(): void { const j = JSON.stringify({ v: 1, list: all.map(s => { const o = Object.assign({}, s); delete o.run; delete o.about; return o; }), auto: auto }); if (leaving) { Os.feedNow(py.concat(["save"]), j); return; } Os.feed(py.concat(["save"]), j, (ok, out, err) => { if (!ok) tell(err || "The shortcuts could not be saved."); }); }
    function id(): string { return "s" + Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36); }
    function add(s: var): var { const n = { id: id(), name: s?.name ?? "New Shortcut", icon: s?.icon ?? "bolt", color: s?.color ?? colors[all.length % colors.length], bar: false, steps: JSON.parse(JSON.stringify(s?.steps ?? [])) }; all = all.concat([n]); save(); return n; }
    function edit(s: var): void { ed.start(s); ed.visible = true; ed.leave(); }
    function update(s: var): void { all = all.map(x => x.id === s.id ? s : x); save(); }
    function del(s: var): void { const used = auto.filter(a => a.sc === s.id).length; ask.show({ title: "Delete “" + s.name + "”?", text: used ? "Its automations go too." : "This cannot be undone.", buttons: [{ text: "Cancel", cancel: true }, { text: "Delete", primary: true, danger: true, action: () => { if (ed.visible) { ed.sc = { id: "", name: "", steps: [] }; ed.visible = false; } all = all.filter(x => x.id !== s.id); auto = auto.filter(a => a.sc !== s.id); save(); } }] }); }
    function cardMenu(s: var, inside: bool): void {
        menu.popup([inside ? null : { text: busy[s.id] ? "Stop" : "Run", icon: busy[s.id] ? "stop" : "play_arrow", action: () => busy[s.id] ? stop(s.id) : play(s.id) }, inside ? null : { text: "Edit", icon: "edit", action: () => edit(s) },
            { text: "Show in Menu Bar", icon: "toolbar", checked: !!s.bar, action: () => { const n = Object.assign({}, s, { bar: !s.bar }); if (inside) ed.sc = n; update(n); } },
            { text: "Run by Itself…", icon: "schedule", action: () => { ed.visible = false; page = "automations"; au.start(s.id); } },
            { text: "Duplicate", icon: "content_copy", action: () => { if (inside) ed.flush(); add(Object.assign({}, all.find(x => x.id === s.id), { name: s.name + " Copy" })); } }, { sep: true }, { text: "Delete…", icon: "delete", danger: true, action: () => del(s) }].filter(x => x));
    }
    // ── running ──
    function mark(i: string, on: bool): void { const b = Object.assign({}, busy); if (on) b[i] = true; else delete b[i]; busy = b; }
    function play(i: string, done: var): void { mark(i, true); Os.job(["env", "RICE_QUIET=1"].concat(py, ["run", i]), (ok, out, err) => { mark(i, false); Os.job(py.concat(["list"]), (k, o) => { const st = k ? JSON.parse(o).list.find(s => s.id === i)?.run : null; if (done) done(ok, out, st?.stopped ? "" : err, st); else if (!ok && !st?.stopped) tell(err); else if (ok && out) say(out.length > 60 ? "Finished" : out.replace(/\n/g, ", ")); }); }); }
    function stop(i: string): void { Os.job(py.concat(["stop", i]), () => {}); }
    Timer { interval: 350; repeat: true; running: Object.keys(w.busy).length > 0; onTriggered: Os.job(w.py.concat(["list"]), (ok, out) => { if (!ok) return; for (const s of JSON.parse(out).list) { if (s.run?.on) w.stepped(s.id, s.run.step); else if (w.busy[s.id] && s.run && Date.now() / 1000 - s.run.t > 2 && !ed.visible) w.mark(s.id, false); } }) }
    property var chosen: null
    function chooseApp(f: var): void { chosen = f; aq.text = ""; appSheet.open = true; aq.input.forceActiveFocus(); }
    Component.onCompleted: { Os.job(py.concat(["catalog"]), (ok, out, err) => { if (!ok) return tell(err); const m = {}; catalog = JSON.parse(out); for (const x of catalog) m[x.t] = x; kinds = m; load(); }); Os.job(py.concat(["apps"]), (ok, out) => { if (ok) apps = JSON.parse(out); }); }
    onActiveChanged: if (active && loaded && !ed.visible) load()
    onClosing: if (ed.visible && ed.pending) { leaving = true; ed.flush(); }
    Connections { target: Os; function onCommand(a) { if (a[0]) w.goTo(a[0]); } }

    // ── sidebar ──
    Column {
        visible: !ed.visible; x: 18; y: 56; width: w.side - 28; spacing: 2
        SideRow { icon: "grid_view"; text: "All Shortcuts"; note: w.all.length || ""; active: w.page === "all"; onClicked: w.page = "all" }
        SideRow { icon: "toolbar"; text: "Menu Bar"; note: w.all.filter(s => s.bar).length || ""; active: w.page === "bar"; onClicked: w.page = "bar" }
        SideRow { icon: "schedule"; text: "Automations"; note: w.auto.length || ""; active: w.page === "automations"; onClicked: w.page = "automations" }
        SideRow { icon: "auto_awesome"; text: "Gallery"; active: w.page === "gallery"; onClicked: w.page = "gallery" }
    }
    // ── library ──
    Item {
        id: lib
        visible: !ed.visible && w.page !== "automations"; x: w.side; width: parent.width - x; height: parent.height
        Txt { x: 24; y: 10; height: 28; font.pixelSize: 17; font.weight: Font.Bold; text: ({ all: "All Shortcuts", bar: "Menu Bar", gallery: "Gallery" })[w.page] ?? "" }
        Row { anchors.right: parent.right; anchors.rightMargin: 16; y: 10; spacing: 8; Field { id: q; width: 180; icon: "search"; placeholder: "Search"; clearable: true } IconBtn { icon: "add"; size: 22; tip: "New Shortcut (Ctrl N)"; onClicked: w.edit(w.add(null)) } }
        GridView {
            id: g
            x: 18; y: 56; width: parent.width - 30; height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds; bottomMargin: 14
            readonly property int cols: Math.max(2, Math.floor(width / 196))
            cellWidth: width / cols; cellHeight: 124
            model: (w.page === "gallery" ? ready.list : w.all.filter(s => w.page === "all" || s.bar)).filter(s => s.name.toLowerCase().includes(q.text.trim().toLowerCase()))
            delegate: Item {
                id: cell
                required property var modelData
                width: g.cellWidth; height: g.cellHeight
                ScCard { x: 6; y: 6; width: parent.width - 12; height: parent.height - 12; sc: cell.modelData; ready: w.page === "gallery"; running: w.busy[cell.modelData.id ?? ""] === true
                    onOpen: ready ? w.edit(w.add(cell.modelData)) : w.edit(cell.modelData)
                    onRun: { if (ready) { w.add(cell.modelData); w.say("“" + cell.modelData.name + "” added"); } else if (running) w.stop(cell.modelData.id); else w.play(cell.modelData.id); }
                    onMenu: if (!ready) w.cardMenu(cell.modelData, false) }
            }
        }
        ScrollBar { flick: g }
        Column { visible: w.loaded && g.count === 0; anchors.centerIn: parent; spacing: 10; width: 330; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: w.page === "bar" ? "toolbar" : "layers"; size: 54; color: Theme.text3 } Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.15; color: Theme.text2; text: q.text ? "Nothing found" : w.page === "bar" ? "Right-click a shortcut and choose Show in Menu Bar." : "A shortcut does several things one after the other. Make your own, or start with one from the gallery." } Row { visible: w.page === "all" && !q.text; anchors.horizontalCenter: parent.horizontalCenter; spacing: 8; Btn { text: "Open Gallery"; onClicked: w.page = "gallery" } Btn { text: "New Shortcut"; primary: true; onClicked: w.edit(w.add(null)) } } }
    }
    Shortcut { sequence: "Ctrl+N"; enabled: !ed.visible; onActivated: w.edit(w.add(null)) }
    ScAuto { id: au; visible: !ed.visible && w.page === "automations"; x: w.side; width: parent.width - x; height: parent.height; win: w }
    ScEditor { id: ed; visible: false; anchors.fill: parent; win: w; onSaved: s => w.update(s); onBack: { flush(); visible = false; w.load(); } }
    QtObject {
        id: ready
        readonly property var list: [
            { name: "Good Night", icon: "bedtime", color: "#5e5ce6", about: "Dark, quiet, locked", steps: [{ t: "media", v: "pause" }, { t: "dark", v: "on" }, { t: "night", v: "on" }, { t: "focus", v: "sleep" }, { t: "wait", n: 1 }, { t: "lock" }] },
            { name: "Tidy Downloads", icon: "cleaning_services", color: "#0a84ff", about: "Pictures and PDFs to their folders", steps: [{ t: "ls", what: "image", dir: "~/Downloads" }, { t: "if", a: "{Result}", op: "any", b: "" }, { t: "move", file: "{Result}", to: "~/Pictures/From Downloads" }, { t: "end" }, { t: "ls", what: "pdf", dir: "~/Downloads" }, { t: "if", a: "{Result}", op: "any", b: "" }, { t: "move", file: "{Result}", to: "~/Documents/PDFs" }, { t: "end" }, { t: "notify", text: "Downloads is tidy" }] },
            { name: "Text from Screen", icon: "document_scanner", color: "#30b84f", about: "Select an area, get its words", steps: [{ t: "shot", what: "area" }, { t: "ocr", file: "{Result}" }, { t: "clip.set", text: "{Result}" }, { t: "show", text: "{Result}" }] },
            { name: "Smaller Pictures", icon: "photo_size_select_small", color: "#14b8a6", about: "Half the size, beside the originals", steps: [{ t: "if", a: "{Input}", op: "empty", b: "" }, { t: "askfile", q: "Choose a picture" }, { t: "end" }, { t: "quick", how: "half", file: "{Result}" }, { t: "notify", text: "Made {Name}" }] },
            { name: "Work Time", icon: "work", color: "#ff9f0a", about: "Focus and 50 minutes", steps: [{ t: "focus", v: "work" }, { t: "timer", n: 50, name: "Work" }, { t: "notify", text: "50 minutes of work" }] },
            { name: "Keep This", icon: "content_paste", color: "#e6b800", about: "Adds the clipboard to a file", steps: [{ t: "clip.get" }, { t: "text", text: "{Date} {Time}\n{Result}\n" }, { t: "write", text: "{Result}", file: "~/Documents/Kept.txt", how: "add" }, { t: "notify", text: "Added to Kept.txt" }] },
            { name: "Heads or Tails", icon: "casino", color: "#bf5af2", about: "Lets the computer decide", steps: [{ t: "random", a: 1, b: 2 }, { t: "if", a: "{Result}", op: "is", b: "1" }, { t: "text", text: "Heads" }, { t: "else" }, { t: "text", text: "Tails" }, { t: "end" }, { t: "show", text: "{Result}" }] },
            { name: "Split the Bill", icon: "restaurant", color: "#ff453a", about: "Asks, then shows each share", steps: [{ t: "ask", q: "How much is the bill?", d: "" }, { t: "var", name: "Bill" }, { t: "ask", q: "How many people?", d: "2" }, { t: "calc", e: "round({Bill} / {Result}, 2)" }, { t: "show", text: "Each pays {Result}" }] },
            { name: "How Many Words", icon: "tag", color: "#7d7d85", about: "Counts what you copied", steps: [{ t: "clip.get" }, { t: "count", what: "words" }, { t: "show", text: "{Result} words" }] },
            { name: "Read It to Me", icon: "record_voice_over", color: "#ff375f", about: "Speaks what you copied", steps: [{ t: "clip.get" }, { t: "speak", text: "{Result}" }] },
            { name: "Weather Now", icon: "wb_sunny", color: "#32ade6", about: "In one sentence", steps: [{ t: "weather" }, { t: "show", text: "{Result}" }] }]
    }
    Sheet {
        id: appSheet
        w: 340; title: "Choose an App"
        Field { id: aq; width: parent.width; icon: "search"; placeholder: "Search"; clearable: true; onEscaped: appSheet.open = false; onAccepted: { const a = al.model[0]; if (a) { appSheet.open = false; w.chosen(a.id); } } }
        ListView { id: al; width: parent.width; height: 330; clip: true; boundsBehavior: Flickable.StopAtBounds; model: w.apps.filter(a => a.name.toLowerCase().includes(aq.text.trim().toLowerCase())); delegate: Hover { required property var modelData; width: al.width; height: 36; radius: 9; onClicked: { appSheet.open = false; w.chosen(modelData.id); } Image { x: 8; y: 6; width: 24; height: 24; sourceSize: Qt.size(48, 48); source: modelData.icon[0] === "/" ? Sys.url(modelData.icon) : "image://icon/" + modelData.icon } Txt { x: 42; width: parent.width - 50; height: 36; text: modelData.name } } }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: toast.running ? 22 : 6; width: Math.min(parent.width - 60, note.implicitWidth + 32); height: 34; radius: 17; color: Theme.dark ? "#3a3a3e" : "#ffffff"; border.width: 1; border.color: Theme.separator; z: 20
        opacity: toast.running ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Txt { id: note; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 24); font.weight: Font.Medium }
        Timer { id: toast; interval: 2600 }
    }
}
