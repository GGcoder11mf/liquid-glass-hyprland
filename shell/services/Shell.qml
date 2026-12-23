pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// UI state + IPC. Two kinds of transient UI:
//   popup   — anchored under the menu bar or above the dock (menus, Control Center, Notification Center…)
//   overlay — full-screen (Spotlight, Launchpad, Mission Control, app switcher, power dialogs)
// Opening one closes the other, so there is never more than one thing grabbing the keyboard.
//   qs -p <shell> ipc call shell toggle spotlight|launchpad|mission|control|notifs
Singleton {
    id: root

    property string popup: ""
    property string lookWord: ""             // the word Look Up opens with; empty: what is selected
    function lookUp(w: string): void { lookWord = w; if (overlay !== "lookup") toggleOverlay("lookup"); }
    property string overlay: ""
    property bool settingsOpen: false
    property bool aboutOpen: false
    property string confirmKind: ""          // restart | shutdown | logout | trash (alert dialog)
    property string settingsPane: "appearance"
    property string settingsFind: ""         // Apps pane: start with this search
    property bool widgetEdit: false          // desktop widgets: gallery open, remove buttons shown
    property bool ccEdit: false              // Control Centre: its gallery is open, controls can be moved
    property bool hudOn: false               // the volume panel is up: its symbol in the menu bar is highlighted …
    property real hudX: -1                   // … and this is where that stands (screen-local, -1: no such symbol)
    property real keysTop: 99999              // where the on-screen keyboard begins: lists end above it
    property bool clockEdit: false           // the desktop clock: frame, handles and toolbar shown
    property bool locked: false              // our lock screen is up (LockScreen.qml)
    property real wallT: 0                   // 0 desktop … 1 locked: how close the wallpaper stands; it settles after the lock screen is gone
    property bool away: false                // locked and at rest: Dock and widgets give up their surfaces (never while something moves)
    property real lockT: 0                   // 0 desktop … 1 locked: Dock, menu bar and island follow it
    signal lockRequested(bool instant)
    function lock(): void { run("loginctl lock-session"); }      // hypridle answers with scripts/lock.sh

    // Dynamic Island: short events and one running timer
    // things under way (downloads, copies …) that an app reports: ipc call shell progress ID ICON TITLE 0…1 NOTE
    property var tasks: []                   // { id, icon, title, value (< 0: unknown), note, at }
    function progress(id: string, icon: string, title: string, value: real, note: string): void {
        const old = tasks.find(t => t.id === id), t = { id: id, icon: icon, title: title, value: value, note: note, at: Date.now() };
        if (value >= 1) { tasks = tasks.filter(x => x.id !== id); if (old) islandEvent("check_circle", title, "Done", Theme.green); }
        else tasks = old ? tasks.map(x => x.id === id ? t : x) : tasks.concat([t]);
    }
    function endTask(id: string): void { tasks = tasks.filter(x => x.id !== id); }
    Timer { interval: 15000; repeat: true; running: root.tasks.length > 0; onTriggered: root.tasks = root.tasks.filter(t => Date.now() - t.at < 60000) }     // an app that went away
    signal islandEvent(string icon, string title, string sub, color tint)
    property real timerEnd: 0                // ms since epoch, 0 = none
    property real timerLength: 0
    property string timerName: ""
    // the soonest timer of all: ours, or one from the Clock app (it rings by itself)
    property var clockApp: ({})
    FileView {
        path: (Quickshell.env("MACOS_STATE") || Quickshell.env("HOME") + "/.local/state/macos") + "/clock.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.clockApp = JSON.parse(text()); } catch (e) {} root.soonest(); }
    }
    property var appTimer: null
    function soonest(): void { const n = Date.now(); appTimer = (clockApp.timers ?? []).filter(t => t.end > n).sort((a, b) => a.end - b.end)[0] ?? null; }
    Timer { interval: Math.max(1, (root.appTimer?.end ?? 0) - Date.now() + 30); running: !!root.appTimer; onTriggered: root.soonest() }
    readonly property bool ownTimer: timerEnd > 0 && (!appTimer || timerEnd <= appTimer.end)
    readonly property real liveEnd: ownTimer ? timerEnd : appTimer?.end ?? 0
    readonly property string liveName: ownTimer ? timerName : appTimer?.label || "Timer"
    function startTimer(sec: real, name: string): void { timerLength = sec * 1000; timerName = name; timerEnd = Date.now() + sec * 1000; }
    function stopTimer(): void { if (ownTimer) timerEnd = 0; else if (appTimer) run("\"$HOME/.local/bin/rice-suite\" clock --stop-timer " + appTimer.id); }
    Timer {
        interval: Math.max(1, root.timerEnd - Date.now()); running: root.timerEnd > 0
        onTriggered: {
            root.timerEnd = 0;
            root.islandEvent("alarm", "Timer done", root.timerName, Theme.orange);
            Quickshell.execDetached(["notify-send", "-a", "Clock", "-i", "org.gnome.clocks", "Timer done", root.timerName]);
            Quickshell.execDetached(["sh", "-c", "pw-play /usr/share/sounds/freedesktop/stereo/complete.oga"]);
        }
    }

    // generic menu (menu bar titles, dock context menus, tray menus)
    property var menuItems: []
    property real menuX: 0
    property real menuY: 0
    property bool menuAbove: false          // true: the menu's bottom edge sits at menuY (dock menus)
    property bool menuCentered: false        // true: menuX is the menu's centre (dock menus)
    property string menuOwner: ""            // which title opened it (keeps that title highlighted)
    property var trayMenu: null              // QsMenuHandle when a tray item's menu is shown
    property real popupX: 0                  // anchor x for small status-item popovers (centre)

    readonly property var screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    readonly property bool anyOpen: popup !== "" || overlay !== ""

    function openMenu(owner: string, items: var, x: real, y: real, above: bool): void {
        overlay = "";
        trayMenu = null;
        menuItems = items;
        menuX = x; menuY = y; menuAbove = above; menuCentered = above;
        menuOwner = owner;
        popup = "menu";
    }
    // same, but on top of a full-screen overlay (Launchpad) that stays open
    function openMenuOver(owner: string, items: var, x: real, y: real): void {
        const o = overlay;
        openMenu(owner, items, x, y, false);
        overlay = o;
    }
    function openTrayMenu(owner: string, handle: var, x: real, y: real): void {
        overlay = "";
        menuItems = [];
        trayMenu = handle;
        menuX = x; menuY = y; menuAbove = false; menuCentered = false;
        menuOwner = owner;
        popup = "menu";
    }
    function togglePopup(name: string, anchorX: real): void {
        if (popup === name) { closePopup(); return; }
        overlay = "";
        menuOwner = name;
        if (anchorX !== undefined) popupX = anchorX;
        popup = name;
    }
    function closePopup(): void { popup = ""; menuOwner = ""; trayMenu = null; }
    function toggleOverlay(name: string): void {
        popup = ""; menuOwner = "";
        overlay = overlay === name ? "" : name;
    }
    property string spotMode: ""             // Spotlight: "" everything, apps, files, actions, clip
    function spotlight(mode: string): void {
        if (overlay === "spotlight") { if (spotMode === mode) closeAll(); else spotMode = mode; return; }
        toggleOverlay("spotlight"); spotMode = mode;
    }
    function closeAll(): void { popup = ""; overlay = ""; menuOwner = ""; trayMenu = null; }
    function confirm(kind: string): void { if (Updates.running && (kind === "restart" || kind === "shutdown")) { openSettings("update"); return; } closeAll(); confirmKind = kind; overlay = "confirm"; }
    // compositor-side state is applied by HyprSync whenever these prefs change
    function setTiling(on: bool): void { Prefs.tiling = on; }
    function setNightShift(on: bool): void { Prefs.nightShift = on; }
    Process {
        running: Prefs.caffeine
        command: ["systemd-inhibit", "--what=idle", "--who=macos-shell", "--why=Keep Awake", "sleep", "infinity"]
    }
    function openSettings(pane: string): void {
        closeAll();
        if (pane) settingsPane = pane;
        if (settingsOpen) Windows.activateApp("settings", false);
        settingsOpen = true;
    }

    // Hyprland helpers (Lua dispatchers)
    function dispatch(lua: string): void { Hyprland.dispatch(lua); }
    function hypr(lua: string): void { Quickshell.execDetached(["hyprctl", "eval", lua]); }
    function run(cmd: string): void { Quickshell.execDetached(["sh", "-c", cmd]); }
    function script(name: string, args: var): void {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/rices/macos/scripts/" + name, ...(args ?? [])]);
    }

    signal switcherStep(int dir)
    signal switcherAction(string what)       // commit | cancel | quit | hide (sent by the compositor's ⌘ watcher)
    signal hud(string kind)                  // "volume" | "mic" — shows the Tahoe-style HUD

    IpcHandler {
        target: "shell"
        function toggle(name: string): void {
            if (["spotlight", "launchpad", "mission", "power", "switcher", "emoji", "lookup"].includes(name)) root.toggleOverlay(name);
            else root.togglePopup(name, -1);
        }
        function close(): void { root.closeAll(); }
        function settings(pane: string): void { root.openSettings(pane); }
        function set(key: string, value: string): void {
            const v = typeof Prefs[key] === "string" ? value : value === "true" ? true : value === "false" ? false : isNaN(Number(value)) ? value : Number(value);
            if (key in Prefs) Prefs[key] = v;
        }
        function read(key: string): string { return JSON.stringify(Prefs[key]); }
        function reload(): void { if (!root.locked) Quickshell.reload(false); }
        function event(icon: string, title: string, sub: string): void { root.islandEvent(icon, title, sub, "transparent"); }
        function progress(id: string, icon: string, title: string, value: real, note: string): void { root.progress(id, icon, title, value, note); }
        function endprogress(id: string): void { root.endTask(id); }
        function stack(path: string): void { Stacks.add(path); }
        function timer(sec: real, name: string): void { root.startTimer(sec, name); }
        function clock(edit: bool): void { root.closeAll(); root.clockEdit = edit; }
        function controls(edit: bool): void { if (root.popup !== "control") root.togglePopup("control", -1); root.ccEdit = edit; }
        function widgets(edit: bool): void { root.closeAll(); root.widgetEdit = edit; }
        // debug/testing: open a menu-bar menu at x
        function menu(title: string, x: real): void { root.openMenu("bar:" + title, Menus.items(title), x, Theme.barHeight + 3, false); }
        function popup(name: string, x: real): void { root.togglePopup(name, x); }
        function switcher(dir: int): void { root.switcherStep(dir); }
        function confirm(kind: string): void { root.confirm(kind); }
    }
}
