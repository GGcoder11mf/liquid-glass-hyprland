pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Time Machine: hourly backups of the home folder to the chosen disk (scripts/backup.py makes them, apart from this shell).
Singleton {
    id: root
    readonly property string py: Quickshell.shellPath("../scripts/backup.py")
    property var disks: []
    property bool looked: false
    property var now: ({ stage: "idle" })
    readonly property bool running: now.stage === "run"
    readonly property bool set: Prefs.tmDisk !== ""
    readonly property var disk: disks.find(d => d.uuid === Prefs.tmDisk) ?? null
    readonly property real frac: now.total > 0 && now.done <= now.total * 1.02 ? Math.min(0.99, (now.done ?? 0) / now.total) : -1
    property bool shown: false               // the island follows this one: the first, or one asked for
    property bool wanted: false
    function size(b: real): string { return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : b >= 1e9 ? (b / 1e9).toFixed(b < 1e10 ? 1 : 0) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : b > 0 ? Math.max(1, Math.round(b / 1e3)) + " kB" : "nothing"; }
    function look(): void { if (!dp.running) dp.running = true; }
    function choose(uuid: string): void { const d = disks.find(x => x.uuid === uuid); Prefs.tmDisk = uuid; Prefs.tmName = d?.name ?? ""; now = { stage: "idle" }; if (d) start(true); }
    function start(show: bool): void { if (running || !set) return; wanted = true; shown = show; look(); }
    function stop(): void { wanted = false; Quickshell.execDetached(["python3", py, "stop"]); }
    function browse(path: string): void { Shell.closeAll(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-suite", "timemachine"].concat(path ? [path] : [])); }
    function go(): void {
        if (!wanted) return; wanted = false;
        if (!disk) { if (shown) now = Object.assign({}, now, { stage: "failed", error: "“" + Prefs.tmName + "” is not connected.", end: Date.now() / 1000 }); return; }
        now = Object.assign({}, now, { stage: "run", done: 0, total: 0, files: 0, start: Date.now() / 1000, pid: 0 });
        Quickshell.execDetached(["python3", py, "run", disk.mount].concat(...Prefs.tmSkip.map(p => ["--skip", p])));
    }
    Process { id: dp; command: ["python3", root.py, "disks"]; stdout: StdioCollector { onStreamFinished: { try { root.disks = JSON.parse(text); } catch (e) { root.disks = []; } root.looked = true; root.go(); } } }
    FileView {
        path: Prefs.stateDir + "/backup.json"; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let d; try { d = JSON.parse(text()); } catch (e) { return; }
            const was = root.running; root.now = d;
            if (root.running) { if (root.shown || d.first) Shell.progress("backup", "history", "Backing up", root.frac < 0 ? -1 : root.frac, d.done > d.total && d.total > 0 ? root.size(d.done) : d.total > 0 ? root.size(d.done) + " of " + root.size(d.total) : "Counting files…"); return; }
            if (!was) return;
            if (root.shown || d.first) { if (d.stage === "done") Shell.progress("backup", "history", "Backup", 1, ""); else Shell.endTask("backup"); }
            if (d.stage === "failed" && (root.shown || d.error.includes("full"))) Quickshell.execDetached(["notify-send", "-a", "Time Machine", "-i", "dialog-warning", "The backup was not finished", d.error]);
            root.shown = false; root.look();
        }
    }
    // the file may still say "run" although the computer went off in the middle
    Process { id: alive; command: ["sh", "-c", 'grep -q backup.py /proc/$1/cmdline', "alive", String(root.now.pid ?? 0)]; onExited: c => { if (c !== 0 && root.running && Date.now() / 1000 - (root.now.start ?? 0) > 20) { root.now = Object.assign({}, root.now, { stage: "stopped" }); Shell.endTask("backup"); } } }
    readonly property bool quiet: !Windows.fullscreen
    onQuietChanged: if (!quiet && running && !shown) stop()            // a game needs the disk; what is copied already stays copied
    property real tried: 0
    Timer {
        interval: 120000; repeat: true; running: root.set
        onTriggered: {
            const t = Date.now() / 1000;
            if (root.running) { alive.running = true; return; }
            if (!Prefs.tmAuto || !root.quiet || t - (root.now.latest ?? 0) < 3600 || t - root.tried < (root.now.stage === "stopped" ? 600 : 3600)) return;
            root.tried = t; root.start(false);
            if (root.now.latest && t - root.now.latest > 10 * 86400 && t - Prefs.tmNagged > 3 * 86400) { Prefs.tmNagged = t; Quickshell.execDetached(["notify-send", "-a", "Time Machine", "-i", "drive-harddisk", "No backup for " + Math.floor((t - root.now.latest) / 86400) + " days", "Connect “" + Prefs.tmName + "”."]); }
        }
    }
    Component.onCompleted: if (set) look()
}
