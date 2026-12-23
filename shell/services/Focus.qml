pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Focus: Do Not Disturb, Work, Sleep and so on. One at a time, by hand (perhaps for an hour), by the clock, or while something is
// full screen. While one is on, banners stay away except from the apps it lets through; everything waits in Notification Centre.
// mode: { id, name, icon, color, allow: [names or desktop ids], on, days: [1 Mon … 7 Sun], from: minutes, to: minutes, full, dark, warm }
Singleton {
    id: root
    readonly property var modes: Prefs.focusModes
    readonly property var mode: modes.find(m => m.id === Prefs.focus) ?? null
    readonly property bool on: mode !== null
    readonly property string icon: mode?.icon ?? "dark_mode"
    property int missed: 0
    property date now: new Date()
    signal changed(var mode, int missed)

    function get(id: string): var { return modes.find(m => m.id === id) ?? null; }
    function edit(id: string, o: var): void { Prefs.focusModes = modes.map(m => m.id === id ? Object.assign({}, m, o) : m); Qt.callLater(tick); }
    function add(name: string): string {
        const id = "f" + Date.now().toString(36), pick = [["star", "#ff9f0a"], ["bolt", "#30d158"], ["menu_book", "#bf5af2"], ["fitness_center", "#ff375f"], ["palette", "#64d2ff"]][modes.length % 5];
        Prefs.focusModes = modes.concat([{ id: id, name: name.trim(), icon: pick[0], color: pick[1], allow: [], on: false, days: [1, 2, 3, 4, 5], from: 540, to: 1020, full: false, dark: false, warm: false }]); return id;
    }
    function remove(id: string): void { if (Prefs.focus === id) set("", 0, "me"); Prefs.focusModes = modes.filter(m => m.id !== id); }

    // the running window of a schedule: { s, e } in ms
    function span(m: var, t: date): var {
        if (!m?.on || !m.days?.length || m.from === m.to) return null;
        for (const back of [0, 1]) {
            const d = new Date(t.getFullYear(), t.getMonth(), t.getDate() - back);
            if (!m.days.includes(d.getDay() || 7)) continue;
            const s = +new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, m.from), e = +new Date(d.getFullYear(), d.getMonth(), d.getDate() + (m.to <= m.from ? 1 : 0), 0, m.to);
            if (+t >= s && +t < e) return { s: s, e: e };
        }
        return null;
    }
    function set(id: string, until: real, by: string): void {
        if (id === Prefs.focus) { Prefs.focusUntil = until; Prefs.focusBy = by; return; }
        const old = mode, w = old ? span(old, new Date()) : null;
        if (by === "me" && w) Prefs.focusSkip = old.id + ":" + w.s;          // switched off by hand: not again before the next time
        if (by === "me" && old?.full && Windows.fullscreen) skipFull = true;
        const back = old ? Prefs.focusBack : [];
        const m = get(id), did = [];
        for (const b of back) if (!m?.[b]) { if (b === "dark") Prefs.dark = false; else Shell.setNightShift(false); }
        if (m?.dark && (!Prefs.dark || back.includes("dark"))) { Prefs.dark = true; did.push("dark"); }
        if (m?.warm && (!Prefs.nightShift || back.includes("warm"))) { Shell.setNightShift(true); did.push("warm"); }
        Prefs.focusBack = did; Prefs.focusUntil = until; Prefs.focusBy = by; Prefs.focus = m ? id : ""; if (m) Prefs.focusLast = id;
        changed(m, missed); missed = 0;
    }
    function toggle(): void { set(on ? "" : (get(Prefs.focusLast) ? Prefs.focusLast : "dnd"), 0, "me"); }
    function later(what: string): real {                                     // "hour", "evening", "morning"
        const d = new Date();
        if (what === "hour") return +d + 36e5;
        if (what === "evening") return +new Date(d.getFullYear(), d.getMonth(), d.getDate(), 19, 0);
        return +new Date(d.getFullYear(), d.getMonth(), d.getDate() + (d.getHours() < 5 ? 0 : 1), 8, 0);
    }
    function clock(ms: real): string { return Qt.formatTime(new Date(ms), Prefs.clock24h ? "HH:mm" : "h:mm AP"); }
    function mins(n: int): string { return Qt.formatTime(new Date(2000, 0, 1, 0, n), Prefs.clock24h ? "HH:mm" : "h:mm AP"); }
    readonly property string sub: !on ? "" : Prefs.focusUntil > 0 ? "Until " + (Prefs.focusUntil - Date.now() > 72e6 ? "tomorrow, " : "") + clock(Prefs.focusUntil) : Prefs.focusBy === "full" ? "While full screen" : "On"
    function plan(m: var): string {
        if (!m.on) return m.full ? "While an app is full screen" : "";
        const D = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"], k = [...m.days].sort().join("");
        return (k === "1234567" ? "Every day" : k === "12345" ? "Weekdays" : k === "67" ? "Weekends" : [...m.days].sort().map(d => D[d - 1]).join(", ")) + ", " + mins(m.from) + " – " + mins(m.to) + (m.full ? ", and full screen" : "");
    }
    function lets(app: string, entry: string): bool {
        if (!on) return true;
        const e = entry ? DesktopEntries.byId(entry.replace(/\.desktop$/, "")) : null, names = [app, entry, e?.id, e?.name, e ? Apps.label(e) : ""].filter(x => x).map(x => x.toLowerCase().replace(/\.desktop$/, ""));
        return (mode.allow ?? []).some(a => names.includes(a.toLowerCase()));
    }

    property bool skipFull: false
    readonly property bool full: Windows.fullscreen
    onFullChanged: { skipFull = false; calm.restart(); }
    Timer { id: calm; interval: 1500; onTriggered: root.tick() }             // not for a moment between two windows
    readonly property bool ready: Prefs.loaded
    onReadyChanged: if (ready) { if (Prefs.dnd && !Prefs.focus) Prefs.focus = "dnd"; Prefs.dnd = false; tick(); }
    Component.onCompleted: if (ready) tick()
    Timer { interval: 15000; repeat: true; running: root.ready; onTriggered: root.tick() }
    function tick(): void {
        if (!ready) return;
        now = new Date();
        const t = +now;
        if (on && Prefs.focusUntil > 0 && t >= Prefs.focusUntil) set("", 0, "time");
        if (on && Prefs.focusBy === "time") { const w = span(mode, now); if (!w) set("", 0, "time"); else if (w.e !== Prefs.focusUntil) Prefs.focusUntil = w.e; }
        if (on && Prefs.focusBy === "full" && (!full || !mode.full)) set("", 0, "full");
        if (on) return;
        for (const m of modes) { const w = span(m, now); if (w && Prefs.focusSkip !== m.id + ":" + w.s) { set(m.id, w.e, "time"); return; } }
        const f = full && !skipFull ? modes.find(m => m.full) : null;
        if (f) set(f.id, 0, "full");
    }
    IpcHandler {
        target: "focus"
        function set(id: string): string { if (id !== "off" && !root.get(id)) return "no such focus: " + root.modes.map(m => m.id).join(" "); root.set(id === "off" ? "" : id, 0, "me"); return root.state(); }
        function state(): string { return root.state(); }
        function toggle(): void { root.toggle(); }
        function tick(): void { root.tick(); }
    }
    function state(): string { return on ? mode.id + " · " + sub + " · " + Prefs.focusBy : "off"; }
}
