pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// System updates (System Settings › Software Update). scripts/update.py looks and installs, apart from this shell; here is what it says.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("MACOS_STATE") || Quickshell.env("HOME") + "/.local/state/macos"
    readonly property string py: Quickshell.shellPath("../scripts/update.py")
    property var list: ({ time: 0, items: [], size: 0, error: "" })
    property var now: ({ stage: "idle" })
    readonly property int count: list.items?.length ?? 0
    readonly property var apps: (list.items ?? []).filter(i => i.app)
    readonly property var parts: (list.items ?? []).filter(i => !i.app)
    readonly property bool restarts: (list.items ?? []).some(i => i.core)
    readonly property string stage: now.stage ?? "idle"
    readonly property bool running: !["idle", "done", "failed", "stopped"].includes(stage)
    readonly property bool stoppable: ["ask", "start", "get"].includes(stage)
    readonly property bool checking: look.running
    property bool seen: true                 // the last result was acknowledged

    FileView { id: ps; path: "/proc/sys/kernel/random/boot_id"; blockLoading: true }
    readonly property string boot: ps.text().trim()
    function size(b: real): string { return b >= 1e9 ? (b / 1e9).toFixed(1) + " GB" : b >= 1e6 ? Math.round(b / 1e6) + " MB" : Math.max(1, Math.round(b / 1e3)) + " kB"; }
    function check(): void { if (!running) look.running = true; }
    function start(): void { if (running) return; seen = false; now = { stage: "ask", text: "Waiting for your password…", frac: 0, item: "", warn: [] }; Quickshell.execDetached(["setsid", "-f", "python3", py, "run"]); }
    function stop(): void { Quickshell.execDetached(["python3", py, "stop"]); }
    function dismiss(): void { seen = true; now = { stage: "idle" }; Quickshell.execDetached(["rm", "-f", dir + "/update.json"]); }
    function details(): void { Menus.open(dir + "/update.log"); }
    function terminal(): void { Quickshell.execDetached(["foot", "-T", "Software Update", "sh", "-c", "if command -v garuda-update >/dev/null; then garuda-update; else sudo pacman -Syu; fi; \"$HOME/.config/hypr/rices/macos/scripts/plugins.sh\" check; echo; read -p 'Done. Press Return to close.' x"]); }

    Process { id: look; command: ["nice", "-n", "15", "python3", root.py, "check"]; onExited: lf.reload() }
    FileView {
        id: lf
        path: root.dir + "/updates.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.list = JSON.parse(text()); } catch (e) {} }
        printErrors: false
    }
    FileView {
        id: pf
        path: root.dir + "/update.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let d; try { d = JSON.parse(text()); } catch (e) { return; }
            const was = root.running;
            if (d.stage === "done" && d.boot && root.boot && d.boot !== root.boot) { root.dismiss(); return; }        // restarted since
            root.now = d;
            if (root.running) { root.seen = false; alive.pid = d.pid; }
            else if (was && d.stage === "done") { Shell.islandEvent("check_circle", "Update finished", d.restart ? "Restart to use it" : "", Theme.accents.green); Quickshell.execDetached(["notify-send", "-a", "Software Update", "-i", "system-software-update", "The update is finished", d.restart ? "Restart the computer to start using it." : "Everything is up to date."]); }
            else if (was && d.stage === "failed") Quickshell.execDetached(["notify-send", "-a", "Software Update", "-i", "dialog-warning", "The update could not be finished", d.error]);
        }
    }
    // the file may say it is running although the computer went off in the middle
    Timer {
        id: alive
        property int pid: 0
        interval: 4000; repeat: true; running: root.running && pid > 0; triggeredOnStart: true
        onTriggered: there.running = true
    }
    Process {
        id: there
        command: ["sh", "-c", 'tr "\\0" " " < "/proc/$1/cmdline" 2>/dev/null | grep -q "update.py run"', "there", String(alive.pid)]
        onExited: code => { if (code !== 0) again.restart(); }
    }
    Timer {      // finished in between? then the file says so by now
        id: again
        interval: 700
        onTriggered: { pf.reload(); if (root.running) { alive.pid = 0; root.now = Object.assign({}, root.now, { stage: "failed", text: "The update was interrupted", error: "The computer or the updater was stopped in the middle. Updating again repairs this.", item: "" }); } }
    }
    // once a day, a while after login and when nobody is busy with a full-screen app
    Timer {
        interval: 5 * 60 * 1000; repeat: true; running: Prefs.updateCheck
        onTriggered: if (Date.now() / 1000 - (root.list.time ?? 0) > 86400 && !Windows.fullscreen) root.check()
    }
}
