pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Menu-bar menus for the focused app. Every entry does something real:
// Edit sends the matching Ctrl shortcut to the focused window, Window drives Hyprland, etc.
Singleton {
    id: root

    readonly property string app: Windows.activeApp
    readonly property string appName: app ? Apps.name(app) : "Finder"
    readonly property bool finder: app === "" || app === "thunar" || app === "org.kde.dolphin" || app === fileManager
    readonly property var win: Windows.activeClass ? Windows.active : null
    readonly property string fileManager: "rice.cove"
    readonly property string filesCmd: Quickshell.env("HOME") + "/.config/hypr/rices/macos/scripts/files.sh"

    function sendKeys(mods: string, key: string): void {
        const w = win;
        if (!w) return;
        // the menu had keyboard focus; give it back to the window first, then send the chord
        Hyprland.dispatch(`hl.dsp.focus({ window = "${Windows.sel(w)}" })`);
        Qt.callLater(() => Hyprland.dispatch(`hl.dsp.send_shortcut({ mods = "${mods}", key = "${key}", window = "${Windows.sel(w)}" })`));
    }
    // extra entries for the rice's own apps: [text, modifiers, key]
    readonly property var extras: ({
        "rice.cove": {
            File: [["New Tab", "CTRL", "T"], ["New Folder", "CTRL SHIFT", "N"], ["Get Info", "CTRL", "I"], ["Duplicate", "CTRL", "D"], ["Reopen Closed Tab", "CTRL SHIFT", "T"]],
            View: [["as Icons", "CTRL", "1"], ["as List", "CTRL", "2"], ["as Columns", "CTRL", "3"], ["as Gallery", "CTRL", "4"], ["Split View", "CTRL", "backslash"], ["Hidden Files", "CTRL", "H"], ["Sidebar", "CTRL", "B"]] },
        "rice.ripple": {
            File: [["New Tab", "CTRL", "T"], ["New Private Window", "CTRL SHIFT", "N"], ["Reopen Closed Tab", "CTRL SHIFT", "T"], ["Print or Save as PDF…", "CTRL", "P"]],
            View: [["Reader", "CTRL SHIFT", "R"], ["All Tabs", "CTRL SHIFT", "A"], ["Bookmarks", "CTRL", "B"], ["History", "CTRL", "H"], ["Downloads", "CTRL", "J"], ["Zoom In", "CTRL", "equal"], ["Zoom Out", "CTRL", "minus"], ["Actual Size", "CTRL", "0"]] }
    })
    function own(menu: string): var {
        const l = extras[app]?.[menu];
        return l ? [{ sep: true }].concat(l.map(e => ({ text: e[0], shortcut: (e[1].includes("SHIFT") ? "⇧" : "") + "⌃" + ({ backslash: "\\", equal: "+", minus: "−" }[e[2]] ?? e[2]), enabled: win !== null, action: () => sendKeys(e[1], e[2]) }))) : [];
    }
    function lua(code: string): void { Quickshell.execDetached(["hyprctl", "eval", code]); }
    // folders and the Trash always go to the file manager (xdg-open sent trash:/// to the browser)
    function open(path: string): void {
        if (path.startsWith("trash:") || path.endsWith("/") || path.startsWith("computer:") || path.startsWith("network:"))
            Quickshell.execDetached([filesCmd, path.replace(/^(trash|computer|network):\/+$/, "$1:/")]);
        else
            Quickshell.execDetached(["sh", "-c", 'if [ -d "$1" ]; then exec "$2" "$1"; else exec xdg-open "$1"; fi', "open", path, filesCmd]);
    }
    readonly property string home: Quickshell.env("HOME")

    readonly property var apple: [
        { text: "About This Computer", action: () => Shell.aboutOpen = true },
        { sep: true },
        { text: "System Settings…", shortcut: "⌘ ,", action: () => Shell.openSettings("") },
        { text: Updates.running ? "Software Update: " + Math.floor((Updates.now.frac ?? 0) * 100) + " %" : "Software Update…", icon: "deployed_code_update", shortcut: Updates.count && !Updates.running ? Updates.count + " new" : "", action: () => Shell.openSettings("update") },
        { sep: true },
        { text: "Force Quit…", shortcut: "⌥⌘⎋", action: () => Quickshell.execDetached(["hyprctl", "kill"]) },
        { sep: true },
        { text: "Sleep", action: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { text: "Restart…", action: () => Shell.confirm("restart") },
        { text: "Shut Down…", action: () => Shell.confirm("shutdown") },
        { sep: true },
        { text: "Lock Screen", shortcut: "⌃⌘Q", action: () => Quickshell.execDetached(["loginctl", "lock-session"]) },
        { text: "Log Out " + Sys.userName + "…", shortcut: "⇧⌘Q", action: () => Shell.confirm("logout") }
    ]

    // right-click on the desktop clock
    readonly property var clock: [
        { text: "Edit Clock…", icon: "tune", action: () => Shell.clockEdit = true },
        { text: "Next Face", icon: "skip_next", action: () => Clocks.step(1) },
        { text: "Face", icon: "schedule", sub: Clocks.faces.map(f => ({ text: f.name, checked: Clocks.current.id === f.id, action: () => Prefs.clockFace = f.id })) },
        { text: "Place Automatically", checked: Prefs.clockPos === "auto", action: () => Prefs.clockPos = "auto" },
        { text: "Depth Effect", checked: Prefs.depthEffect, action: () => Prefs.depthEffect = !Prefs.depthEffect },
        { sep: true },
        { text: "Edit on the Desktop", checked: Prefs.clockOnDesktop, action: () => Prefs.clockOnDesktop = !Prefs.clockOnDesktop },
        { text: "Clock Settings…", icon: "settings", action: () => Shell.openSettings("clock") },
        { text: "Hide Clock", icon: "visibility_off", action: () => Prefs.desktopClock = false }
    ]

    // right-click on the desktop
    readonly property var desktop: [
        { text: "New Folder", icon: "create_new_folder", action: () => Quickshell.execDetached(["sh", "-c", 'd="$HOME/Desktop"; mkdir -p "$d"; n="untitled folder"; i=2; while [ -e "$d/$n" ]; do n="untitled folder $i"; i=$((i+1)); done; mkdir "$d/$n" && exec "$1" "$d"', "new", filesCmd]) },
        { text: "Open Desktop Folder", icon: "folder_open", action: () => open(home + "/Desktop") },
        { text: "Open in Terminal", icon: "terminal", action: () => Quickshell.execDetached(["foot", "-D", home + "/Desktop"]) },
        { sep: true },
        { text: "Use Stacks", icon: "stacks", checked: Prefs.deskStacks, enabled: Prefs.deskIcons, action: () => { DeskFiles.open = ""; Prefs.deskStacks = !Prefs.deskStacks; } },
        { sep: true },
        { text: "Change Wallpaper…", icon: "wallpaper", action: () => Shell.openSettings("wallpaper") },
        { text: "Next Wallpaper", icon: "skip_next", action: () => Wall.next() },
        { text: "Edit Widgets…", icon: "widgets", action: () => Shell.widgetEdit = true },
        { text: "Edit Clock…", icon: "schedule", action: () => { Prefs.desktopClock = true; if (Prefs.clockOnDesktop) Shell.clockEdit = true; else Shell.openSettings("clock"); } },
        { sep: true },
        { text: "Appearance", icon: "contrast", sub: [
            { text: "Light", checked: !Prefs.dark, action: () => Prefs.dark = false },
            { text: "Dark", checked: Prefs.dark, action: () => Prefs.dark = true },
            { sep: true },
            { text: "Clear Glass", checked: Prefs.glassStyle === "clear", action: () => Prefs.glassStyle = "clear" },
            { text: "Tinted Glass", checked: Prefs.glassStyle === "tinted", action: () => Prefs.glassStyle = "tinted" }
        ] },
        { text: "Show", icon: "visibility", sub: [
            { text: "Clock", checked: Prefs.desktopClock, action: () => Prefs.desktopClock = !Prefs.desktopClock },
            { text: "Depth Effect", checked: Prefs.depthEffect, action: () => Prefs.depthEffect = !Prefs.depthEffect },
            { text: "Desktop Files", checked: Prefs.deskIcons, action: () => Prefs.deskIcons = !Prefs.deskIcons },
            { text: "Widgets", checked: Prefs.widgets, action: () => Prefs.widgets = !Prefs.widgets },
            { text: "Dynamic Island", checked: Prefs.island, action: () => Prefs.island = !Prefs.island }
        ] },
        { sep: true },
        { text: "Mission Control", icon: "view_carousel", action: () => Shell.toggleOverlay("mission") },
        { text: "System Settings…", icon: "settings", action: () => Shell.openSettings("") }
    ]

    readonly property var appMenu: finder ? [
        { text: "About " + appName, enabled: false },
        { sep: true },
        { text: "Settings…", action: () => app === fileManager ? sendKeys("CTRL", "comma") : Shell.openSettings("") },
        { sep: true },
        { text: "Empty Trash…", shortcut: "⇧⌘⌫", action: () => Shell.confirm("trash") },
        { sep: true },
        { text: "Hide Others", shortcut: "⌥⌘H", action: () => Windows.hideOthers(app) },
        { text: "Show All", action: () => Windows.showAll() }
    ] : [
        { text: "About " + appName, enabled: false },
        { sep: true },
        ...(app === "rice.ripple" ? [{ text: "Settings…", action: () => sendKeys("CTRL", "comma") }, { sep: true }] : []),
        { text: "Hide " + appName, shortcut: "⌘H", action: () => Windows.hideApp(app) },
        { text: "Hide Others", shortcut: "⌥⌘H", action: () => Windows.hideOthers(app) },
        { text: "Show All", action: () => Windows.showAll() },
        { sep: true },
        { text: "Quit " + appName, shortcut: "⌥⌘Q", action: () => Windows.quitApp(app) }
    ]

    readonly property var file: [
        { text: finder ? "New Finder Window" : "New Window", shortcut: "⌘N", action: () => finder ? Quickshell.execDetached([filesCmd]) : app === "rice.ripple" ? sendKeys("CTRL", "N") : Apps.launchId(app) },
        ...own("File"),
        { text: "New Terminal Here", action: () => Quickshell.execDetached(["foot"]) },
        { sep: true },
        { text: "Close Window", shortcut: "⌘Q", enabled: win !== null, action: () => Windows.close(win) }
    ]

    readonly property var edit: [
        { text: "Undo", shortcut: "⌘Z", enabled: win !== null, action: () => sendKeys("CTRL", "Z") },
        { text: "Redo", shortcut: "⇧⌘Z", enabled: win !== null, action: () => sendKeys("CTRL SHIFT", "Z") },
        { sep: true },
        { text: "Cut", shortcut: "⌘X", enabled: win !== null, action: () => sendKeys("CTRL", "X") },
        { text: "Copy", shortcut: "⌘C", enabled: win !== null, action: () => sendKeys("CTRL", "C") },
        { text: "Paste", shortcut: "⌘V", enabled: win !== null, action: () => sendKeys("CTRL", "V") },
        { text: "Select All", shortcut: "⌘A", enabled: win !== null, action: () => sendKeys("CTRL", "A") },
        { sep: true },
        { text: "Look Up", shortcut: "⌃⌘D", action: () => Shell.toggleOverlay("lookup") },
        { text: Words.speaking ? "Stop Speaking" : "Start Speaking", shortcut: "⌥⎋", action: () => Words.speakSelection() },
        { text: "Emoji & Symbols", shortcut: "⌃⌘Space", action: () => Shell.toggleOverlay("emoji") },
        { sep: true },
        { text: "Find", shortcut: "⌘F", enabled: win !== null, action: () => sendKeys("CTRL", "F") }
    ]

    readonly property var view: [
        { text: Windows.split ? "Exit Full Screen" : "Enter Full Screen", shortcut: "⌃⌘F", enabled: win !== null, action: () => Windows.windowOp("fullscreen") },
        ...own("View"),
        { sep: true },
        { text: "Stage Manager", icon: "view_sidebar", checked: Prefs.stageManager, action: () => { if (!Prefs.stageManager) Prefs.tiling = false; Prefs.stageManager = !Prefs.stageManager; } },
        { text: "Tiling Mode", checked: Prefs.tiling, action: () => Shell.setTiling(!Prefs.tiling) },
        { text: "Show Dock", checked: !Prefs.dockAutohide, action: () => Prefs.dockAutohide = !Prefs.dockAutohide },
        { sep: true },
        { text: "Mission Control", shortcut: "⌘↑", action: () => Shell.toggleOverlay("mission") },
        { text: "Launchpad", shortcut: "⌘A", action: () => Shell.toggleOverlay("launchpad") }
    ]

    readonly property var go: [
        { text: "Home", icon: "home", action: () => open(home) },
        { text: "Desktop", icon: "desktop_windows", action: () => open(home + "/Desktop") },
        { text: "Documents", icon: "description", action: () => open(home + "/Documents") },
        { text: "Downloads", icon: "download", action: () => open(home + "/Downloads") },
        { text: "Pictures", icon: "image", action: () => open(home + "/Pictures") },
        { sep: true },
        { text: "Applications", icon: "apps", action: () => Shell.toggleOverlay("launchpad") },
        { text: "Computer", icon: "computer", action: () => open("/") },
        { text: "Trash", icon: "delete", action: () => open("trash:///") }
    ]

    function desktops(): var {
        const ids = Hyprland.workspaces.values.filter(w => w.id > 0 && w.id < 101).map(w => w.id);
        const n = Math.max(4, ...ids) + 1;
        const cur = win?.workspace?.id ?? -1;
        const out = [];
        for (let i = 1; i <= Math.min(n, 9); i++)
            out.push({ text: "Desktop " + i, checked: cur === i, action: () => Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${i}, follow = false })`) });
        return out;
    }

    function windowMenu(): var {
        const items = [
            { text: "Minimize", shortcut: "⌘M", enabled: win !== null, action: () => Windows.minimize(win) },
            { text: "Zoom", enabled: win !== null, action: () => Windows.windowOp("zoom") },
            { text: "Fill", shortcut: "⌃⌘↑", enabled: win !== null, action: () => lua("MAC.tile('fill')") },
            { text: "Center", shortcut: "⌃⌘↓", enabled: win !== null, action: () => lua("MAC.tile('center')") },
            { sep: true },
            { text: "Move & Resize", enabled: win !== null, sub: [
                { header: "Halves" },
                { text: "Left", icon: "splitscreen_left", action: () => lua("MAC.tile('left')") },
                { text: "Right", icon: "splitscreen_right", action: () => lua("MAC.tile('right')") },
                { text: "Top", icon: "splitscreen_top", action: () => lua("MAC.tile('top')") },
                { text: "Bottom", icon: "splitscreen_bottom", action: () => lua("MAC.tile('bottom')") },
                { sep: true },
                { header: "Quarters" },
                { text: "Top Left", action: () => lua("MAC.tile('tl')") },
                { text: "Top Right", action: () => lua("MAC.tile('tr')") },
                { text: "Bottom Left", action: () => lua("MAC.tile('bl')") },
                { text: "Bottom Right", action: () => lua("MAC.tile('br')") }
            ] },
            { text: "Full-Screen Split", enabled: win !== null, sub: [
                { text: "Left of Screen", icon: "splitscreen_left", shortcut: "⌃⇧⌘←", action: () => lua("MAC.split('left')") },
                { text: "Right of Screen", icon: "splitscreen_right", shortcut: "⌃⇧⌘→", action: () => lua("MAC.split('right')") }
            ] },
            { text: "Move to Desktop", enabled: win !== null, sub: desktops() },
            { text: "Keep on All Desktops", checked: win?.lastIpcObject?.pinned ?? false, enabled: win !== null, action: () => Windows.windowOp("pin") },
            { text: "Float Window", checked: win?.lastIpcObject?.floating ?? false, enabled: win !== null, action: () => Windows.windowOp("float") },
            { sep: true },
            { text: "Bring All to Front", enabled: app !== "", action: () => Windows.activateApp(app) }
        ];
        const wins = app ? Windows.forApp(app).filter(t => !Windows.isSpecial(t)) : [];
        if (wins.length) {
            items.push({ sep: true });
            for (const t of wins.slice(0, 12))
                items.push({ text: t.title || appName, checked: t === Windows.active, action: () => Windows.focus(t) });
        }
        return items;
    }

    readonly property var help: [
        { text: "Search", icon: "search", action: () => Shell.toggleOverlay("spotlight") },
        { sep: true },
        { text: "Keyboard Shortcuts", shortcut: "⌘/", action: () => Shell.openSettings("keyboard") },
        { text: "About This Computer", action: () => Shell.aboutOpen = true }
    ]

    // titles shown after the bold app name
    readonly property var titles: finder ? ["File", "Edit", "View", "Go", "Window", "Help"] : ["File", "Edit", "View", "Window", "Help"]
    // every menu entry has its symbol, as on macOS 26
    readonly property var symbols: ({ "System Settings…": "settings", "Settings…": "settings", "Software Update…": "deployed_code_update", "Force Quit…": "dangerous", "Sleep": "bedtime", "Restart…": "restart_alt", "Shut Down…": "power_settings_new",
        "Lock Screen": "lock", "Log Out": "account_circle", "About": "info", "About This Computer": "computer", "Empty Trash…": "delete_sweep", "Hide": "visibility_off", "Hide Others": "filter_none", "Show All": "visibility", "Quit": "cancel",
        "New Finder Window": "add_to_photos", "New Window": "add_to_photos", "New Terminal Here": "terminal", "Close Window": "close", "Undo": "undo", "Redo": "redo", "Cut": "content_cut", "Copy": "content_copy", "Paste": "content_paste",
        "Select All": "select_all", "Emoji & Symbols": "mood", "Look Up": "menu_book", "Start Speaking": "text_to_speech", "Stop Speaking": "stop_circle", "Find": "search", "Enter Full Screen": "open_in_full", "Exit Full Screen": "close_fullscreen", "Full-Screen Split": "vertical_split", "Tiling Mode": "grid_view", "Show Dock": "dock_to_bottom", "Mission Control": "view_carousel", "Launchpad": "apps", "Minimize": "remove_circle", "Zoom": "add_circle",
        "Fill": "fullscreen", "Center": "center_focus_weak", "Move & Resize": "splitscreen_left", "Move to Desktop": "desktop_windows", "Keep on All Desktops": "push_pin", "Float Window": "picture_in_picture", "Bring All to Front": "flip_to_front",
        "Keyboard Shortcuts": "keyboard", "Open": "open_in_new", "Keep in Dock": "dock_to_bottom", "Rename…": "edit", "Show All Windows": "select_window" })
    function sym(t: string): var { return symbols[t] ?? symbols[["Log Out ", "About ", "Hide ", "Quit "].find(p => t.startsWith(p))?.trim() ?? ""]; }
    function dress(l: var): var { return l.map(i => i.sep || i.icon || !i.text ? i : Object.assign({}, i, { icon: sym(i.text) })); }
    function items(title: string): var { return dress(raw(title)); }
    function raw(title: string): var {
        switch (title) {
        case "apple": return apple;
        case "app": return appMenu;
        case "File": return file;
        case "Edit": return edit;
        case "View": return view;
        case "Go": return go;
        case "Window": return windowMenu();
        case "Help": return help;
        }
        return [];
    }
}
