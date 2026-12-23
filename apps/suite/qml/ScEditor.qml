import QtQuick
import Kit
import "."
// The actions of one shortcut, and all there are at the right. Dragged about, or clicked in.
Item {
    id: ed
    property var win
    property var sc: ({ id: "", name: "", steps: [] })
    property var steps: ({})                 // by key; the order is in `order`
    property int rev: 0
    property int count_: 0
    property var past: []
    property bool own: false
    readonly property color link: Theme.dark ? Qt.lighter(Theme.accent, 1.25) : Qt.darker(Theme.accent, 1.1)
    readonly property real fieldMax: Math.max(120, stage.width - 150)
    readonly property alias stage: stage
    property alias name: nm
    signal back
    signal saved(var sc)
    ListModel { id: order }
    readonly property var depths: { rev; const r = []; let d = 0; for (let i = 0; i < order.count; i++) { const s = steps[order.get(i).u], t = s?.t; if (t === "end" || t === "else") d = Math.max(0, d - 1); r.push(d); if (t === "else" || win.kinds[t]?.block) d++; } return r; }
    // ── the shortcut in and out ──
    function start(s: var): void { past = []; sc = s; fill(s.steps); nm.text = s.name; runAt = -1; runState = ""; result = null; q.text = ""; list.contentY = 0; }
    function fill(l: var): void { order.clear(); const m = {}; for (const x of l) { const u = "k" + count_++; m[u] = Object.assign({}, x); order.append({ u: u }); } steps = m; rev++; }
    function out(): var { const r = []; for (let i = 0; i < order.count; i++) r.push(steps[order.get(i).u]); return r; }
    function keep(): void { const j = JSON.stringify(out()); if (past[past.length - 1] !== j) past = past.concat([j]).slice(-60); }
    function store(): void { rev++; later.restart(); }
    readonly property alias pending: later.running
    Timer { id: later; interval: 500; onTriggered: ed.flush() }
    function flush(): void { later.stop(); if (!sc.id) return; sc = Object.assign({}, sc, { name: nm.text.trim() || "Shortcut", steps: JSON.parse(JSON.stringify(out())) }); saved(sc); }
    function change(u: string, k: string, v: var): void { if (steps[u]?.[k] === v) return; if (!typing.running) keep(); typing.restart(); steps[u][k] = v; if (k === "op" || k === "name") rev++; store_(); }
    function store_(): void { rev++; later.restart(); }
    Timer { id: typing; interval: 1200 }
    function undo(): void { if (!past.length) return; const j = past[past.length - 1]; past = past.slice(0, -1); fill(JSON.parse(j)); later.restart(); }
    function leave(): void { keys.forceActiveFocus(); }
    function index(u: string): int { for (let i = 0; i < order.count; i++) if (order.get(i).u === u) return i; return -1; }
    // the matching end of a block that starts at i
    function endOf(i: int): int { let d = 0; for (let k = i; k < order.count; k++) { const t = steps[order.get(k).u].t; if (win.kinds[t]?.block) d++; else if (t === "end" && --d === 0) return k; } return i; }
    function sound(l: var): bool { const st = []; for (const u of l) { const t = steps[u].t; if (win.kinds[t]?.block) st.push([t, false]); else if (t === "else") { const x = st[st.length - 1]; if (!x || x[0] !== "if" || x[1]) return false; x[1] = true; } else if (t === "end" && !st.pop()) return false; } return st.length === 0; }
    function add(t: string, at: int): void {
        keep(); const d = win.kinds[t]; let i = at < 0 ? order.count : at; const m = Object.assign({}, steps), l = [t].concat(d.block === "if" ? ["else", "end"] : d.block ? ["end"] : []);
        const first = i; for (const x of l) { const u = "k" + count_++, o = { t: x }; for (const p of win.kinds[x].p) o[p.k] = p.def; m[u] = o; steps = m; order.insert(i++, { u: u }); }
        store(); if (at < 0) Qt.callLater(() => list.positionViewAtIndex(first, ListView.Contain));
    }
    function remove(u: string, all: bool): void {
        keep(); const i = index(u), t = steps[u].t, e = endOf(i);
        if (win.kinds[t]?.block) {
            if (all) order.remove(i, e - i + 1);
            else { let d = 0; for (let k = e; k >= i; k--) { const x = steps[order.get(k).u].t; if (x === "end") d++; else if (win.kinds[x]?.block) d--; if (k === e || k === i || x === "else" && d === 1) order.remove(k); } }
        } else order.remove(i);
        store();
    }
    function stepMenu(u: string): void {
        const i = index(u), t = steps[u].t, b = !!win.kinds[t]?.block, e = endOf(i), els = b && t === "if" && !Array.from({ length: e - i }, (_, k) => i + k).some(k => steps[order.get(k).u].t === "else" && depths[k] === depths[i]);
        win.menu.popup([t !== "end" && t !== "else" ? { text: "Duplicate", icon: "content_copy", action: () => { keep(); const m = Object.assign({}, steps); let at = e + 1; for (let k = i; k <= e; k++) { const n = "k" + count_++; m[n] = Object.assign({}, steps[order.get(k).u]); order.insert(at++, { u: n }); } steps = m; store(); } } : null,
            els ? { text: "Add “Otherwise”", icon: "alt_route", action: () => { keep(); const n = "k" + count_++, m = Object.assign({}, steps); m[n] = { t: "else" }; steps = m; order.insert(e, { u: n }); store(); } } : null,
            t !== "end" ? { text: b ? "Remove, Keep What Is Inside" : "Remove", icon: "close", action: () => remove(u, false) } : null, b ? { text: "Remove with Everything Inside", icon: "delete", danger: true, action: () => remove(u, true) } : null].filter(x => x).concat(t === "end" ? [{ text: "Goes away with its beginning", enabled: false }] : []));
    }
    function tokens(): var {
        const v = []; for (const u in steps) if (steps[u].t === "var" && steps[u].name && !v.includes(steps[u].name)) v.push(steps[u].name);
        const l = [["Result", "The result so far", "arrow_upward"], ["Input", "What the shortcut was given", "input"], ["Clipboard", "Clipboard", "content_paste"], ["Date", "Today’s date", "calendar_today"], ["Time", "The time", "schedule"], ["Name", "Name of the file", "badge"]];
        if (Object.values(steps).some(s => ["each", "repeat"].includes(s.t))) l.push(["Item", "Current item", "low_priority"], ["Number", "Number of the round", "tag"]);
        return l.concat(v.map(x => [x, x, "data_object"]));
    }
    // ── running ──
    property int runAt: -1
    property string runState: ""             // "run", "bad"
    property string runNote: ""
    property var result: null
    readonly property bool running: win.busy[sc.id] === true
    function play(): void { if (running) return win.stop(sc.id); flush(); runAt = -1; runState = ""; result = null; win.play(sc.id, (ok, out, err, st) => { runAt = -1; if (ok) { result = out; return; } if (err) { runNote = err; runState = "bad"; runAt = st?.step ?? 0; list.positionViewAtIndex(runAt, ListView.Contain); } }); }
    Connections { target: ed.win; function onStepped(id, n) { if (id === ed.sc.id) { ed.runState = "run"; ed.runAt = n; } } }
    // ── dragging: a step (held: its key) or a new one (held: "+type") ──
    property string held: ""
    property int from: -1
    property int span: 1
    property int slot: -1
    property real grabY: 0
    function lift(item: var, py: real, p: point): void {
        if (held === "") { from = index(item.u); const t = steps[item.u].t; if (t === "end") return; held = item.u; span = win.kinds[t]?.block ? endOf(from) - from + 1 : 1; grabY = py; ghost.x = list.x; ghost.width = list.width; }
        hover(p);
    }
    function liftNew(t: string, p: point): void { if (held === "") { held = "+" + t; from = -1; span = 0; grabY = 20; ghost.width = Math.min(330, list.width); } ghost.x = Math.min(p.x - 60, stage.width - 60); hover(p); }
    function hover(p: point): void {
        ghost.y = p.y - grabY; const y = p.y - list.y + list.contentY; let k = order.count;
        if (p.x > stage.width + 20 || p.x < 0) { slot = -1; edge.dy = 0; return; }
        for (let i = 0; i < order.count; i++) { const it = list.itemAtIndex(i); if (it && y < it.y + it.height / 2) { k = i; break; } if (!it && y < 0) { k = 0; break; } }
        if (from >= 0 && k > from && k < from + span) k = from;
        slot = k; edge.dy = p.y < list.y + 40 ? -9 : p.y > list.y + list.height - 40 ? 9 : 0;
    }
    Timer { id: edge; property real dy: 0; interval: 16; repeat: true; running: ed.held !== "" && dy !== 0; onTriggered: list.contentY = Math.max(0, Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + dy)) }
    function drop(): void {
        const h = held, k = slot, f = from, n = span; put(); if (!h || k < 0) return;
        if (h[0] === "+") return add(h.slice(1), k);
        const to = k > f ? k - n : k; if (to === f) return;
        const l = []; for (let i = 0; i < order.count; i++) l.push(order.get(i).u);
        const m = l.splice(f, n); l.splice(to, 0, ...m); if (!sound(l)) return win.say("“Otherwise” has to stay inside its “If”");
        keep(); order.move(f, to, n); store();
    }
    function put(): void { held = ""; slot = -1; from = -1; edge.dy = 0; }

    Item { id: keys; focus: ed.visible; Keys.onPressed: e => { if (e.matches(StandardKey.Undo)) ed.undo(); else if (e.key === Qt.Key_Escape) { if (ed.held) ed.put(); else ed.back(); } else return; e.accepted = true; } }
    Shortcut { sequence: "Ctrl+R"; enabled: ed.visible; onActivated: ed.play() }
    // ── top ──
    Row {
        x: 92; y: 10; spacing: 8; height: 28; z: 3
        IconBtn { icon: "arrow_back"; tip: "All Shortcuts"; onClicked: ed.back() }
        Hover { id: badge; width: 28; height: 28; radius: 8; color: ed.sc.color ?? Theme.accent; tip: "Colour and symbol"; onClicked: look.open = true; Sym { anchors.centerIn: parent; text: ed.sc.icon ?? "bolt"; size: 18; fill: 1; color: "white" } }
        TextInput { id: nm; height: 28; width: Math.max(80, Math.min(330, contentWidth + 8)); verticalAlignment: TextInput.AlignVCenter; color: Theme.text; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold; selectByMouse: true; selectionColor: Theme.accent; clip: true; maximumLength: 60; onTextEdited: later.restart(); onAccepted: ed.leave(); Keys.onEscapePressed: ed.leave(); HoverHandler { cursorShape: Qt.IBeamCursor } }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 14; y: 10; spacing: 8; z: 3
        IconBtn { icon: "undo"; tip: "Undo (Ctrl Z)"; enabled: ed.past.length > 0; onClicked: ed.undo() }
        IconBtn { icon: "more_horiz"; tip: "More"; onClicked: ed.win.cardMenu(ed.sc, true) }
        Btn { text: ed.running ? "Stop" : "Run"; primary: !ed.running; onClicked: ed.play() }
    }
    // ── the steps ──
    Item {
        id: stage
        width: parent.width - lib.width; height: parent.height
        ListView {
            id: list
            x: 24; y: 58; width: parent.width - 48; height: parent.height - y; clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds; bottomMargin: 24; cacheBuffer: 4000; reuseItems: false
            model: order
            delegate: ScStep { required property int index; required property var model; width: list.width; ed: ed_; u: model.u; n: index; readonly property var ed_: list.ed_; opacity: ed.held !== "" && ed.from >= 0 && index >= ed.from && index < ed.from + ed.span ? 0.25 : 1; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
            readonly property var ed_: ed
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.med } NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Theme.med; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } NumberAnimation { property: "scale"; to: 0.94; duration: Theme.fast } }
            move: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutCubic } }
            displaced: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutCubic } NumberAnimation { properties: "opacity,scale"; to: 1; duration: Theme.fast } }
            footer: Item {
                width: list.width; height: ed.result !== null ? rb.height + 16 : 0
                Rectangle { id: rb; visible: ed.result !== null; y: 10; width: parent.width; height: Math.min(200, rt.implicitHeight + 40); radius: 14; color: "transparent"; border.width: 1; border.color: Theme.separator; clip: true
                    Row { x: 14; y: 8; spacing: 6; Sym { text: "check_circle"; fill: 1; size: 16; color: Theme.green } Txt { height: 18; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.text2; text: ed.result ? "Result" : "Finished" } }
                    TextEdit { id: rt; x: 14; y: 30; width: parent.width - 28; readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; text: (ed.result ?? "").slice(0, 3000); color: Theme.text; font.family: Theme.font; font.pixelSize: 13; visible: text !== "" } }
            }
        }
        ScrollBar { flick: list }
        Column { visible: order.count === 0 && ed.held === ""; anchors.centerIn: parent; spacing: 8; width: 300; Sym { anchors.horizontalCenter: parent.horizontalCenter; text: "add_box"; size: 46; color: Theme.text3 } Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.text2; text: "Click an action at the right, or drag it here.\nThey run from top to bottom, and each gives its result to the next." } }
        Rectangle {
            visible: ed.slot >= 0; height: 3; radius: 1.5; color: Theme.accent; z: 4; x: list.x + 4; width: list.width - 8
            y: { ed.rev; const i = Math.min(ed.slot, order.count - 1), it = i >= 0 ? list.itemAtIndex(i) : null; return list.y + (it ? (ed.slot >= order.count ? it.y + it.height + 3 : it.y - 5.500) - list.contentY : 6); }
            Behavior on y { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        }
        Item {
            id: ghost
            visible: ed.held !== ""; z: 10; height: 50; rotation: visible ? -0.6 : 0
            Loader { width: parent.width; active: ed.held !== "" && ed.held[0] !== "+"; sourceComponent: ScStep { ghost: true; width: ghost.width; ed: list.ed_; u: ed.held; n: -1 } }
            Rectangle { visible: ed.held[0] === "+"; width: parent.width; height: 44; radius: 14; color: Theme.sheet; border.width: 1; border.color: Theme.separator; readonly property var d: ed.win.kinds[ed.held.slice(1)] ?? ({}); Rectangle { x: 10; y: 9; width: 26; height: 26; radius: 7; color: parent.d.color ?? "gray"; Sym { anchors.centerIn: parent; text: parent.parent.d.icon ?? ""; size: 17; fill: 1; color: "white" } } Txt { x: 46; height: 44; text: parent.d.name ?? ""; font.weight: Font.Medium } }
        }
    }
    // ── what there is ──
    Item {
        id: lib
        anchors.right: parent.right; width: 262; height: parent.height
        Rectangle { width: 1; height: parent.height; color: Theme.separator }
        Field { id: q; x: 14; y: 54; width: parent.width - 28; icon: "search"; placeholder: "Search actions"; clearable: true; onEscaped: ed.leave(); onAccepted: { const f = lv.model.find(m => !m.head); if (f) ed.add(f.t, -1); } }
        ListView {
            id: lv
            x: 8; y: 90; width: parent.width - 16; height: parent.height - y; clip: true; boundsBehavior: Flickable.StopAtBounds; bottomMargin: 12
            model: { const f = q.text.trim().toLowerCase(), r = []; let c = ""; for (const x of ed.win.catalog) { if (x.hidden || f && !(x.name + " " + x.say + " " + x.cat).toLowerCase().includes(f)) continue; if (x.cat !== c) { c = x.cat; r.push({ head: c }); } r.push(x); } return r; }
            delegate: Item {
                id: li
                required property var modelData
                width: lv.width; height: modelData.head ? 32 : 36
                Txt { visible: !!li.modelData.head; x: 10; y: 10; height: 18; text: li.modelData.head ?? ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.text2 }
                Rectangle { visible: !li.modelData.head; anchors.fill: parent; radius: 10; color: lm.pressed ? Theme.fillPress : lm.containsMouse ? Theme.fillHover : "transparent"; Rectangle { x: 7; y: 6; width: 24; height: 24; radius: 6.500; color: li.modelData.color ?? "gray"; Sym { anchors.centerIn: parent; text: li.modelData.icon ?? ""; size: 16; fill: 1; color: "white" } } Txt { x: 40; width: parent.width - 48; height: 36; text: li.modelData.name ?? "" } }
                MouseArea { id: lm; anchors.fill: parent; enabled: !li.modelData.head; hoverEnabled: true; preventStealing: ed.held !== ""; property point p0; onPressed: m => p0 = Qt.point(m.x, m.y); onPositionChanged: m => { if (pressed && (ed.held !== "" || Math.abs(m.x - p0.x) > 8)) { preventStealing = true; ed.liftNew(li.modelData.t, mapToItem(stage, m.x, m.y)); } } onReleased: { preventStealing = false; if (ed.held !== "") ed.drop(); else if (containsMouse) ed.add(li.modelData.t, -1); } onCanceled: { preventStealing = false; ed.put(); } }
                Tip { on: lm.containsMouse && !lm.pressed && !!li.modelData.out; text: "Gives " + (li.modelData.out ?? "") }
            }
        }
        ScrollBar { flick: lv }
    }
    Sheet {
        id: look
        w: 372; title: "Colour and Symbol"
        Row { spacing: 5.7; Repeater { model: ed.win.colors; Rectangle { required property string modelData; width: 25; height: 25; radius: 13; color: modelData; border.width: ed.sc.color === modelData ? 3 : 0; border.color: Theme.text; MouseArea { anchors.fill: parent; onClicked: { ed.sc = Object.assign({}, ed.sc, { color: parent.modelData }); ed.flush(); } } } } }
        Grid { columns: 8; spacing: 4; Repeater { model: ed.win.symbols; Hover { required property string modelData; width: 38; height: 36; radius: 9; active: ed.sc.icon === modelData; activeColor: ed.sc.color ?? Theme.accent; onClicked: { ed.sc = Object.assign({}, ed.sc, { icon: modelData }); ed.flush(); } Sym { anchors.centerIn: parent; text: parent.modelData; size: 21; fill: 1; color: parent.active ? "white" : Theme.text } } } }
        Btn { anchors.right: parent.right; text: "Done"; primary: true; onClicked: look.open = false }
    }
}
