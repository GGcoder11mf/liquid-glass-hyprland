pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Desktop widgets: catalogue, sizes, placement.
Singleton {
    id: root
    readonly property int unit: 160
    readonly property int gap: 20
    // Clear widgets are untinted glass with white content in both appearances (like iOS / macOS "Clear");
    // tinted ones follow light / dark.
    readonly property bool clear: Theme.clear && !Prefs.reduceTransparency
    readonly property bool lightInk: clear || Theme.dark
    readonly property color ink: clear ? "#ffffff" : Theme.text
    readonly property color ink2: clear ? Qt.rgba(1, 1, 1, 0.78) : Theme.text2
    readonly property color ink3: clear ? Qt.rgba(1, 1, 1, 0.55) : Theme.text3
    readonly property var sizes: ({ s: [160, 160], m: [340, 160], l: [340, 340], t: [160, 340], x: [700, 160], e: [700, 340] })
    readonly property var sizeNames: ({ s: "Small", m: "Medium", l: "Large", t: "Tall", x: "Wide", e: "Extra Large" })
    readonly property var types: [
        { type: "clock", name: "Clock", icon: "schedule", sizes: ["s"] },
        { type: "world", name: "World Clock", icon: "public", sizes: ["m"] },
        { type: "calendar", name: "Calendar", icon: "calendar_month", sizes: ["s", "m", "e"] },
        { type: "weather", name: "Weather", icon: "partly_cloudy_day", sizes: ["s", "m", "e"] },
        { type: "music", name: "Music", icon: "music_note", sizes: ["m"] },
        { type: "system", name: "System", icon: "memory", sizes: ["s", "m", "e"] },
        { type: "battery", name: "Batteries", icon: "battery_full", sizes: ["s", "m"] },
        { type: "notes", name: "Notes", icon: "sticky_note_2", sizes: ["s", "m", "l", "e"] },
        { type: "reminders", name: "Reminders", icon: "checklist", sizes: ["s", "m", "l"] },
        { type: "photo", name: "Photos", icon: "image", sizes: ["s", "m", "l", "e"] },
        { type: "stocks", name: "Stocks", icon: "trending_up", sizes: ["s", "m", "l"] },
        { type: "screentime", name: "Screen Time", icon: "hourglass_top", sizes: ["s", "m"] }
    ]
    // what apps and scripts offer (shell/data/widgets, ~/.local/share/rice/widgets), as gallery cards
    readonly property var appCards: AppWidgets.defs.map(d => ({ type: "app", name: d.name, icon: d.icon ?? "widgets", sizes: d.sizes, cfg: { app: d.id } }))
    // every clock face that suits a widget, as gallery cards
    readonly property var clockCards: Clocks.faces.filter(f => f.w).map(f => ({ type: "digital", name: f.name, icon: "schedule", sizes: f.w.split(""), cfg: { face: f.id } }))
    function info(t: string): var { return types.find(x => x.type === t) ?? (t === "app" ? { type: "app", name: "App Widget", icon: "widgets", sizes: ["s", "m", "l"] } : null) ?? (t === "digital" ? { type: "digital", name: "Digital Clock", icon: "schedule", sizes: ["s", "m", "l", "t", "x"] } : types[0]); }

    property string dragId: ""               // widget being dragged; a ghost follows the pointer
    property real dragX: 0
    property real dragY: 0

    function rect(d: var): rect { const s = sizes[d.size] ?? sizes.s; return Qt.rect(d.x, d.y, s[0], s[1]); }
    function hits(r: rect, except: string): bool {
        return Prefs.widgetOrder.some(id => {
            if (id === except || !Prefs.widgetData[id]) return false;
            const o = rect(Prefs.widgetData[id]);
            return r.x < o.x + o.width && o.x < r.x + r.width && r.y < o.y + o.height && o.y < r.y + r.height;
        });
    }
    // nearest free spot on the 20 px grid
    function place(size: string, x: real, y: real, except: string): point {
        const s = sizes[size], sw = Shell.screen?.width ?? 1920, sh = Shell.screen?.height ?? 1080;
        const maxX = sw - s[0] - 16, maxY = sh - s[1] - 90;
        let best = null, bd = 1e12;
        for (let gx = 24; gx <= maxX; gx += 20) for (let gy = 54; gy <= maxY; gy += 20) {
            const d = (gx - x) * (gx - x) + (gy - y) * (gy - y);
            if (d < bd && !hits(Qt.rect(gx, gy, s[0], s[1]), except)) { bd = d; best = Qt.point(gx, gy); }
        }
        return best ?? Qt.point(Math.max(8, Math.min(maxX, x)), Math.max(40, Math.min(maxY, y)));
    }
    function update(id: string, o: var): void {
        const m = Object.assign({}, Prefs.widgetData);
        m[id] = Object.assign({}, m[id], o);
        Prefs.widgetData = m;
    }
    function cfg(id: string, key: string, value: var): void {
        const c = Object.assign({}, Prefs.widgetData[id]?.cfg ?? {}); c[key] = value;
        update(id, { cfg: c });
    }
    function add(type: string, size: string, conf: var): void {
        // columns of 180 px, left edge first, then the right edge, then the middle
        const s = sizes[size], sw = Shell.screen?.width ?? 1920, sh = Shell.screen?.height ?? 1080;
        const xs = [], n = Math.floor((sw - 40) / 180);
        for (let i = 0; i < n; i++) xs.push(24 + 180 * i);
        const right = xs.map(x => sw - 24 - s[0] - (x - 24));
        let p = null;
        for (const x of [xs[0], xs[1], right[0], right[1], ...xs.slice(2)]) {
            for (let y = 54; y + s[1] <= sh - 90 && !p; y += 180) if (!hits(Qt.rect(x, y, s[0], s[1]), "")) p = Qt.point(x, y);
            if (p) break;
        }
        p = p ?? place(size, 24, 54, "");
        const id = "w" + Date.now().toString(36);
        update(id, { type: type, size: size, x: p.x, y: p.y, cfg: conf ?? {} });
        Prefs.widgetOrder = [...Prefs.widgetOrder, id];
        Prefs.widgets = true;
    }
    function remove(id: string): void {
        Prefs.widgetOrder = Prefs.widgetOrder.filter(x => x !== id);
        const m = Object.assign({}, Prefs.widgetData); delete m[id]; Prefs.widgetData = m;
    }
    function resize(id: string, size: string): void {
        const d = Prefs.widgetData[id], p = place(size, d.x, d.y, id);
        update(id, { size: size, x: p.x, y: p.y });
    }
    function menu(id: string): var {
        const d = Prefs.widgetData[id], i = info(d.type), names = sizeNames;
        const face = d.type === "digital" ? Clocks.info(d.cfg?.face ?? "classic") : null, app = d.type === "app" ? AppWidgets.info(d.cfg?.app) : null, sizes = face ? face.w.split("") : app?.sizes ?? i.sizes;
        const m = [{ header: face ? face.name : app?.name ?? i.name }];
        if (face) {
            for (const g of Clocks.groups) {
                const l = Clocks.faces.filter(f => f.group === g && f.w?.includes(d.size));
                if (l.length) m.push({ text: g + " Faces", icon: undefined, sub: l.map(f => ({ text: f.name, checked: f.id === face.id, action: () => cfg(id, "face", f.id) })) });
            }
            if (face.secs) m.push({ text: "Show Seconds", checked: d.cfg?.secs === true, action: () => cfg(id, "secs", !(d.cfg?.secs === true)) });
            m.push({ sep: true });
        }
        if (sizes.length > 1) for (const s of sizes) m.push({ text: names[s], checked: d.size === s, action: () => resize(id, s) });
        if (d.type === "photo") m.push({ sep: true }, { text: "Next Photo", action: () => cfg(id, "n", (d.cfg?.n ?? 0) + 1) });
        if (d.type === "stocks") m.push({ sep: true }, { text: "Edit Watchlist", checked: Stocks.editing === id, action: () => Stocks.editing = Stocks.editing === id ? "" : id });
        m.push({ sep: true }, { text: "Edit Widgets…", icon: undefined, action: () => Shell.widgetEdit = true }, { text: "Remove Widget", action: () => remove(id) });
        return m;
    }
}
