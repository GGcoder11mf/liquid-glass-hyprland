pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Applications: lookup by window class, icons, launching (with dock bounce + launch counts), search.
Singleton {
    id: root

    // every app, and those shown in Launchpad / Spotlight, sorted by name
    readonly property var list: { const h = new Set(Prefs.hiddenApps); return every.filter(e => !h.has(e.id)); }
    function hidden(id: string): bool { return Prefs.hiddenApps.includes(id); }
    function hide(id: string, on: bool): void { Prefs.hiddenApps = Prefs.hiddenApps.filter(x => x !== id).concat(on ? [id] : []); }
    readonly property var every: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && e.name)
        .sort((a, b) => label(a).localeCompare(label(b)))

    // ── Apple names (System Settings › Apps). The first installed app of each list gets the name, so two
    // file managers never both read "Files". Searching the original name still finds the app.
    readonly property var apple: [
        ["Files", "system-file-manager", ["rice.cove", "org.kde.dolphin", "thunar", "org.gnome.Nautilus", "nemo", "pcmanfm"]],
        ["Safari", "safari", ["rice.ripple", "zen", "firefox", "chromium", "org.garudalinux.firedragon", "brave-browser"]],
        ["Terminal", "", ["foot", "kitty", "Alacritty", "org.kde.konsole"]],
        ["Photos", "org.gnome.Photos", ["org.kde.gwenview", "org.gnome.Loupe", "imv"]],
        ["Music", "org.gnome.Music", ["org.kde.elisa", "org.gnome.Music"]],
        ["TV", "", ["rice.player", "vlc", "mpv"]],
        ["Notes", "org.gnome.Notes", ["rice.notes", "org.kde.kate", "org.kde.kwrite", "org.gnome.TextEditor", "obsidian"]],
        ["TextEdit", "accessories-text-editor", ["rice.textedit", "org.kde.kwrite"]],
        ["Mail", "internet-mail", ["org.mozilla.Thunderbird", "thunderbird", "org.gnome.Geary"]],
        ["Calculator", "org.gnome.Calculator", ["rice.calculator", "org.kde.kcalc", "org.gnome.Calculator"]],
        ["App Store", "Appstore", ["octopi", "org.kde.discover", "org.gnome.Software"]],
        ["Preview", "", ["rice.preview", "org.kde.okular", "org.gnome.Evince"]],
        ["Passwords", "", ["rice.passwords", "org.keepassxc.KeePassXC", "org.keepassxc.keepassxc"]],
        ["Screenshot", "", ["org.kde.spectacle"]],
        ["Activity Monitor", "", ["rice.monitor", "org.kde.plasma-systemmonitor", "gnome-system-monitor"]],
        ["Disk Utility", "", ["org.kde.partitionmanager", "gparted"]],
        ["System Information", "", ["org.kde.kinfocenter"]],
        ["Messages", "", ["org.kde.kdeconnect.sms"]],
        ["Phone Link", "", ["org.kde.kdeconnect.app"]],
        ["Archive Utility", "", ["org.kde.ark"]],
        ["Printers", "", ["cups"]],
        ["Chess", "", ["org.kde.knights"]],
        ["Minesweeper", "", ["org.kde.kmines"]],
        ["Solitaire", "", ["org.kde.kpat"]],
        ["Sudoku", "", ["org.kde.ksudoku"]]
    ]
    readonly property var alias: {               // desktop id -> { name, icon }
        const out = {};
        if (!Prefs.iosNames) return out;
        const have = new Set(DesktopEntries.applications.values.filter(e => !e.noDisplay && e.name).map(e => e.id));
        for (const [name, icon, ids] of apple) {
            const id = ids.find(i => have.has(i) && !(i in out));
            if (id) out[id] = { name: name, icon: id.startsWith("rice.") ? "" : icon };   // this desktop's own apps keep their icon
        }
        return out;
    }
    function label(e: var): string { return Prefs.appNames[e?.id] || alias[e?.id]?.name || (e?.name ?? ""); }
    function rename(id: string, name: string): void {
        const m = Object.assign({}, Prefs.appNames);
        if (name.trim()) m[id] = name.trim(); else delete m[id];
        Prefs.appNames = m;
    }

    property var launching: ({})             // desktop id -> launch time (dock bounce)
    signal launched(string id)

    // window class -> desktop entry (exact ids first; never fuzzy-match an empty string)
    function entry(id: string): var {
        const s = (id ?? "").trim();
        if (!s) return null;
        return DesktopEntries.byId(s)
            ?? DesktopEntries.byId(s.toLowerCase())
            ?? DesktopEntries.byId(s.split(".").pop().toLowerCase())
            ?? DesktopEntries.applications.values.find(e => e.startupClass && e.startupClass.toLowerCase() === s.toLowerCase())
            ?? DesktopEntries.heuristicLookup(s);
    }
    function idOf(cls: string): string { return cls === "org.quickshell" ? "settings" : entry(cls)?.id ?? cls; }
    function icon(id: string): string {
        if (id === "settings" || id === "org.quickshell") return Quickshell.iconPath("gnome-control-center", "preferences-system");
        if (id === "launchpad") return Quickshell.iconPath("rice.launchpad", "view-app-grid");
        if (id === "trash") return Quickshell.iconPath(Trash.full ? "user-trash-full" : "user-trash", "user-trash");
        const e = entry(id);
        const ai = alias[e?.id]?.icon;
        if (ai && Quickshell.iconPath(ai, true)) return Quickshell.iconPath(ai, true);
        return Quickshell.iconPath(e?.icon ?? (id ?? "").toLowerCase(), "application-x-executable");
    }
    function name(id: string): string {
        if (id === "launchpad") return "Launchpad";
        if (id === "settings" || id === "org.quickshell") return "System Settings";
        if (id === "trash") return "Trash";
        const e = entry(id);
        return e ? label(e) : id;
    }
    // does window class `cls` belong to desktop entry `id`?
    function matches(id: string, cls: string): bool {
        if (!id || !cls) return false;
        if (id === cls || id.toLowerCase() === cls.toLowerCase()) return true;
        const e = DesktopEntries.byId(id);
        if (e?.startupClass && e.startupClass.toLowerCase() === cls.toLowerCase()) return true;
        return idOf(cls) === id;
    }

    function launch(e: var): void {
        if (!e) return;
        const id = e.id ?? "";
        if (id === "launchpad") { Shell.toggleOverlay("launchpad"); return; }
        if (id === "settings") { Shell.openSettings(""); return; }
        Prefs.noteLaunch(id);
        const l = Object.assign({}, launching); l[id] = Date.now(); launching = l;
        launched(id);
        clearLaunch.restart();
        if (e.runInTerminal) Quickshell.execDetached(["foot", "-e", ...e.command]);
        else e.execute();
    }
    function launchId(id: string): void {
        if (id === "launchpad" || id === "settings") { launch({ id: id }); return; }
        launch(DesktopEntries.byId(id) ?? entry(id));
    }
    Timer { id: clearLaunch; interval: 6000; onTriggered: root.launching = ({}) }
    function stopBounce(id: string): void {
        if (!(id in launching)) return;
        const l = Object.assign({}, launching); delete l[id]; launching = l;
    }

    // fuzzy score: prefix > word-prefix > substring > subsequence; boosted by launch count
    function score(e: var, q: string): real {
        const n = label(e).toLowerCase();
        const g = ((e.name ?? "") + " " + (e.genericName ?? "") + " " + (e.keywords ?? []).join(" ") + " " + (e.id ?? "")).toLowerCase();
        let s = 0;
        if (n.startsWith(q)) s = 100;
        else if (n.split(/[\s\-_.]+/).some(w => w.startsWith(q))) s = 80;
        else if (n.includes(q)) s = 60;
        else if (g.includes(q)) s = 40;
        else {
            let i = 0;
            for (const ch of n) if (ch === q[i]) i++;
            if (i === q.length) s = 20;
        }
        if (s === 0) return 0;
        return s + Math.min(30, (Prefs.launches[e.id] ?? 0) * 2) - n.length * 0.05;
    }
    // hidden ones come last, and only when their name was really typed
    function search(q: string, limit: int): var {
        const s = q.trim().toLowerCase();
        if (!s) return [];
        const h = new Set(Prefs.hiddenApps);
        return every.map(e => { const v = score(e, s); return { e: e, s: !h.has(e.id) ? v : v >= 58 && s.length > 2 ? v / 1000 : 0 }; }).filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s).slice(0, limit).map(x => x.e);
    }
}
