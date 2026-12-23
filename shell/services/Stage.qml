pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// Stage Manager: one app's windows at a time on the desktop, the others wait as small tilted pictures at the left edge.
// Waiting windows live on special:stage. modules/StageStrip.qml draws the strip and the windows on their way.
Singleton {
    id: root
    readonly property bool on: Prefs.stageManager && !Prefs.tiling
    readonly property int ws: Hyprland.focusedWorkspace?.id ?? 1
    property var home: ({})                  // address → the desktop it belongs to
    property var joined: ({})                // address → stage id, for windows put together by hand (else: their app)
    property var order: ({})                 // desktop → stage ids from top to bottom
    readonly property var parked: Windows.all.filter(t => Windows.wsName(t) === "special:stage")
    function stageOf(addr: string, c: string): string { return joined[addr] ?? Apps.idOf(c); }
    function homeOf(t: var): int { return home[t.address] ?? 1; }

    // the strip of this desktop: [{ id, wins }]
    readonly property var groups: {
        if (!on) return [];
        const g = {}, w = ws;
        for (const t of parked) if (homeOf(t) === w) { const id = stageOf(t.address, Windows.cls(t)); (g[id] = g[id] ?? []).push(t); }
        const o = (order[w] ?? []).filter(i => g[i]);
        for (const i in g) if (!o.includes(i)) o.push(i);
        return o.map(i => ({ id: i, wins: g[i].sort((a, b) => Windows.rank(a) - Windows.rank(b)) }));
    }
    readonly property bool busy: on && (groups.length > 0 || flights.length > 0)

    // ── where a picture stands ──
    readonly property int slotH: 152
    readonly property int shownMax: Math.max(1, Math.floor(((Shell.screen?.height ?? 1080) - 190) / slotH))
    function slot(i: int, n: int, w: real, h: real): rect {
        const sh = Shell.screen?.height ?? 1080, m = Math.min(n, shownMax), k = Math.min(138 / Math.max(1, w), 116 / Math.max(1, h)), pw = w * k, ph = h * k;
        return Qt.rect(20, (sh - 60) / 2 - m * slotH / 2 + (Math.min(i, m - 1) + 0.5) * slotH - ph / 2, pw, ph);
    }

    // ── changing the stage ──
    property var flights: []                 // { addr, win, from, to, out }
    property bool flying: false              // the pictures have taken over
    property real t: 0
    function inAir(addr: string): bool { return flights.some(f => f.addr === addr); }
    property var ask: null                   // { ws, id }: wanted, handled when the current flight is over
    // "": whatever has the focus stays, everything else goes
    function show(id: string): void { if (!on) return; ask = { id: id }; if (!flights.length && !snap.running) snap.running = true; }
    function join(id: string): void {        // put a waiting stage together with the one that is up
        const a = Windows.active; if (!a || Windows.isSpecial(a)) return show(id);
        const into = stageOf(a.address, Windows.cls(a)), j = Object.assign({}, joined);
        for (const t of groups.find(g => g.id === id)?.wins ?? []) j[t.address] = into;
        joined = j; show(into);
    }
    Process {
        id: snap
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { root.arrange(JSON.parse(text)); } catch (e) { console.warn("Stage Manager:", e); } } }
    }
    // helpers of other apps (password prompts, file dialogs) join whatever is up
    function guest(c: var): bool { return c.pinned || !c.class || /portal|polkit|zenity|yad|pinentry|picker|portal/i.test(c.class) || /^(Open|Save|Choose|Select)\b.*(File|Folder|As)/i.test(c.title); }
    function arrange(list: var): void {
        const a = ask; ask = null;
        if (!on || !a || flights.length || ws > 100) return;
        const here = list.filter(c => c.workspace.id === ws && c.mapped && !guest(c)), wait = list.filter(c => c.workspace.name === "special:stage" && (home[c.address.slice(2)] ?? 1) === ws);
        if (here.some(c => c.fullscreen >= 2)) return;
        const sid = c => stageOf(c.address.slice(2), c.class);
        const front = here.slice().sort((x, y) => x.focusHistoryID - y.focusHistoryID)[0];
        const id = a.id || (front ? sid(front) : "");
        if (!id) return;
        const gone = here.filter(c => sid(c) !== id), come = wait.filter(c => sid(c) === id);
        // the one that leaves takes the place of the one that comes
        const was = groups.map(g => g.id), next = was.slice(), leave = [];
        for (const c of gone.sort((x, y) => x.focusHistoryID - y.focusHistoryID)) if (!leave.includes(sid(c))) leave.push(sid(c));
        const at = next.indexOf(id);
        const fresh = leave.filter(x => !next.includes(x));
        if (at >= 0) next.splice(at, 1, ...fresh); else next.unshift(...fresh);
        const o = Object.assign({}, order); o[ws] = next; order = o;
        if (gone.length) { const h = Object.assign({}, home); for (const c of gone) h[c.address.slice(2)] = ws; home = h; }
        if (!gone.length && !come.length) { if (front) makeRoom(front, next.length); return; }
        const pic = (c, out) => {
            const addr = c.address.slice(2), win = Windows.all.find(t => t.address === addr), r = Qt.rect(c.at[0], c.at[1], c.size[0], c.size[1]);
            const list = out ? next : was, s = slot(Math.max(0, list.indexOf(sid(c))), list.length, r.width, r.height);
            const full = out ? r : roomy(r, next.length);
            return { addr: addr, win: win, from: out ? full : s, to: out ? s : full, out: out, icon: Apps.icon(Apps.idOf(c.class)) };
        };
        const f = gone.map(c => pic(c, true)).concat(come.sort((x, y) => y.focusHistoryID - x.focusHistoryID).map(c => pic(c, false))).filter(x => x.win);
        if (!f.length) return;
        t = 0; flying = false; flights = f;
        if (Prefs.reduceMotion || !Prefs.animations) { flying = true; leaveNow(); land(); } else giveUp.restart();
    }
    // a window that would cover the strip moves over, if there is space for it
    function roomy(r: rect, n: int): rect {
        const sw = Shell.screen?.width ?? 1920;
        return n > 0 && r.x < 176 && r.width <= sw - 186 ? Qt.rect(176, r.y, r.width, r.height) : r;
    }
    function makeRoom(c: var, n: int): void {
        const r = roomy(Qt.rect(c.at[0], c.at[1], c.size[0], c.size[1]), n);
        if (r.x !== c.at[0]) Hyprland.dispatch(`hl.dsp.window.move({ x = ${Math.round(r.x)}, y = ${Math.round(r.y)}, window = "address:${c.address}" })`);
    }
    // called by the pictures once all of them are there
    function begin(): void { if (flights.length && !flying) { giveUp.stop(); flying = true; go.start(); } }
    Timer { id: giveUp; interval: 300; onTriggered: root.begin() }
    function leaveNow(): void {
        for (const f of flights) { Genie.anim(f.addr, false); if (f.out) Hyprland.dispatch(`hl.dsp.window.move({ window = "address:0x${f.addr}", workspace = "special:stage", follow = false })`); }
    }
    function land(): void {
        const s = Quickshell.screens[0];
        for (const f of flights) if (!f.out) {
            Hyprland.dispatch(`hl.dsp.window.move({ window = "address:0x${f.addr}", workspace = ${ws}, follow = false })`);
            Hyprland.dispatch(`hl.dsp.window.move({ x = ${Math.round(f.to.x)}, y = ${Math.round(f.to.y)}, window = "address:0x${f.addr}" })`);
        }
        const last = flights.filter(f => !f.out).pop();
        if (last) Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${last.addr}" })`);
        over.restart();
    }
    Timer {
        id: over; interval: 90
        onTriggered: { for (const f of root.flights) Genie.anim(f.addr, true); root.flights = []; root.flying = false; if (root.ask) snap.running = true; }
    }
    SequentialAnimation {
        id: go
        PauseAnimation { duration: 34 }
        ScriptAction { script: root.leaveNow() }
        NumberAnimation { target: root; property: "t"; from: 0; to: 1; duration: 420; easing.type: Easing.InOutCubic }
        ScriptAction { script: root.land() }
    }

    // ── when ──
    readonly property string activeAddr: Windows.active && !Windows.isSpecial(Windows.active) ? Windows.active.address : ""
    onActiveAddrChanged: if (on && activeAddr) settle.restart()
    onWsChanged: if (on) settle.restart()
    Timer { id: settle; interval: 60; onTriggered: root.show("") }
    onOnChanged: if (on) settle.restart(); else release()
    // everything goes back to its desktop
    function release(): void {
        for (const t of parked) Hyprland.dispatch(`hl.dsp.window.move({ window = "address:0x${t.address}", workspace = ${homeOf(t)}, follow = false })`);
        home = ({}); joined = ({}); order = ({}); flights = []; flying = false;
    }
    // left over from before the shell was restarted
    Timer { interval: 1500; running: Prefs.loaded; onTriggered: if (!root.on && root.parked.length) root.release() }
}
