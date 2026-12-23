import QtQuick
import Kit
import "."
// Time Machine: a folder now, and behind it the same folder in every backup. scripts/backup.py reads the disk.
Frame {
    id: w
    width: 1120; height: 740; minimumWidth: 760; minimumHeight: 520
    title: "Time Machine"
    readonly property string py: Os.home + "/.config/hypr/rices/macos/scripts/backup.py"
    property var disk: null                  // { mount, name, objects }
    property string path: ""                 // inside the home folder
    property var snaps: []                   // newest first
    property var today: null
    property var trees: ({})                 // content by fingerprint
    property var pick: []
    property bool hidden: false
    property bool busy: true
    property int at: 0                       // 0: now, then ever older backups
    property real depth: at                  // the same, moving
    property string wish: ""                 // to select once it is there
    Behavior on depth { NumberAnimation { duration: Theme.still ? 0 : 480; easing.type: Easing.OutQuint } }
    readonly property var cur: at > 0 ? snaps[at - 1] ?? null : null
    readonly property var here: at === 0 ? today : cur?.h ? trees[cur.h] ?? null : null
    readonly property var nowBy: { const m = {}; for (const e of today ?? []) m[e[0]] = e; return m; }
    function object(h: string): string { return Sys.url(disk.objects + "/" + h.slice(0, 2) + "/" + h); }
    function compare(e: var): int { const n = nowBy[e[0]]; return !n ? 1 : e[1] === "f" && (n[2] !== e[2] || Math.abs(n[3] - e[3]) > 2e6) ? 2 : 0; }
    function when(t: real, long_: bool): string {
        const d = new Date(t * 1000), n = new Date(), y = new Date(n.getFullYear(), n.getMonth(), n.getDate() - 1), h = Qt.formatTime(d, Os.prefs.clock24h ?? true ? "HH:mm" : "h:mm ap");
        return d.toDateString() === n.toDateString() ? "Today, " + h : d.toDateString() === y.toDateString() ? "Yesterday, " + h : Qt.formatDate(d, long_ ? "dddd d MMMM yyyy" : d.getFullYear() === n.getFullYear() ? "d MMM" : "d MMM yyyy") + (long_ ? ", " + h : "");
    }
    function tell(t: string): void { ask.show({ title: "Time Machine", text: t, buttons: [{ text: "OK", primary: true, cancel: true }] }); }
    property int turn: 0
    function go(p: string, name: string): void {
        const id = snaps[at - 1]?.id ?? "", t = ++turn; p = p.replace(/^\/+|\/+$/g, "");
        Os.job(["python3", py, "history", disk.mount, "--", p], (ok, out, err) => {
            if (t !== turn) return; busy = false; if (!ok) return tell(err || "The backups could not be read.");
            const j = JSON.parse(out); pick = []; path = p; today = j.now; snaps = j.snaps; wish = name ?? "";
            const i = snaps.findIndex(s => s.id === id); if (i >= 0) at = i + 1; else if (at > snaps.length) at = snaps.length;
            load(at); load(at + 1); found();
        });
    }
    function load(i: int): void {
        const h = snaps[i - 1]?.h; if (!h || trees[h]) return;
        Os.job(["python3", py, "tree", disk.mount, h], (ok, out, err) => { const m = Object.assign({}, trees); m[h] = ok ? JSON.parse(out) : []; trees = m; if (!ok) tell(err); found(); });
    }
    function found(): void { if (wish && here?.some(e => e[0] === wish)) { if (wish.startsWith(".")) hidden = true; pick = [wish]; wish = ""; } }
    onAtChanged: { wish = pick[0] ?? wish; pick = []; look.open = false; load(at); load(at + 1); found(); }
    // the arrows skip the backups in which nothing changed here
    function step(d: int): void {
        const h = i => i === 0 ? "now" : snaps[i - 1]?.h ?? "none"; let i = at + d;
        if (d > 0) { while (i < snaps.length && h(i) === h(at)) i++; } else while (i > 0 && h(i) === h(at)) i--;
        at = Math.max(0, Math.min(snaps.length, i));
    }
    function choose(n: string, more: bool): void { keys.forceActiveFocus(); pick = more ? (pick.includes(n) ? pick.filter(x => x !== n) : pick.concat([n])) : [n]; if (look.open) look.show(); }
    function enter(e: var): void { if (e[1] === "d") go((path ? path + "/" : "") + e[0]); else { pick = [e[0]]; look.show(); } }
    function up(): void { if (path) go(path.includes("/") ? path.replace(/\/[^\/]*$/, "") : "", path.replace(/^.*\//, "")); }
    function restore(): void {
        if (!cur || !here) return;
        const all = pick.length === 0, l = all ? [path] : pick.map(n => (path ? path + "/" : "") + n), clash = all ? today !== null : pick.some(n => nowBy[n]);
        const run = extra => { busy = true; Os.job(["python3", py, "restore", disk.mount, cur.id].concat(extra, ["--"], l), (ok, out, err) => {
            busy = false; const now = at; if (!ok) { go(path); return tell(err || "It could not be restored."); }
            const j = JSON.parse(out), n = j.paths.length; say(n === 1 ? "“" + j.paths[0].replace(/^.*\//, "") + "” is back" : n + " items are back", j.paths[0]); go(path); }); };
        if (all && !path) return tell("Open a folder or select files first. The whole home folder cannot be put back while you are using it.");
        if (!clash) return run([]);
        const what = l.length > 1 ? "Some of these" : "“" + l[0].replace(/^.*\//, "") + "”";
        ask.show({ title: what + (l.length > 1 ? " are" : " is") + " also there today", text: "Keep both, or replace what is there now with the version from " + when(cur.time, true) + ". The replaced version goes to the Trash.",
            buttons: [{ text: "Cancel", cancel: true }, { text: "Replace", action: () => run(["--replace"]) }, { text: "Keep Both", primary: true, action: () => run([]) }] });
    }
    function say(t: string, p: string): void { note.text = t; toast.target = p; toast.restart(); }
    function begin(): void {
        busy = true;
        Os.job(["python3", py, "where"], (ok, out) => {
            const d = ok ? JSON.parse(out) : {}; disk = d; if (!d.mount) { busy = false; return; }
            open(Sys.args[0] ?? "");
        });
    }
    function open(p: string): void {
        if (!disk?.mount) return; const home = Os.home; if (!p.startsWith(home + "/")) return go(""); p = p.slice(home.length + 1).replace(/\/+$/, "");
        // a file: its folder, with the file selected
        Os.job(["python3", "-c", "import os,sys;print(int(os.path.isdir(sys.argv[1]) or not os.path.lexists(sys.argv[1])))", home + "/" + p], (ok, out) => out === "1" ? go(p) : go(p.includes("/") ? p.replace(/\/[^\/]*$/, "") : "", p.replace(/^.*\//, "")));
    }
    Component.onCompleted: { keys.forceActiveFocus(); begin(); }
    Connections { target: Os; function onCommand(a) { if (a[0]) w.open(a[0]); } }
    Timer { interval: 3000; repeat: true; running: w.disk !== null && !w.disk.mount && w.visible; onTriggered: w.begin() }
    Item {
        id: keys
        focus: true
        function side(d: int): void { const l = front.item?.shown ?? []; if (!l.length) return; const i = l.findIndex(e => e[0] === w.pick[0]); const n = l[i < 0 ? 0 : Math.max(0, Math.min(l.length - 1, i + d))][0]; w.choose(n, false); front.item.reveal(n); }
        Keys.onPressed: e => {
            const c = front.item?.cols ?? 1, ctrl = !!(e.modifiers & Qt.ControlModifier); e.accepted = true;
            if (e.key === Qt.Key_PageUp || ctrl && e.key === Qt.Key_Up) w.step(1); else if (e.key === Qt.Key_PageDown || ctrl && e.key === Qt.Key_Down) w.step(-1);
            else if (e.key === Qt.Key_Left) side(-1); else if (e.key === Qt.Key_Right) side(1); else if (e.key === Qt.Key_Up) side(-c); else if (e.key === Qt.Key_Down) side(c);
            else if (e.key === Qt.Key_Backspace) w.up(); else if (e.key === Qt.Key_Space) { if (look.open) look.open = false; else look.show(); }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { const x = (w.here ?? []).find(y => y[0] === w.pick[0]); if (x) w.enter(x); }
            else if (e.key === Qt.Key_Escape) { if (look.open) look.open = false; else w.pick = []; } else if (e.key === Qt.Key_H && ctrl) w.hidden = !w.hidden; else e.accepted = false;
        }
    }
    readonly property bool ready: disk !== null && !!disk.mount && snaps.length > 0
    // ── top: where ──
    Row {
        visible: w.ready; x: 92; y: 10; spacing: 2; height: 28
        IconBtn { icon: "arrow_upward"; tip: "Enclosing folder"; enabled: w.path !== ""; onClicked: w.up() }
        Item { width: 6; height: 1 }
        Repeater {
            model: ["Home"].concat(w.path ? w.path.split("/") : [])
            Row {
                id: cr
                required property string modelData
                required property int index
                height: 28
                Sym { visible: cr.index > 0; text: "chevron_right"; size: 16; color: Theme.text3; height: 28 }
                Hover { width: Math.min(180, ct.implicitWidth + 16); height: 28; radius: 9; onClicked: w.go(w.path.split("/").slice(0, cr.index).join("/")); Txt { id: ct; x: 8; width: Math.min(implicitWidth, 164); height: 28; text: cr.modelData; font.weight: cr.index === (w.path ? w.path.split("/").length : 0) ? Font.DemiBold : Font.Normal } }
            }
        }
    }
    // ── the cards ──
    Item {
        id: stack
        visible: w.ready
        x: 24; y: 56; width: parent.width - x - 200; height: parent.height - y - 74
        readonly property real gap: 24
        readonly property int behind: 5
        readonly property real top_: gap * 5
        function lift(d: real): real { return top_ * (1 - Math.pow(0.78, Math.max(0, d))); }     // how far up the card d behind the front one stands
        Repeater {
            model: w.snaps.length + 1
            Item {
                id: card
                required property int index
                readonly property real d: index - w.depth
                readonly property var snap: index > 0 ? w.snaps[index - 1] : null
                readonly property real k: d < 0 ? 1 - 0.12 * d : Math.pow(0.95, d)
                readonly property real top0: stack.top_ - stack.lift(d)
                visible: d > -0.98 && d < stack.behind
                z: -index
                x: (stack.width - width) / 2; y: d < 0 ? stack.top_ - 90 * d : top0
                width: stack.width * k
                // what the card in front covers is left out, or the glass would show all of them at once
                height: d < 1 ? (stack.height - stack.top_) * (d < 0 ? k : 1) : Math.max(0, stack.top_ - stack.lift(d - 1) - top0)
                clip: d > 0
                opacity: d < 0 ? Math.max(0, 1 + d * 1.25) : d < 1 ? 1 : Math.max(0, 1 - (d - 1) / (stack.behind - 1)) * 0.8
                Rectangle {
                    width: parent.width; height: stack.height - stack.top_; radius: 18
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.42); border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.7)
                    Txt { x: 18; width: parent.width - 36; height: 22; y: 1; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.text2; opacity: card.d > 0.2 && card.height > 17 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } } text: card.snap ? w.when(card.snap.time, false) : "Now"; horizontalAlignment: Text.AlignHCenter }
                    Loader {
                        anchors.fill: parent; anchors.topMargin: 6
                        active: card.visible && card.d < 0.99
                        opacity: card.d > 0 ? 1 - card.d : 1
                        sourceComponent: TmCard {
                            win: w; past: card.index > 0; front: card.index === w.at
                            id: tc
                            onFrontChanged: if (front) w.frontRef.item = tc
                            Component.onCompleted: if (front) w.frontRef.item = tc
                            items: card.index === 0 ? w.today : card.snap.h ? w.trees[card.snap.h] ?? null : null
                            gone: card.index === 0 ? w.today === null && !w.busy : card.snap.h === null
                        }
                    }
                }
            }
        }
        WheelHandler { acceptedModifiers: Qt.ControlModifier; property real sum: 0; onWheel: e => { sum += e.angleDelta.y; if (Math.abs(sum) >= 120) { w.step(sum > 0 ? 1 : -1); sum = 0; } } }
    }
    QtObject { id: front; property var item: null }
    readonly property QtObject frontRef: front
    // ── the timeline: now at the bottom, the past above it ──
    Item {
        id: line
        visible: w.ready
        anchors.right: parent.right; y: 56; width: 170; height: parent.height - y - 74
        readonly property int n: w.snaps.length
        readonly property real pitch: Math.min(26, (height - 24) / Math.max(1, n))
        property real my: -1000
        readonly property int over: my < 0 ? -1 : Math.max(0, Math.min(n, Math.round((height - 12 - my) / pitch)))
        Repeater {
            model: line.n + 1
            Item {
                id: tk
                required property int index
                readonly property bool on: index === w.at
                readonly property bool same: index > 1 && w.snaps[index - 1].h === w.snaps[index - 2].h || index > 0 && w.snaps[index - 1].h === null
                readonly property real near: line.my < 0 ? 0 : Math.exp(-Math.pow((y - line.my) / 30, 2))
                y: line.height - 12 - index * line.pitch; width: line.width; height: 0
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 18; y: -1.5; height: 3; radius: 1.5; width: (tk.on ? 30 : tk.same ? 10 : 18) + 16 * tk.near; Behavior on width { NumberAnimation { duration: Theme.fast } } color: tk.on ? Theme.accent : tk.same ? Theme.text3 : Theme.text2 }
                Txt {
                    readonly property bool wide: line.over < 0 ? tk.on || tk.index === 0 && w.at * line.pitch > 16 || tk.index === line.n && (line.n - w.at) * line.pitch > 16 : tk.index === line.over
                    visible: opacity > 0; opacity: wide ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    anchors.right: parent.right; anchors.rightMargin: 68; y: -9; height: 18; font.pixelSize: 12; font.weight: tk.on ? Font.DemiBold : Font.Medium; color: tk.on ? Theme.accent : Theme.text
                    text: tk.index === 0 ? "Now" : w.when(w.snaps[tk.index - 1].time, false)
                }
            }
        }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onPositionChanged: m => { line.my = m.y; if (pressed) w.at = line.over; } onPressed: m => { line.my = m.y; w.at = line.over; } onExited: line.my = -1000; property real sum: 0; onWheel: e => { sum += e.angleDelta.y; if (Math.abs(sum) >= 120) { w.at = Math.max(0, Math.min(line.n, w.at + (sum > 0 ? 1 : -1))); sum = 0; } } }
    }
    // ── below ──
    Item {
        visible: w.ready
        x: 24; width: parent.width - 48; height: 74; anchors.bottom: parent.bottom
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 1; width: parent.width - 330
            Txt { width: parent.width; font.pixelSize: 15; font.weight: Font.DemiBold; text: w.cur ? w.when(w.cur.time, true) : "Now" }
            Txt { width: parent.width; font.pixelSize: 12; color: Theme.text2; text: { if (!w.cur) return "Go back in time with the arrows or the line at the right."; if (w.pick.length) return w.pick.length === 1 ? "“" + w.pick[0] + "” selected" : w.pick.length + " selected"; if (!w.here) return ""; const a = w.here.filter(e => w.compare(e) === 1).length, b = w.here.filter(e => w.compare(e) === 2).length; return a + b === 0 ? "The same as today" : [a ? a + " not there today" : "", b ? b + " different today" : ""].filter(x => x).join(", "); } }
        }
        Row {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            IconBtn { icon: "keyboard_arrow_up"; size: 24; tip: "Earlier change (Page Up)"; enabled: w.at < w.snaps.length; onClicked: w.step(1) }
            IconBtn { icon: "keyboard_arrow_down"; size: 24; tip: "Later change (Page Down)"; enabled: w.at > 0; onClicked: w.step(-1) }
            Item { width: 6; height: 1 }
            Btn { text: "Look Inside"; enabled: w.pick.length === 1 && w.at > 0; onClicked: { const e = (w.here ?? []).find(y => y[0] === w.pick[0]); if (e) w.enter(e); } }
            Btn { text: w.pick.length || !w.path ? "Restore" : "Restore Folder"; primary: true; enabled: w.at > 0 && !w.busy && w.here !== null && (w.pick.length > 0 || w.path !== ""); onClicked: w.restore() }
        }
    }
    // ── a look at one file, without bringing it back ──
    Rectangle {
        id: look
        property bool open: false
        property var e: null
        property string body: ""
        readonly property bool image: e !== null && /\.(jpe?g|png|webp|gif|bmp|svg|avif)$/i.test(e[0])
        function show(): void {
            const x = (w.here ?? []).find(y => y[0] === w.pick[0]); if (!x || x[1] !== "f" || w.at === 0) return; e = x; body = ""; open = true;
            if (!image) Os.job(["python3", "-c", "import sys\nb=open(sys.argv[1],'rb').read(60000)\nif b'\\0' in b: sys.exit(1)\nsys.stdout.write(b.decode('utf8','replace'))", Sys.local(w.object(x[5]))], (ok, out) => { if (e === x) body = ok ? out : ""; });
        }
        anchors.centerIn: stack; width: stack.width - 60; height: stack.height - 40; radius: 20; z: 5
        color: Theme.sheet; border.width: 1; border.color: Theme.separator
        opacity: open ? 1 : 0; scale: open ? 1 : 0.94; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.med } } Behavior on scale { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; onWheel: {} }
        Txt { x: 20; y: 10; width: parent.width - 220; height: 28; font.weight: Font.DemiBold; text: look.e?.[0] ?? "" }
        Row { anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 8; Btn { text: "Open a Copy"; onClicked: Os.job(["sh", "-c", 'd=$(mktemp -d) && exec python3 "$1" restore "$2" "$3" --to "$d" -- "$4"', "tm", w.py, w.disk.mount, w.cur.id, (w.path ? w.path + "/" : "") + look.e[0]], (ok, out, err) => ok ? Os.open(JSON.parse(out).paths[0]) : w.tell(err)) } IconBtn { icon: "close"; onClicked: look.open = false } }
        Image { visible: look.image; anchors.fill: parent; anchors.margins: 16; anchors.topMargin: 48; fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true; sourceSize: Qt.size(1600, 1200); source: look.image && look.open ? w.object(look.e[5]) : "" }
        Flickable { id: tf; visible: !look.image && look.body !== ""; anchors.fill: parent; anchors.margins: 20; anchors.topMargin: 48; clip: true; contentHeight: tx.implicitHeight; boundsBehavior: Flickable.StopAtBounds; Txt { id: tx; width: tf.width; elide: Text.ElideNone; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; verticalAlignment: Text.AlignTop; font.family: Theme.mono; font.pixelSize: 12; text: look.body } }
        Column { visible: !look.image && look.body === ""; anchors.centerIn: parent; spacing: 6; Image { anchors.horizontalCenter: parent.horizontalCenter; width: 96; height: 96; sourceSize: Qt.size(192, 192); source: look.e ? "image://icon/file:" + encodeURIComponent(look.e[0]) : "" } Txt { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.text2; text: look.e ? Os.bytes(look.e[2]) + ", changed " + w.when(look.e[3] / 1e9, true) : "" } }
    }
    // ── nothing to show ──
    Column {
        visible: !w.ready && !w.busy; anchors.centerIn: parent; spacing: 12; width: 380
        Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "history"; size: 64; color: Theme.text3 }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 18; font.weight: Font.DemiBold; text: w.disk?.mount ? "No backup yet" : w.disk?.set ? "“" + w.disk.name + "” is not connected" : "Time Machine is not set up" }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; lineHeight: 1.15; color: Theme.text2; text: w.disk?.mount ? "The first one is made when you choose Back Up Now." : w.disk?.set ? "Connect the disk to see your backups." : "Choose a disk, and what changes in your home folder is copied to it every hour." }
        Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Time Machine Settings…"; primary: true; onClicked: Os.shell(["shell", "settings", "timemachine"]) }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: toast.running ? 84 : 66; width: note.implicitWidth + sh.width + 38; height: 36; radius: 18; color: Theme.dark ? "#3a3a3e" : "#ffffff"; border.width: 1; border.color: Theme.separator; z: 6
        opacity: toast.running ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
        Txt { id: note; x: 18; height: 36; font.weight: Font.Medium }
        Hover { id: sh; anchors.right: parent.right; anchors.rightMargin: 5; y: 4; width: 100; height: 28; radius: 14; onClicked: Sys.reveal(toast.target); Txt { anchors.centerIn: parent; text: "Show in Files"; color: Theme.accent } }
        Timer { id: toast; property string target: ""; interval: 5000 }
    }
}
