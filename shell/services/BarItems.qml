pragma Singleton
import QtQuick
import Quickshell

// The menu bar's own items: which exist, and in what order they stand (Prefs.barOrder, left to right).
Singleton {
    id: root
    readonly property var defs: ({
        media:     { key: "barMedia",     name: "Now Playing",      icon: "music_note",        color: Theme.red },
        weather:   { key: "barWeather",   name: "Weather",          icon: "partly_cloudy_day", color: "#32ade6" },
        load:      { key: "barLoad",      name: "Processor",        icon: "speed",             color: "#34c759", sub: "How busy the processor is" },
        shortcuts: { key: "barShortcuts", name: "Shortcuts",        icon: "layers",            color: "#5e5ce6", sub: "While one is set to show there" },
        capture:   { key: "barCapture",   name: "Screen Capture",   icon: "screenshot_region", color: "#8e8e93" },
        awake:     { key: "barAwake",     name: "Keep Awake",       icon: "coffee",            color: "#ff9f0a" },
        focus:     { key: "barFocus",     name: "Focus",            icon: "dark_mode",         color: "#5e5ce6" },
        night:     { key: "barNight",     name: "Night Shift",      icon: "wb_twilight",       color: "#ff9f0a" },
        dark:      { key: "barDark",      name: "Dark Mode",        icon: "contrast",          color: "#1c1c1e" },
        sound:     { key: "barSound",     name: "Sound",            icon: "volume_up",         color: Theme.red },
        bluetooth: { key: "barBluetooth", name: "Bluetooth",        icon: "bluetooth",         color: "#0a84ff" },
        network:   { key: "barNetwork",   name: "Network",          icon: "lan",               color: "#0a84ff" },
        spotlight: { key: "barSpotlight", name: "Spotlight",        icon: "search",            color: "#8e8e93" }
    })
    readonly property var order: {
        const all = Object.keys(defs), o = (Prefs.barOrder ?? []).filter(k => all.includes(k));
        // something new keeps its usual neighbour
        all.forEach((k, i) => { if (!o.includes(k)) { const at = i > 0 ? o.indexOf(all[i - 1]) + 1 : 0; o.splice(at, 0, k); } });
        return o;
    }
    function move(id: string, to: int): void {
        const o = order.filter(k => k !== id);
        o.splice(Math.max(0, Math.min(o.length, to)), 0, id);
        if (o.join() !== order.join()) Prefs.barOrder = o;
    }
}
