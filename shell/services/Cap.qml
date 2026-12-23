pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

// Screenshots and screen recording (⇧⌘5). The toolbar is modules/Capture.qml, the work is done by scripts/screenshot.sh
// and scripts/record.sh. They write what they did into small files here, so ⇧⌘3 and ⇧⌘4 end in the same thumbnail and a
// recording survives a restart of the shell.
Singleton {
    id: root
    property bool open: false
    readonly property string mode: Prefs.capMode                       // shot-screen … rec-area
    readonly property bool rec: mode.startsWith("rec-")
    readonly property string what: mode.split("-")[1] ?? "area"        // screen | window | area
    readonly property int sw: Shell.screen?.width ?? 1920
    readonly property int sh: Shell.screen?.height ?? 1080
    property rect area: Qt.rect(0, 0, 0, 0)                            // selection, on this screen
    property var frames: []                                            // windows here, front first: { addr, x, y, w, h }
    property var target: null                                          // … the one under the pointer
    property int count: 0                                              // seconds left before it starts
    property rect shown: Qt.rect(0, 0, 0, 0)                           // what is being recorded (empty: everything)

    function show(m: string): void {
        if (Shell.locked || recording) return;
        Shell.closeAll();
        if (m) Prefs.capMode = m;
        const a = Prefs.capArea;
        area = a.length === 4 && a[0] + a[2] <= sw && a[1] + a[3] <= sh ? Qt.rect(a[0], a[1], a[2], a[3]) : Qt.rect(Math.round(sw * 0.25), Math.round(sh * 0.22), Math.round(sw * 0.5), Math.round(sh * 0.5));
        target = null; frames = [];
        Shell.hypr("MAC.frames()");
        open = true;
    }
    function hide(): void { open = false; if (Shell.popup === "menu") Shell.closePopup(); }
    function cancel(): void { hide(); count = 0; }

    readonly property string folder: { const h = Quickshell.env("HOME"); return ({ desktop: h + "/Desktop", documents: h + "/Documents", videos: h + "/Videos" })[Prefs.capFolder] ?? h + "/Pictures/Screenshots"; }
    function go(): void {
        if (what === "window" && !target) return;
        if (what === "area") Prefs.capArea = [area.x, area.y, area.width, area.height].map(Math.round);
        const r = what === "area" ? area : what === "window" ? Qt.rect(target.x, target.y, target.w, target.h) : Qt.rect(0, 0, 0, 0);
        // only what is on the screen
        const x = Math.max(0, Math.round(r.x)), y = Math.max(0, Math.round(r.y));
        shown = r.width ? Qt.rect(x, y, Math.min(sw, Math.round(r.x + r.width)) - x, Math.min(sh, Math.round(r.y + r.height)) - y) : r;
        hide();
        if (Prefs.capTimer > 0) count = Prefs.capTimer; else fire.restart();
    }
    Timer { interval: 1000; repeat: true; running: root.count > 0; onTriggered: if (--root.count === 0) fire.restart() }
    Timer {
        id: fire
        interval: 160                                                  // the toolbar must be gone from the picture
        onTriggered: {
            const s = Shell.screen, r = root.shown, geo = r.width ? `${r.x + (s?.x ?? 0)},${r.y + (s?.y ?? 0)} ${r.width}x${r.height}` : "";
            const dir = Quickshell.env("HOME") + "/.config/hypr/rices/macos/scripts/", yes = b => b ? "yes" : "no";
            if (root.rec) Quickshell.execDetached([dir + "record.sh", "start", `${root.folder}/Screen Recording ${Qt.formatDateTime(new Date(), "yyyy-MM-dd 'at' HH.mm.ss")}.mp4`,
                s?.name ?? "", geo || "full", String(Prefs.capFps), yes(Prefs.capPointer), yes(Prefs.capSystemAudio), Prefs.capMic]);
            else Quickshell.execDetached(["env", "CAP_DIR=" + root.folder, "CAP_CURSOR=" + (Prefs.capPointer && root.what === "screen" ? "1" : ""), "CAP_ROUND=" + (root.what === "window" ? Prefs.rounding : ""),
                dir + "screenshot.sh", geo ? "geo" : "screen", ...(geo ? [geo] : [])]);
        }
    }

    // ── recording ──
    property bool recording: false
    property bool paused: false
    property string tool: ""
    property real startedAt: 0
    property real pausedAt: 0
    property real now: 0
    readonly property string time: { const s = Math.max(0, Math.floor(((paused ? pausedAt : now) - startedAt) / 1000)); return (s >= 3600 ? Math.floor(s / 3600) + ":" + String(Math.floor(s / 60) % 60).padStart(2, "0") : Math.floor(s / 60)) + ":" + String(s % 60).padStart(2, "0"); }
    Timer { interval: 250; repeat: true; triggeredOnStart: true; running: root.recording && !root.paused; onTriggered: root.now = Date.now() }
    function stop(): void { if (recording) Shell.script("record.sh", ["stop"]); }
    function pause(): void {
        if (!recording || tool !== "gsr") return;
        Shell.script("record.sh", ["pause"]);
        if (paused) startedAt += Date.now() - pausedAt; else pausedAt = Date.now();
        now = Date.now(); paused = !paused;
    }
    onRecordingChanged: if (Prefs.capClicks || !recording) Shell.hypr(`if hl.plugin.liquidglass and hl.plugin.liquidglass.clicks then hl.plugin.liquidglass.clicks(${recording}) end`)
    Process { running: root.recording; command: ["systemd-inhibit", "--what=idle", "--who=macos-shell", "--why=Recording the screen", "sleep", "infinity"] }

    readonly property real born: Date.now()
    Process { running: true; command: [Quickshell.env("HOME") + "/.config/hypr/rices/macos/scripts/record.sh", "check"]; onExited: { recFile.path = Prefs.stateDir + "/rec"; shotFile.path = Prefs.stateDir + "/shot"; } }
    FileView {
        id: recFile
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const l = text().split("\n");
            if (l.length < 4) return;                                  // half written: it comes again
            if (l[0] === "recording") { root.tool = l[4]; root.startedAt = Number(l[2]); root.paused = false; root.now = Date.now(); root.recording = true; return; }
            const was = root.recording; root.recording = root.paused = false; root.shown = Qt.rect(0, 0, 0, 0);
            if (Number(l[2]) < root.born) return;
            if (l[0] === "done") root.finished(l[1], Prefs.stateDir + "/thumb-" + l[2] + ".jpg");
            else if (l[0] === "failed") Shell.islandEvent("error", "Recording failed", was ? "" : "Nothing was recorded", Theme.red);
        }
    }
    FileView {
        id: shotFile
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { const l = text().split("\n"); if (l.length >= 3 && Number(l[1]) >= root.born) root.finished(l[0], l[0]); }
    }

    // ── the thumbnail in the corner ──
    property var thumb: null                                           // { file, pic, video, at }
    signal arrived()
    function finished(file: string, pic: string): void {
        if (Prefs.capThumb) { thumb = { file: file, pic: "file://" + encodeURI(pic).replace(/#/g, "%23").replace(/\?/g, "%3F"), video: /\.(mp4|mkv|webm)$/i.test(file), at: Date.now() }; arrived(); }
        else Shell.islandEvent(/\.(mp4|mkv|webm)$/i.test(file) ? "screen_record" : "screenshot_region", "Saved", file.replace(/^.*\/([^\/]+)\/[^\/]+$/, "$1"), "transparent");
    }

    // ── Options ▾ ──
    readonly property var mics: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio && !/\.monitor$/.test(n.name))
    function options(): var {
        const one = (key, list) => list.map(o => ({ text: o[1], checked: Prefs[key] === o[0], action: () => Prefs[key] = o[0] }));
        const flag = (key, text) => ({ text: text, checked: Prefs[key], action: () => Prefs[key] = !Prefs[key] });
        return [
            { text: "Save To", sub: one("capFolder", [["", "Screenshots"], ["desktop", "Desktop"], ["documents", "Documents"], ["videos", "Videos"]]) },
            { text: "Timer", sub: one("capTimer", [[0, "None"], [3, "3 Seconds"], [5, "5 Seconds"], [10, "10 Seconds"]]) }
        ].concat(rec ? [
            { text: "Microphone", sub: one("capMic", [["none", "None"], ["default_input", "Default"]].concat(mics.map(n => [n.name, n.description || n.name]))) },
            { text: "Frame Rate", sub: one("capFps", [[30, "30 per Second"], [60, "60 per Second"]]) },
            { sep: true }, flag("capSystemAudio", "Include System Audio"), flag("capClicks", "Show Mouse Clicks") ] : [{ sep: true }],
            [flag("capPointer", "Show Mouse Pointer"), flag("capThumb", "Show Floating Thumbnail")]);
    }

    signal clicked(real x, real y)
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name !== "custom") return;
            if (e.data.startsWith("macos-frames,")) {
                const s = Shell.screen, mru = Windows.mru, at = a => { const i = mru.indexOf(a); return i < 0 ? 999 : i; };
                root.frames = e.data.slice(13).split(";").filter(x => x).map(x => { const p = x.split(":"); return { addr: p[0].replace(/^0x/, ""), x: Number(p[1]) - (s?.x ?? 0), y: Number(p[2]) - (s?.y ?? 0), w: Number(p[3]), h: Number(p[4]) }; })
                    .sort((a, b) => at(a.addr) - at(b.addr));
            } else if (e.data.startsWith("macos-click,")) { const p = e.data.split(","); root.clicked(Number(p[1]) - (Shell.screen?.x ?? 0), Number(p[2]) - (Shell.screen?.y ?? 0)); }
        }
    }
    IpcHandler {
        target: "capture"
        function open(): void { if (root.recording) root.stop(); else if (root.open) root.cancel(); else root.show(""); }
        function mode(m: string): void { root.show(m); }
        function go(): void { root.go(); }
        function stop(): void { root.stop(); }
        function state(): string { return JSON.stringify({ open: root.open, mode: root.mode, recording: root.recording, time: root.time, area: [root.area.x, root.area.y, root.area.width, root.area.height], frames: root.frames.length }); }
    }
}
