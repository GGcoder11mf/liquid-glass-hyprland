pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shortcuts and automations: the app writes them, scripts/shortcuts.py runs them; here they are found (Spotlight, menu bar) and
// what automations wait for is noticed.
Singleton {
    id: root
    readonly property string py: Quickshell.shellPath("../scripts/shortcuts.py")
    readonly property string app: Quickshell.env("RICE_SUITE") || Quickshell.env("HOME") + "/.local/bin/rice-suite"
    property var list: []                    // { id, name, icon, color, bar, steps }
    property var auto: []                    // { id, type, sc, on, value, at, days }
    readonly property var bar: list.filter(s => s.bar)
    property bool loaded: false
    FileView {
        path: Quickshell.env("RICE_SHORTCUTS") || Quickshell.env("HOME") + "/.local/share/rice/shortcuts.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const d = JSON.parse(text()); root.list = d.list ?? []; root.auto = (d.auto ?? []).filter(a => a.on !== false && root.list.some(s => s.id === a.sc)); } catch (e) {} root.loaded = true; }
        onLoadFailed: root.loaded = true
    }
    function run(id: string): void { Quickshell.execDetached(["python3", py, "run", id]); }
    function open(id: string): void { Shell.closeAll(); Quickshell.execDetached([app, "shortcuts"].concat(id ? [id] : [])); }
    readonly property var menu: bar.map(s => ({ text: s.name, icon: s.icon, action: () => root.run(s.id) })).concat([{ sep: true }, { text: "Open Shortcuts…", icon: "layers", action: () => root.open("") }])

    // ── what automations wait for ──
    readonly property var kinds: auto.map(a => a.type)
    function wants(t: string): bool { return kinds.includes(t); }
    function fire(t: string, v: string): void { if (wants(t)) Quickshell.execDetached(["python3", py, "trigger", t, v]); }
    SystemClock { id: clk; enabled: root.wants("time"); precision: SystemClock.Minutes; onMinutesChanged: root.tick() }
    property string last: ""
    function tick(): void { const n = Qt.formatTime(clk.date, "HH:mm"), at = Qt.formatDate(clk.date, "yyyy-MM-dd ") + n; if (at === last) return; last = at; if (auto.some(a => a.type === "time" && a.at === n)) fire("time", n); }
    // known before anything counts as new
    property bool calm: false
    Timer { interval: 4000; running: true; onTriggered: { root.apps = root.running; root.bts = root.devices; root.net = root.joined; root.calm = true; } }
    readonly property bool locked: Shell.locked
    onLockedChanged: if (calm) fire(locked ? "lock" : "unlock", "")
    readonly property bool full: Windows.fullscreen
    onFullChanged: if (calm && full) fire("full", "")
    Connections { target: Focus; function onChanged(mode: var, missed: int): void { root.fire("focus", mode?.id ?? "off"); } }
    property var apps: []
    readonly property var running: wants("app.open") || wants("app.quit") ? [...new Set(Windows.all.map(t => { const c = Windows.cls(t); return (Apps.idOf(c) || c).replace(/\.desktop$/, ""); }).filter(x => x))] : []
    onRunningChanged: Qt.callLater(seeApps)
    function seeApps(): void { const was = apps, n = running; apps = n; if (!calm) return; for (const a of n) if (!was.includes(a)) fire("app.open", a); for (const a of was) if (!n.includes(a)) fire("app.quit", a); }
    property var bts: []
    readonly property var devices: Bt.connected.map(d => d.address)
    onDevicesChanged: { const was = bts; bts = devices; if (calm) for (const a of devices) if (!was.includes(a)) fire("bt", a); }
    property string net: ""
    readonly property string joined: Net.wired ? Net.wiredName : Net.networks.find(n => n.active)?.ssid ?? ""
    onJoinedChanged: { const was = net; net = joined; if (calm && joined && joined !== was) fire("wifi", joined); }
    // folders and disks: one inotify for all
    readonly property var dirs: [...new Set(auto.filter(a => a.type === "file" && a.value).map(a => a.value))]
    readonly property string media: "/run/media/" + Quickshell.env("USER")
    property var seen: ({})
    Process {
        id: ino
        command: ["sh", "-c", 'm=$1; shift; for d; do [ -d "$d" ] && set -- "$@" "$d"; shift; done; [ -n "$m" ] && mkdir -p "$m" 2>/dev/null; [ -n "$m" ] && [ -d "$m" ] && set -- "$@" "$m"; [ $# -gt 0 ] && exec inotifywait -mq -e close_write,moved_to,create --format "%e|%w%f" -- "$@"', "watch", root.wants("disk") ? root.media : ""].concat(root.dirs)
        stdout: SplitParser {
            onRead: l => {
                const i = l.indexOf("|"), e = l.slice(0, i), f = l.slice(i + 1), n = f.slice(f.lastIndexOf("/") + 1), d = f.slice(0, f.lastIndexOf("/"));
                if (d === root.media) { if (e.includes("CREATE") && e.includes("ISDIR")) disk.restart(); return; }
                if (e.includes("CREATE") && !e.includes("ISDIR") || n.startsWith(".") || /\.(part|crdownload|tmp|new|download)$/i.test(n)) return;
                const t = Date.now(); if (t - (root.seen[f] ?? 0) < 4000) return;
                root.seen[f] = t; root.fire("file", f);
            }
        }
    }
    // started by hand: a binding would start it before it has been told its folders
    readonly property string watched: (wants("disk") ? media : "") + "\n" + dirs.join("\n")
    onWatchedChanged: { ino.running = false; again.restart(); }
    Timer { id: again; interval: 300; onTriggered: ino.running = root.watched.trim() !== "" }
    Timer { id: disk; interval: 1500; onTriggered: root.fire("disk", "") }

    IpcHandler {
        target: "shortcuts"
        function control(id: string): void { if (Controls.defs[id]) Controls.act(id); }
        function weather(): string { return Weather.raw ? `${Weather.desc}, ${Weather.temp}°${Weather.unit} in ${Weather.location}. Today between ${Weather.low}° and ${Weather.high}°.` : ""; }
        function run(id: string): void { root.run(id); }
        function login(): void { root.fire("login", ""); }
        function state(): string { return JSON.stringify({ list: root.list.length, auto: root.auto.length, apps: root.apps, net: root.net, watch: ino.running, calm: root.calm }); }
    }
}
