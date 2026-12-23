pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Hyprland windows as macOS sees them: grouped by app, minimised (special:minimized),
// hidden (special:hidden, ⌘H), most-recently-used order for the app switcher.
Singleton {
    id: root

    readonly property var all: Hyprland.toplevels.values
    // Quickshell learns the active window from the next focus *change*; until then use what Hyprland reports at startup
    property string startAddr: ""
    readonly property HyprlandToplevel active: Hyprland.activeToplevel ?? (startAddr ? all.find(t => t.address === startAddr) ?? null : null)
    Process {
        running: true
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { const w = JSON.parse(text); root.startAddr = (w.address ?? "").replace(/^0x/, ""); root.under = (w.fullscreen ?? 0) >= 2; } catch (e) {} root.asked = true; } }
    }
    // Hyprland never shows a background surface that first appeared while something was fullscreen (black desktop
    // afterwards). So when the shell starts under a fullscreen window, the wallpaper and widgets wait until it's gone.
    property bool asked: false
    property bool under: false
    property bool ground: false              // sticky: the wallpaper and widgets may appear
    function settle(): void { if (asked && !(under && fullscreen)) ground = true; }
    onAskedChanged: if (under) grace.start(); else settle()
    onFullscreenChanged: if (!grace.running) settle()
    Timer { id: grace; interval: 1500; onTriggered: root.settle() }          // the window list needs a moment after start
    Timer { interval: 1000; running: !root.asked; onTriggered: root.asked = true }
    readonly property string activeClass: active && !isSpecial(active) ? cls(active) : ""
    readonly property string activeApp: activeClass ? Apps.idOf(activeClass) : ""
    // true full screen only (mode 2). A zoomed window (green button, mode 1) keeps the menu bar and Dock, like macOS.
    readonly property bool fullscreen: (Hyprland.focusedWorkspace?.hasFullscreen ?? false)
        && all.some(t => t.workspace?.id === Hyprland.focusedWorkspace?.id && (t.lastIpcObject?.fullscreen ?? 0) >= 2)
    readonly property bool split: (Hyprland.focusedWorkspace?.id ?? 1) > 100      // a full-screen Split View space (windows.lua)
    readonly property var minimized: all.filter(t => wsName(t) === "special:minimized")
    property var mru: []                     // addresses, most recent first

    function cls(t: var): string { return t?.wayland?.appId || t?.lastIpcObject?.class || t?.lastIpcObject?.initialClass || ""; }
    function wsName(t: var): string { return t?.workspace?.name ?? ""; }
    function isSpecial(t: var): bool { return wsName(t).startsWith("special:"); }
    function sel(t: var): string { return "address:0x" + t.address; }
    function forApp(id: string): var { return all.filter(t => Apps.matches(id, cls(t))); }
    function isRunning(id: string): bool { return all.some(t => Apps.matches(id, cls(t))); }

    // running apps (desktop ids) in first-seen order
    readonly property var apps: {
        const out = [];
        for (const t of all) {
            const c = cls(t);
            if (!c) continue;
            const id = Apps.idOf(c);
            if (!out.includes(id)) out.push(id);
        }
        return out;
    }

    // ── actions ──────────────────────────────────────────
    function focus(t: var): void {
        if (!t) return;
        if (isSpecial(t)) restore(t);
        else Hyprland.dispatch(`hl.dsp.focus({ window = "${sel(t)}" })`);
    }
    function restore(t: var): void {
        if (t && wsName(t) === "special:stage") { if (Stage.homeOf(t) !== Stage.ws) goWorkspace(Stage.homeOf(t)); Qt.callLater(() => Stage.show(Stage.stageOf(t.address, cls(t)))); return; }
        if (t && !Genie.restore(t)) bring(t);
    }
    function bring(t: var): void {
        const ws = Hyprland.focusedWorkspace?.id ?? 1;
        Hyprland.dispatch(`hl.dsp.window.move({ window = "${sel(t)}", workspace = ${ws}, follow = true })`);
        Qt.callLater(() => Hyprland.dispatch(`hl.dsp.focus({ window = "${sel(t)}" })`));
    }
    function minimize(t: var): void {
        const o = t?.lastIpcObject;
        if (t) Genie.minimize(t.address, o?.at?.[0] ?? 0, o?.at?.[1] ?? 0, o?.size?.[0] ?? 0, o?.size?.[1] ?? 0);
    }
    function close(t: var): void {
        if (t) Hyprland.dispatch(`hl.dsp.window.close({ window = "${sel(t)}" })`);
    }
    function hideApp(id: string): void {
        for (const t of forApp(id)) if (!isSpecial(t))
            Hyprland.dispatch(`hl.dsp.window.move({ window = "${sel(t)}", workspace = "special:hidden", follow = false })`);
    }
    function hideOthers(id: string): void { for (const a of apps) if (a !== id) hideApp(a); }
    function showAll(): void { for (const t of all) if (wsName(t) === "special:hidden") restore(t); }
    function quitApp(id: string): void { for (const t of forApp(id)) close(t); }
    function moveTo(t: var, ws: var): void {
        if (t) Hyprland.dispatch(`hl.dsp.window.move({ window = "${sel(t)}", workspace = ${typeof ws === "number" ? ws : JSON.stringify(ws)}, follow = false })`);
    }
    function goWorkspace(ws: int): void { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws} })`); }
    // Show Desktop (hot corner / F11-style): park this desktop's windows, a second call brings them back
    property var desktopParked: []
    function showDesktop(): void {
        if (desktopParked.length) {
            for (const a of desktopParked) {
                const t = all.find(w => w.address === a);
                if (t && wsName(t) === "special:desktop") restore(t);
            }
            desktopParked = [];
            return;
        }
        const ws = Hyprland.focusedWorkspace?.id;
        const wins = all.filter(t => t.workspace?.id === ws);
        desktopParked = wins.map(t => t.address);
        for (const t of wins) moveTo(t, "special:desktop");
    }
    function windowOp(op: string): void {
        // ops on the focused window (menu bar Window menu)
        const map = {
            center: `hl.dsp.window.center()`,
            float: `hl.dsp.window.float({ action = "toggle" })`,
            pin: `hl.dsp.window.pin()`,
        };
        if (op === "fullscreen") Shell.hypr("MAC.full_screen()");
        else if (op === "zoom") Shell.hypr("MAC.zoom()");
        else if (map[op]) Hyprland.dispatch(map[op]);
    }

    // Dock click on an app: launch → restore hidden/minimised → focus (cycling if already active)
    // cycle: a Dock click on the app that is already frontmost moves to its next window (macOS);
    // ⌘Tab passes false and always lands on the app's most recently used window
    function activateApp(id: string, cycle = true): void {
        const wins = forApp(id);
        if (!wins.length) { Apps.launchId(id); return; }
        const hidden = wins.filter(t => wsName(t) === "special:hidden");
        if (hidden.length) { for (const t of hidden) restore(t); return; }
        const ws = Hyprland.focusedWorkspace?.id;
        const here = wins.filter(t => t.workspace?.id === ws);
        const pool = here.length ? here : wins.filter(t => !isSpecial(t));
        if (!pool.length) { restore(wins[0]); return; }
        const ordered = pool.slice().sort((a, b) => rank(a) - rank(b));
        if (cycle && activeApp === id && ordered.length > 1) focus(ordered[ordered.length - 1]);
        else focus(ordered[0]);
    }
    function rank(t: var): int { const i = mru.indexOf(t.address); return i < 0 ? 999 : i; }

    onActiveChanged: {
        if (!active) return;
        mru = [active.address, ...mru.filter(a => a !== active.address)].slice(0, 64);
        Apps.stopBounce(Apps.idOf(cls(active)));
    }

    // lastIpcObject (class, geometry, floating…) only updates on refresh
    Timer { id: refresh; interval: 60; onTriggered: Hyprland.refreshToplevels() }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (["openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode", "fullscreen", "windowtitle"].includes(e.name))
                refresh.restart();
            if (e.name === "openwindow") {
                const cls = e.data.split(",")[2] ?? "";
                Apps.stopBounce(Apps.idOf(cls));
            }
        }
    }
}
