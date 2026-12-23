pragma Singleton
import QtQuick
import Quickshell

// What Control Centre can hold, and what it holds now (Prefs.ccItems: "id:WxH", in reading order; empty: the usual set).
Singleton {
    id: root
    readonly property int cols: 4
    readonly property int maxRows: 11
    readonly property var usual: ["network:2x1", "media:2x2", "bluetooth:1x1", "wifi:1x1", "focus:2x1", "dark:1x1", "night:1x1", "sound:4x1", "capture:1x1", "awake:1x1", "tiling:1x1", "colour:1x1"]
    readonly property var small: ["1x1", "2x1"]
    readonly property var groups: ["Connections", "Sound & Media", "Display", "Focus & Power", "Capture", "Windows", "Utilities"]
    // name: in the gallery; icon; s: sizes, first is the one it is added with
    readonly property var defs: ({
        network:   { g: 0, name: "Network",          icon: "lan",               s: ["2x1", "1x1"] },
        wifi:      { g: 0, name: "Wi-Fi",            icon: "wifi",              s: small },
        bluetooth: { g: 0, name: "Bluetooth",        icon: "bluetooth",         s: small },
        media:     { g: 1, name: "Now Playing",      icon: "music_note",        s: ["2x2", "4x1"] },
        sound:     { g: 1, name: "Sound",            icon: "volume_up",         s: ["4x1", "2x1"] },
        mute:      { g: 1, name: "Mute",             icon: "volume_off",        s: small },
        mic:       { g: 1, name: "Microphone",       icon: "mic",               s: small },
        ambience:  { g: 1, name: "Background Sounds", icon: "spa",              s: ["2x1", "1x1"] },
        dark:      { g: 2, name: "Dark Mode",        icon: "contrast",          s: small },
        night:     { g: 2, name: "Night Shift",      icon: "wb_twilight",       s: small },
        glass:     { g: 2, name: "Tinted Glass",     icon: "blur_on",           s: small },
        wallpaper: { g: 2, name: "Next Wallpaper",   icon: "wallpaper",         s: small },
        focus:     { g: 3, name: "Focus",            icon: "dark_mode",         s: ["2x1", "1x1"] },
        awake:     { g: 3, name: "Keep Awake",       icon: "coffee",            s: small },
        lock:      { g: 3, name: "Lock Screen",      icon: "lock",              s: small },
        sleep:     { g: 3, name: "Sleep",            icon: "bedtime",           s: small },
        power:     { g: 3, name: "Shut Down",        icon: "power_settings_new", s: small },
        capture:   { g: 4, name: "Screenshot",       icon: "screenshot_region", s: small },
        record:    { g: 4, name: "Screen Recording", icon: "screen_record",     s: small },
        text:      { g: 4, name: "Copy Text",        icon: "text_fields",       s: small },
        colour:    { g: 4, name: "Pick a Colour",    icon: "colorize",          s: small },
        stage:     { g: 5, name: "Stage Manager",    icon: "view_sidebar",      s: small },
        tiling:    { g: 5, name: "Tiling",           icon: "grid_view",         s: small },
        left:      { g: 5, name: "Tile Left",        icon: "splitscreen_left",  s: small },
        right:     { g: 5, name: "Tile Right",       icon: "splitscreen_right", s: small },
        fill:      { g: 5, name: "Fill Screen",      icon: "fullscreen",        s: small },
        mission:   { g: 5, name: "Mission Control",  icon: "view_quilt",        s: small },
        desktop:   { g: 5, name: "Show Desktop",     icon: "desktop_windows",   s: small },
        calculator: { g: 6, name: "Calculator",      icon: "calculate",         s: small },
        timer:     { g: 6, name: "Timer",            icon: "timer",             s: small },
        clock:     { g: 6, name: "Clock",            icon: "schedule",          s: small },
        note:      { g: 6, name: "Quick Note",       icon: "edit_note",         s: small },
        memos:     { g: 6, name: "Voice Memo",       icon: "graphic_eq",        s: small },
        monitor:   { g: 6, name: "Activity Monitor", icon: "monitoring",        s: small },
        clipboard: { g: 6, name: "Clipboard",        icon: "content_paste",     s: small },
        keyboard:  { g: 6, name: "Keyboard",         icon: "keyboard",          s: small },
        shelf:     { g: 6, name: "Shelf",            icon: "inventory_2",       s: small },
        apps:      { g: 6, name: "Launchpad",        icon: "apps",              s: small },
        widgets:   { g: 6, name: "Edit Widgets",     icon: "widgets",           s: small }
    })

    // ── the layout ──
    function parse(l: var): var {
        const seen = {};
        return l.map(e => { const [id, z] = String(e).split(":"), d = defs[id]; if (!d || seen[id]) return null; seen[id] = 1; const s = d.s.includes(z) ? z : d.s[0]; return { id: id, s: s, w: +s[0], h: +s[2] }; }).filter(x => x);
    }
    readonly property var list: parse(Prefs.ccItems.length ? Prefs.ccItems : usual)
    function save(l: var): void { const v = l.map(x => x.id + ":" + x.s); Prefs.ccItems = v.join() === usual.join() ? [] : v; }
    // each one goes to the first free place, row by row: { rows, at: { id: { c, r, w, h } } }
    function pack(l: var): var {
        const grid = [], at = {};
        let rows = 0;
        const free = (c, r, w, h) => { if (c + w > cols) return false; for (let y = r; y < r + h; y++) for (let x = c; x < c + w; x++) if (grid[y * cols + x]) return false; return true; };
        for (const i of l) {
            let k = 0;
            while (!free(k % cols, Math.floor(k / cols), i.w, i.h)) k++;
            const c = k % cols, r = Math.floor(k / cols);
            for (let y = r; y < r + i.h; y++) for (let x = c; x < c + i.w; x++) grid[y * cols + x] = 1;
            at[i.id] = { c: c, r: r, w: i.w, h: i.h };
            rows = Math.max(rows, r + i.h);
        }
        return { rows: rows, at: at };
    }
    function has(id: string): bool { return list.some(x => x.id === id); }
    function make(id: string, s: string): var { return parse([id + ":" + s])[0]; }
    function add(id: string): bool {
        const l = list.concat([make(id, "")]);
        if (has(id) || pack(l).rows > maxRows) return false;
        save(l); return true;
    }
    // an empty Control Centre is allowed to be short, not to be nothing
    function remove(id: string): void { if (list.length > 1) save(list.filter(x => x.id !== id)); }
    function resize(id: string, s: string): void { const l = list.map(x => x.id === id ? make(id, s) : x); if (pack(l).rows <= maxRows) save(l); }
    function nextSize(id: string): void { const x = list.find(y => y.id === id), s = defs[id].s; resize(id, s[(s.indexOf(x.s) + 1) % s.length]); }

    // ── what each one shows and does ──
    function icon(id: string): string {
        switch (id) {
        case "network": return Net.icon;
        case "wifi": return Net.wifiOn ? "wifi" : "wifi_off";
        case "bluetooth": return Bt.on ? "bluetooth" : "bluetooth_disabled";
        case "mic": return Audio.micMuted ? "mic_off" : "mic";
        case "capture": case "record": return Cap.recording ? "stop_circle" : defs[id].icon;
        }
        return defs[id].icon;
    }
    function lit(id: string): bool {
        switch (id) {
        case "network": return Net.online;
        case "wifi": return Net.wifiOn;
        case "bluetooth": return Bt.on;
        case "mute": return Audio.muted;
        case "mic": return Audio.micMuted;
        case "ambience": return Prefs.ambience;
        case "dark": return Prefs.dark;
        case "night": return Prefs.nightShift;
        case "glass": return Prefs.glassTint >= 0.5;
        case "focus": return Focus.on;
        case "awake": return Prefs.caffeine;
        case "stage": return Prefs.stageManager;
        case "tiling": return Prefs.tiling;
        case "capture": case "record": return Cap.recording;
        case "timer": return Shell.timerEnd > 0;
        case "shelf": return Shelf.open;
        case "keyboard": return Prefs.keyPanel;
        }
        return false;
    }
    function title(id: string): string { return id === "network" ? (Net.wired ? "Ethernet" : "Wi-Fi") : defs[id].name; }
    function sub(id: string): string {
        switch (id) {
        case "network": return Net.wired ? "Connected" : Net.label;
        case "wifi": return !Net.hasWifi ? "Not Available" : Net.wifiLabel === "Not Connected" ? "On" : Net.wifiLabel;
        case "bluetooth": return !Bt.on ? "Off" : Bt.connected.length ? Bt.connected[0].name : "On";
        case "mic": return Audio.micMuted ? "Off" : "On";
        case "ambience": return Ambience.label(Prefs.ambienceSound);
        case "focus": return Focus.on ? Focus.mode.name : "";
        case "mute": case "dark": case "night": case "glass": case "awake": case "stage": case "tiling": return lit(id) ? "On" : "Off";
        case "capture": case "record": return Cap.recording ? "Stop" : "";
        case "timer": return lit(id) ? "Stop" : "5 minutes";
        }
        return "";
    }
    function hint(id: string): string { const s = sub(id); return title(id) + (s ? ": " + s : ""); }
    function app(name: string): void { Shell.closeAll(); Shell.run("exec \"$HOME/.local/bin/rice-suite\" " + name); }
    // after the panel is gone, so it is neither in the picture nor in front of the window
    function later(cmd: string): void { Shell.closeAll(); Shell.run("sleep 0.3; " + cmd); }
    function tile(where: string): void { Shell.closeAll(); Shell.hypr('MAC.tile("' + where + '")'); }
    function act(id: string): void {
        switch (id) {
        case "network": if (Net.wired) Shell.togglePopup("network", -1); else Net.setWifi(!Net.wifiOn); break;
        case "wifi": if (Net.hasWifi) Net.setWifi(!Net.wifiOn); break;
        case "bluetooth": Bt.toggle(); break;
        case "mute": Audio.toggleMute(); break;
        case "mic": Audio.toggleMic(); break;
        case "ambience": Prefs.ambience = !Prefs.ambience; break;
        case "dark": Prefs.dark = !Prefs.dark; break;
        case "night": Shell.setNightShift(!Prefs.nightShift); break;
        case "glass": Prefs.glassTint = Prefs.glassTint >= 0.5 ? 0 : 1; break;
        case "wallpaper": Wall.next(); break;
        case "focus": Focus.toggle(); break;
        case "awake": Prefs.caffeine = !Prefs.caffeine; break;
        case "lock": Shell.closeAll(); Shell.lock(); break;
        case "sleep": Shell.closeAll(); Shell.run("systemctl suspend"); break;
        case "power": Shell.confirm("shutdown"); break;
        case "capture": Shell.closeAll(); if (Cap.recording) Cap.stop(); else Cap.show(""); break;
        case "record": Shell.closeAll(); if (Cap.recording) Cap.stop(); else Cap.show("rec-screen"); break;
        case "text": later("exec " + Menus.filesCmd.replace("files.sh", "ocr.sh")); break;
        case "colour": later("hyprpicker -a -f hex"); break;
        case "stage": if (!Prefs.stageManager && Prefs.tiling) Shell.setTiling(false); Prefs.stageManager = !Prefs.stageManager; break;
        case "tiling": Shell.setTiling(!Prefs.tiling); break;
        case "left": case "right": case "fill": tile(id); break;
        case "mission": Shell.toggleOverlay("mission"); break;
        case "desktop": Shell.closeAll(); Windows.showDesktop(); break;
        case "timer": if (Shell.timerEnd > 0) Shell.stopTimer(); else Shell.startTimer(300, "Timer"); break;
        case "calculator": case "clock": case "memos": case "monitor": app(id); break;
        case "note": app("notes --new"); break;
        case "clipboard": Shell.closePopup(); Shell.spotlight("clip"); break;
        case "keyboard": Shell.closeAll(); Prefs.keyPanel = !Prefs.keyPanel; break;
        case "shelf": Shell.closeAll(); Shelf.open = !Shelf.open; break;
        case "apps": Shell.toggleOverlay("launchpad"); break;
        case "widgets": Shell.closeAll(); Shell.widgetEdit = true; break;
        }
    }
    // the words of a wide one, or a right click
    function details(id: string): void {
        const panel = { network: "network", wifi: "network", bluetooth: "bluetooth", mute: "sound", mic: "sound", focus: "focus" }[id];
        if (panel) Shell.togglePopup(panel, -1);
        else if (id === "ambience") { Shell.closePopup(); Shell.openSettings("accessibility"); }
        else if (id === "timer") app("clock");
        else if (["dark", "glass"].includes(id)) { Shell.closePopup(); Shell.openSettings("appearance"); }
        else if (id === "wallpaper") { Shell.closePopup(); Shell.openSettings("wallpaper"); }
        else if (["night", "awake", "tiling"].includes(id)) act(id);
        else act(id);
    }
}
