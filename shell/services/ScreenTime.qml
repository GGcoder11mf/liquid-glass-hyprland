pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Screen Time: how long each app was in front (screentime.json, five weeks, never leaves this computer), limits per day, and downtime.
// days["2026-12-23"] = { apps: { id: { hour: seconds } }, unlocks, notes: { app: count }, more: { key: seconds granted, -1 for the day } }
Singleton {
    id: root
    readonly property bool on: Prefs.screenTime
    property bool loaded: false
    property var days: ({})
    property int rev: 0                      // counts up with every change: `days` is changed in place
    property string today: dayKey(new Date())
    property var block: null                 // { app, key, why: "limit" | "down", name, limit }: the panel in front of an app whose time is up
    readonly property var cats: ["Browsing", "Entertainment", "Productivity", "Games", "Social", "Other"]
    readonly property var light: ["#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#9a9aa0"]
    readonly property var dark: ["#338ced", "#e76624", "#00a888", "#d28e05", "#e24d8b", "#8e8e93"]
    function hue(i: int, night: bool): color { return (night ? dark : light)[i]; }

    function dayKey(d: date): string { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function back(n: int): string { const d = new Date(); return dayKey(new Date(d.getFullYear(), d.getMonth(), d.getDate() - n, 12)); }
    function span(s: real): string { const m = Math.round(s / 60), h = Math.floor(m / 60); return s > 0 && m === 0 ? "< 1 min" : h ? h + " h" + (m % 60 ? " " + m % 60 + " min" : "") : m + " min"; }
    property var catCache: ({})
    function cat(id: string): int {
        if (id in catCache) return catCache[id];
        const e = Apps.entry(id), c = (e?.categories ?? []).join(" "), s = (id + " " + (e?.name ?? "")).toLowerCase();
        const r = /discord|telegram|whatsapp|signal|slack|element|teams|instagram|messages|zoom/.test(s) || /InstantMessaging|Chat|VideoConference/.test(c) ? 4
            : /steam|lutris|heroic|minecraft|bottles|gamescope|retroarch|^wine|\.exe$/.test(s) || /\bGame\b/.test(c) ? 3
            : /ripple|firefox|chrom|brave|zen\b|safari|vivaldi|opera/.test(s) || /WebBrowser/.test(c) ? 0
            : /spotify|vlc|mpv|player|youtube|netflix|stremio|obs/.test(s) || /AudioVideo|Player|\bTV\b|Music/.test(c) ? 1
            : /foot|terminal|code|notes|textedit|calendar|calculator|preview|memos/.test(s) || /Development|Office|Graphics|TextEditor|TerminalEmulator|Education|Science/.test(c) ? 2 : 5;
        catCache[id] = r; return r;
    }

    // ── counting ──
    IdleMonitor { id: idle; enabled: root.on; timeout: 120; respectInhibitors: true }
    readonly property string current: on && loaded && !Shell.locked && !idle.isIdle ? Windows.activeApp : ""
    property string counted: ""
    property real since: 0
    onCurrentChanged: { settle(); check(); }
    function day(k: string): var { return days[k] ?? (days[k] = { apps: {}, unlocks: 0, notes: {}, more: {} }); }
    function settle(): void {
        const n = Date.now(), s = (n - since) / 1000, d = new Date(n), k = dayKey(d);
        if (counted && since && s > 0 && s < 120) {                       // longer: the computer slept
            const a = day(k).apps, h = a[counted] ?? (a[counted] = {}); h[d.getHours()] = Math.round(((h[d.getHours()] ?? 0) + s) * 10) / 10; dirty = true; rev++;
        }
        if (k !== today) { today = k; for (const x of Object.keys(days)) if (x < back(35)) delete days[x]; block = null; rev++; }
        since = n; counted = current;
    }
    property bool dirty: false
    Timer { interval: 20000; repeat: true; running: root.current !== ""; onTriggered: { root.settle(); root.check(); } }
    Timer { interval: Quickshell.env("MACOS_TEST") ? 3000 : 60000; repeat: true; running: root.dirty; onTriggered: root.save() }
    function save(): void { if (!loaded) return; file.setText(JSON.stringify(days)); dirty = false; }
    function clear(): void { days = {}; warned = {}; block = null; since = Date.now(); rev++; save(); }
    FileView {
        id: file
        path: Prefs.stateDir + "/screentime.json"; printErrors: false; atomicWrites: true
        onLoaded: { try { root.days = JSON.parse(text()) ?? {}; } catch (e) {} root.loaded = true; root.rev++; }
        onLoadFailed: root.loaded = true
    }
    Connections { target: Shell; function onLockedChanged(): void { if (!root.on || !root.loaded) return; if (!Shell.locked) { root.day(root.dayKey(new Date())).unlocks++; root.dirty = true; root.rev++; } else root.save(); } }
    function note(app: string): void { if (!on || !loaded || !app) return; const n = day(dayKey(new Date())).notes; n[app] = (n[app] ?? 0) + 1; dirty = true; rev++; }

    // ── adding up ──
    function apps(k: string): var {
        rev; const a = days[k]?.apps ?? {};
        return Object.keys(a).map(id => ({ id: id, s: Object.values(a[id]).reduce((x, y) => x + y, 0), cat: cat(id) })).filter(x => x.s >= 1).sort((x, y) => y.s - x.s);
    }
    function byCat(l: var): var { const r = [0, 0, 0, 0, 0, 0]; for (const x of l) r[x.cat] += x.s; return r; }
    function total(k: string): real { return apps(k).reduce((a, x) => a + x.s, 0); }
    function hours(k: string): var {
        rev; const a = days[k]?.apps ?? {}, r = Array.from({ length: 24 }, () => [0, 0, 0, 0, 0, 0]);
        for (const id in a) for (const h in a[id]) r[h][cat(id)] += a[id][h];
        return r;
    }
    function used(key: string): real { return key.startsWith("cat:") ? apps(today).filter(x => cats[x.cat] === key.slice(4)).reduce((a, x) => a + x.s, 0) : apps(today).find(x => x.id === key)?.s ?? 0; }
    function keyName(key: string): string { return key.startsWith("cat:") ? key.slice(4) : Apps.name(key); }

    // ── limits and downtime ──
    readonly property var always: ["settings", "foot", "rice.clock", "rice.calculator"]         // never locked out of these
    readonly property var down: { rev; const d = Prefs.stDown; return d.on ? Focus.span(d, new Date()) : null; }
    property var warned: ({})
    function setLimit(key: string, min: int): void { const l = Prefs.stLimits.filter(x => x.key !== key); Prefs.stLimits = min > 0 ? Prefs.stLimits.some(x => x.key === key) ? Prefs.stLimits.map(x => x.key === key ? { key: key, min: min } : x) : l.concat([{ key: key, min: min }]) : l; Qt.callLater(check); }
    function verdict(id: string): var {
        if (!id || always.includes(id)) return null;
        const more = days[today]?.more ?? {}, d = Prefs.stDown;
        if (d.on && Focus.span(d, new Date()) && !(d.allow ?? []).includes(id)) {
            const k = "down:" + id, m = more[k] ?? 0;
            if (m !== -1 && Date.now() / 1000 > m) return { app: id, key: k, why: "down", name: Apps.name(id), limit: 0 };
        }
        for (const l of Prefs.stLimits) {
            if (l.key !== id && l.key !== "cat:" + cats[cat(id)]) continue;
            const m = more[l.key] ?? 0; if (m === -1) continue;
            const left = l.min * 60 + m - used(l.key);
            if (left <= 0) return { app: id, key: l.key, why: "limit", name: keyName(l.key), limit: l.min };
            if (left <= 300 && l.min >= 10 && !warned[l.key + today]) {
                warned[l.key + today] = 1;
                Shell.islandEvent("hourglass_bottom", keyName(l.key), Math.max(1, Math.round(left / 60)) + " min left today", "#5e5ce6");
            }
        }
        return null;
    }
    // the panel takes the keyboard, so no window is in front meanwhile: it stays until it is answered or another app comes
    function check(): void {
        if (!on) { block = null; return; }
        if (!current) return;
        const v = verdict(current);
        if (JSON.stringify(v) !== JSON.stringify(block)) block = v;
    }
    function grant(min: int): void {                                     // -1: for today
        const b = block; if (!b) return;
        const m = day(today).more; m[b.key] = min < 0 ? -1 : b.why === "down" ? Date.now() / 1000 + min * 60 : used(b.key) - b.limit * 60 + min * 60;
        block = null; dirty = true; rev++; save();
    }
    function dismiss(): void { const b = block; block = null; if (b) for (const w of Windows.forApp(b.app)) if (!Windows.isSpecial(w)) Windows.minimize(w); }
    Connections { target: Prefs; function onStLimitsChanged(): void { Qt.callLater(root.check); } function onStDownChanged(): void { Qt.callLater(root.check); } }
}
