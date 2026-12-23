pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "when.js" as When

// One list of reminders for the widget and Spotlight, in one file. The ringer (rice-suite clock --daemon) reads the same file and
// sends the notification when one is due, and writes `tick` when "Mark as Done" is pressed there.
// item: { id, title, due (ms, 0 = none), allDay, freq, interval, byDay, done (ms, 0 = open) }
Singleton {
    id: root
    readonly property string dir: Quickshell.env("MACOS_STATE") || Quickshell.env("HOME") + "/.local/share/rice"
    property var items: []
    property bool loaded: false
    readonly property var open: items.map((i, n) => [i, n]).filter(x => !x[0].done).sort((a, b) => (a[0].due || 9e15) - (b[0].due || 9e15) || a[1] - b[1]).map(x => x[0])
    property date now: new Date()
    Timer { interval: 30000; repeat: true; running: root.open.some(i => i.due); onTriggered: root.now = new Date() }

    function parse(t: string): var { return When.parse(t, new Date(), !/^en_US|^C$/.test(Qt.locale().name)); }
    function say(r: var, point: bool): string { return When.tell(r, Prefs.clock24h, point); }
    function up(t: string): string { return t ? t[0].toUpperCase() + t.slice(1) : t; }
    function add(text: string): void { if (text.trim()) put(parse(text), text); }
    function put(r: var, text: string): void {
        save(items.concat([{ id: Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36), title: up(r.title || text.trim()), due: r.start ? +r.start : 0, allDay: r.allDay, freq: r.freq, interval: r.interval, byDay: r.byDay, done: 0 }]));
    }
    function adopt(list: var): void { save(items.concat(list.map((t, i) => ({ id: Date.now().toString(36) + i, title: String(t), due: 0, allDay: false, freq: "", interval: 1, byDay: [], done: 0 })))); }   // the widget's old plain list
    function due(i: var): string { now; return i.due ? When.tell({ start: new Date(i.due), end: new Date(i.due), allDay: i.allDay, freq: i.freq, interval: i.interval, byDay: i.byDay ?? [], place: "" }, Prefs.clock24h, true) : ""; }
    function late(i: var): bool { return i.due > 0 && (i.allDay ? i.due + 864e5 : i.due) < +now; }
    function finish(i: var): var {
        if (!i.freq || !i.due) return Object.assign({}, i, { done: Date.now(), tick: undefined });
        const d = new Date(i.due), n = i.interval || 1; let g = 0;
        do {
            if (i.byDay?.length) { do d.setDate(d.getDate() + 1); while (!i.byDay.includes(d.getDay() || 7)); if (n > 1 && (d.getDay() || 7) === i.byDay[0]) d.setDate(d.getDate() + 7 * (n - 1)); }
            else if (i.freq === "daily") d.setDate(d.getDate() + n); else if (i.freq === "weekly") d.setDate(d.getDate() + 7 * n);
            else { const day = d.getDate(); d.setDate(1); d.setMonth(d.getMonth() + (i.freq === "yearly" ? 12 : 1) * n); d.setDate(Math.min(day, new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate())); }
        } while (+d <= Date.now() && ++g < 5000);
        return Object.assign({}, i, { due: +d, tick: undefined });
    }
    function complete(id: string): void { save(items.map(i => i.id === id ? finish(i) : i)); }
    function remove(id: string): void { save(items.filter(i => i.id !== id)); }
    function save(l: var): void { items = l.filter(i => !i.done || Date.now() - i.done < 30 * 864e5); file.setText(JSON.stringify({ items: items }, null, 1)); }

    FileView {
        id: file
        path: root.dir + "/reminders.json"
        watchChanges: true; atomicWrites: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const l = JSON.parse(text()).items ?? []; root.items = l; root.loaded = true; if (l.some(i => i.tick)) root.save(l.map(i => i.tick ? root.finish(i) : i)); } catch (e) {} }
        onLoadFailed: { root.loaded = true; Quickshell.execDetached(["mkdir", "-p", root.dir]); }
    }
    IpcHandler { target: "reminders"; function add(t: string): void { root.add(t); } function list(): string { return JSON.stringify(root.open); } function complete(id: string): void { root.complete(id); } }
}
