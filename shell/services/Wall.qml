pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The wallpaper, as every surface sees it (desktop and lock screen draw the same picture).
//   hills  Glass Hills, drawn by a shader from `palette` (colours follow the clock)
//   image  a picture (optionally a second one for dark mode, or a slideshow)
//   set    dynamic wallpaper: Apple .heic, or a folder of pictures named by hour
//   video  live wallpaper (.mp4 .webm .mkv)
// `mask` is the picture's depth map from scripts/depth.py: everything nearer than `cut` is drawn in front of the clock.
Singleton {
    id: root
    readonly property string rice: Quickshell.env("HOME") + "/.config/hypr/rices/macos"
    readonly property string dir: rice + "/wallpapers"
    readonly property string cache: Quickshell.env("HOME") + "/.cache/macos-rice"

    readonly property string chosen: Prefs.dark && Prefs.wallpaperDark !== "" ? Prefs.wallpaperDark : Prefs.wallpaper
    readonly property bool isDir: chosen !== "" && !/\.[A-Za-z0-9]{2,5}$/.test(chosen)
    readonly property string kind: chosen === "" ? "hills" : /\.(mp4|webm|mkv|mov)$/i.test(chosen) ? "video"
        : isDir || /\.(heic|heif|avif)$/i.test(chosen) ? "set" : "image"

    // ── time of day (5-minute steps: one redraw each, nothing in between) ──
    property real fakeHour: -1                // ipc call wall hour 18.5 — preview / tests
    property real now: 12
    readonly property real hour: fakeHour >= 0 ? fakeHour : now
    function tick(): void { const d = new Date(); now = d.getHours() + Math.floor(d.getMinutes() / 5) * 5 / 60; }
    Component.onCompleted: { tick(); scan.running = true; probe.running = true; load(); }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.tick() }

    // ── picture sets ──
    property var frames: []
    property int lightFrame: -1
    readonly property string frame: {
        if (!frames.length) return "";
        let f = frames[frames.length - 1];     // before the first one of the day: last night's
        for (const x of frames) if (x.hour <= hour) f = x;
        return f.file;
    }
    readonly property string image: kind === "image" ? chosen : kind === "set" ? frame : ""
    readonly property string current: image !== "" ? image : dir + (Prefs.dark ? "/dark.png" : "/light.png")   // a file for hyprlock etc.
    property bool setFailed: false
    onChosenChanged: { frames = []; setFailed = false; unpack.running = false; Qt.callLater(load); }
    function load(): void { if (kind === "set" && !frames.length) unpack.running = true; }     // later: kind and command have caught up with chosen
    Process {
        id: unpack
        command: ["python3", root.rice + "/scripts/dynwall.py", root.chosen, root.cache]
        stdout: StdioCollector { onStreamFinished: { try { root.frames = JSON.parse(text).frames ?? []; } catch (e) { root.frames = []; } root.setFailed = root.kind === "set" && !root.frames.length; } }
    }

    // ── slideshow ──
    Timer { interval: Math.max(1, Prefs.wallRotate) * 60000; running: Prefs.wallRotate > 0 && root.kind === "image"; repeat: true; onTriggered: root.next() }
    function next(): void {
        const l = list.filter(f => /\.(jpe?g|png|webp)$/i.test(f));
        if (!l.length) return;
        Prefs.wallpaperDark = "";
        Prefs.wallpaper = l[(l.indexOf(Prefs.wallpaper) + 1) % l.length];
    }

    // ── depth: worked out once per picture by a local model, then cached; the model is gone again afterwards ──
    property string mask: ""
    property var depth: null                  // { cut, mode, subject, gw, gh, depth[], subj[], w, h }
    property bool cutting: false
    property bool depthFailed: false
    readonly property string wantMask: Prefs.depthEffect && image !== "" ? image : ""
    onWantMaskChanged: { mask = ""; depth = null; depthFailed = false; if (wantMask !== "") cutDelay.restart(); }
    Timer { id: cutDelay; interval: 250; onTriggered: { cut.running = false; cut.running = true; } }
    Process {
        id: cut
        property string src: ""
        command: ["sh", "-c", 'src=$1; c=$2/depth2; mkdir -p "$c"; k=$(printf %s "$src:$(stat -c %Y "$src")" | sha1sum | cut -c1-16)\n' +
            'py=$HOME/.local/share/macos-rice/depth/bin/python\n' +
            '[ -f "$c/$k.png" ] && [ -f "$c/$k.json" ] || nice -n 15 "$py" "$3" "$src" "$c/$k.png" >/dev/null 2>&1 || { echo none; exit; }\n' +
            'echo "$c/$k.png"; cat "$c/$k.json"',
            "cut", root.wantMask, root.cache, root.rice + "/scripts/depth.py"]
        onStarted: { src = root.wantMask; root.cutting = true; }
        onExited: root.cutting = false
        stdout: StdioCollector {
            onStreamFinished: {
                if (cut.src !== root.wantMask) return;
                const n = text.indexOf("\n"), a = text.slice(0, n);
                try { root.depth = JSON.parse(text.slice(n + 1)); root.mask = a; root.depthFailed = false; } catch (e) { root.depth = null; root.mask = ""; root.depthFailed = true; }
            }
        }
    }
    // the user's choice for this picture, or what the model found
    readonly property var pick: Prefs.wallDepth[image] ?? ({})
    readonly property string depthMode: pick.mode ?? depth?.mode ?? "near"      // near | subject | both
    readonly property real depthCut: pick.cut ?? depth?.cut ?? 0.5
    function setDepth(o: var): void { const d = Object.assign({}, Prefs.wallDepth); if (o === null) delete d[image]; else d[image] = Object.assign({}, d[image], o); Prefs.wallDepth = d; }

    readonly property bool layered: Prefs.depthEffect && (kind === "hills" || mask !== "" && depth !== null)
    // 0…1: is this point of the screen (fractions) in front of the clock?
    function front(x: real, y: real, asp: real): real {
        if (kind === "hills" || setFailed) {
            const e0 = 0.60 - 0.33 * Math.exp(-Math.pow((x - 0.665) / 0.125, 2)) - 0.17 * Math.exp(-Math.pow((x - 0.43) / 0.14, 2)) + 0.012 * Math.sin(x * 9 + 0.6);
            const e1 = 0.615 + 0.045 * Math.sin(x * 4.2 + 2.6) - 0.15 * Math.exp(-Math.pow((x - 0.14) / 0.17, 2)) - 0.05 * Math.exp(-Math.pow((x - 0.88) / 0.12, 2));
            return y > Math.min(e0, e1) ? 1 : 0;
        }
        const d = depth;
        if (!d) return 0;
        let u = x, v = y;
        const k = d.w / d.h / asp;                                       // picture shape / screen shape
        if (Prefs.wallFit === "fill") { if (k > 1) u = 0.5 + (x - 0.5) / k; else v = 0.5 + (y - 0.5) * k; }
        else if (Prefs.wallFit === "fit") { if (k > 1) v = 0.5 + (y - 0.5) * k; else u = 0.5 + (x - 0.5) / k; }
        if (u < 0 || u > 1 || v < 0 || v > 1) return 0;
        const i = Math.min(d.gh - 1, Math.floor(v * d.gh)) * d.gw + Math.min(d.gw - 1, Math.floor(u * d.gw));
        return depthMode !== "subject" && d.depth[i] / 255 > depthCut || depthMode !== "near" && (d.subj[i] ?? 0) > 127 ? 1 : 0;
    }
    // how much of a box is behind the scenery: [whole box, its most hidden eighth]
    function cover(x: real, y: real, w: real, h: real, asp: real): var {
        let all = 0, most = 0;
        for (let q = 0; q < 8; q++) {                    // four across, two down: about one digit each
            let c = 0;
            for (let i = 0; i < 5; i++) for (let j = 0; j < 4; j++) c += front(x + w * ((q % 4) * 5 + i + 0.5) / 20, y + h * ((q >> 2) * 4 + j + 0.5) / 8, asp);
            c /= 20; all += c / 8; most = Math.max(most, c);
        }
        return [all, most];
    }

    // ── Glass Hills palette: hour, sky top/mid/low, six ridges, sun colour, glow, sun x/y, stars ──
    readonly property var _keys: [
        [3.5,  "#050817", "#0d1440", "#2a2560", "#2b2f6e", "#233a7c", "#4a2f86", "#8c3f7e", "#b8624c", "#2a1a55", "#cfd8ff", 0.26, 0.24, 0.20, 1.0],
        [4.8,  "#0a1030", "#241f5a", "#5a3c78", "#352f70", "#2f4288", "#543189", "#96457f", "#bf6750", "#2e1d5a", "#cfd8ff", 0.00, 0.24, 0.30, 0.8],
        [5.0,  "#0c1336", "#2a2260", "#6b4680", "#383172", "#33468c", "#57338b", "#9a4880", "#c26a52", "#301f5e", "#ffb27a", 0.00, 0.90, 0.70, 0.7],
        [6.6,  "#1f3470", "#7a5a9e", "#f6aa7e", "#5f4f94", "#5265ae", "#7e54a2", "#cc6892", "#ee9268", "#44337e", "#ffb27a", 0.75, 0.87, 0.56, 0.1],
        [9.0,  "#3f83d6", "#8fc0ee", "#fde3c8", "#7fa0dc", "#6f9be0", "#8f86d8", "#e294bb", "#ffb78d", "#5a62c4", "#fff0cf", 0.60, 0.82, 0.24, 0.0],
        [13.0, "#2d7fe0", "#7db9f2", "#dff0fb", "#6f9fe2", "#5fa3ea", "#8b90e6", "#e79ac6", "#ffc29b", "#5266cf", "#ffffff", 0.42, 0.30, 0.12, 0.0],
        [16.0, "#3b78cf", "#a3b3de", "#ffdcae", "#7f8fce", "#6d87cf", "#9276c6", "#e087ab", "#ffab7c", "#5450ae", "#ffe2ad", 0.65, 0.18, 0.30, 0.0],
        [17.6, "#36529f", "#cf8a92", "#ffbd74", "#7a5899", "#6562aa", "#96569c", "#d66488", "#f58c55", "#473180", "#ffb765", 0.90, 0.14, 0.52, 0.0],
        [19.0, "#16193f", "#5a3474", "#d2606e", "#43346f", "#35407f", "#5b3186", "#a34578", "#c4614d", "#301d60", "#ff8a66", 0.45, 0.11, 0.62, 0.4],
        [20.3, "#0a0d28", "#2a1f56", "#6a3a70", "#33306e", "#293b7d", "#4f3086", "#93417c", "#bb624c", "#2c1b58", "#ff8a66", 0.00, 0.09, 0.70, 0.8],
        [20.5, "#090c26", "#261d54", "#61376e", "#32306e", "#283b7d", "#4e3086", "#92417c", "#ba624c", "#2c1b58", "#cfd8ff", 0.00, 0.24, 0.32, 0.8],
        [22.0, "#050817", "#0d1440", "#2a2560", "#2b2f6e", "#233a7c", "#4a2f86", "#8c3f7e", "#b8624c", "#2a1a55", "#cfd8ff", 0.26, 0.24, 0.20, 1.0]
    ]
    readonly property var palette: paletteAt(Prefs.hillsMode === "time" || fakeHour >= 0 ? hour : Prefs.dark ? 23 : 12)
    function paletteAt(h: real): var {
        const K = _keys, n = K.length;
        let i = K.findIndex(k => k[0] > h), a, b, f;
        if (i <= 0) { a = K[n - 1]; b = K[0]; const span = b[0] + 24 - a[0]; f = ((h < b[0] ? h + 24 : h) - a[0]) / span; }
        else { a = K[i - 1]; b = K[i]; f = (h - a[0]) / (b[0] - a[0]); }
        const m = j => { const c = Qt.color(a[j]), d = Qt.color(b[j]); return Qt.rgba(c.r + (d.r - c.r) * f, c.g + (d.g - c.g) * f, c.b + (d.b - c.b) * f, 1); };
        const x = j => a[j] + (b[j] - a[j]) * f;
        const sun = m(10);
        return { top: m(1), mid: m(2), low: m(3), h: [m(4), m(5), m(6), m(7), m(8), m(9)], sun: Qt.rgba(sun.r, sun.g, sun.b, x(11)), pos: Qt.vector2d(x(12), x(13)), stars: x(14) };
    }
    // still pictures: warm at golden hour, dim and blue at night
    readonly property color timeTint: {
        if (!Prefs.wallTimeTint || kind !== "image") return "transparent";
        const h = hour, bump = (c, w) => Math.max(0, 1 - Math.abs(h - c) / w);
        const night = Math.min(1, Math.max(0, h >= 12 ? (h - 18.5) / 2.5 : (7 - h) / 2));
        const gold = Math.max(bump(7.2, 1.6), bump(17.8, 1.8));
        return night > gold ? Qt.rgba(0.02, 0.04, 0.16, 0.42 * night) : Qt.rgba(1, 0.5, 0.2, 0.16 * gold);
    }

    // ── is the strip behind the menu bar light? (the text flips to black) ──
    property bool lightImage: false
    readonly property bool lightTop: {
        if (kind !== "hills") return lightImage;
        const c = palette.top; return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.62;
    }
    // a moment later: the command must have caught up with the new picture, and an older run must be gone
    onImageChanged: if (image !== "") probeDelay.restart()
    Timer { id: probeDelay; interval: 80; onTriggered: { if (probe.running) restart(); else probe.running = true; } }
    Process {
        id: probe
        command: ["magick", root.current + "[0]", "-alpha", "off", "-crop", "100%x4%+0+0", "+repage", "-colorspace", "gray", "-scale", "1x1!", "-format", "%[fx:mean]", "info:"]
        stdout: StdioCollector { onStreamFinished: root.lightImage = Number(text.trim()) > 0.62 }
    }

    // ── what the Settings pane offers ──
    property var list: []
    property var sets: []
    function rescan(): void { scan.running = true; }
    Process {
        id: scan
        command: ["sh", "-c", "W=\"$HOME/Pictures/Wallpapers\"; find \"$W\" \"$HOME/Pictures\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) 2>/dev/null | sort -u | head -80; echo ==; find \"$W\" -maxdepth 1 \\( -iname '*.heic' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' -o -mindepth 1 -type d \\) 2>/dev/null | sort | head -40"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [a, b] = text.split("==\n");
                root.list = a.trim().split("\n").filter(x => x);
                root.sets = (b ?? "").trim().split("\n").filter(x => x);
            }
        }
    }
    IpcHandler {
        target: "wall"
        function hour(h: real): void { root.fakeHour = h; }       // -1 = real time
        function next(): void { root.next(); }
        function set(path: string): void { Prefs.wallpaperDark = ""; Prefs.wallpaper = path; }
        function layers(path: string, mode: string, cut: real): void { depth(path); const d = Object.assign({}, Prefs.wallDepth); d[path] = { mode: mode, cut: cut }; Prefs.wallDepth = d; }
        function depth(path: string): void { Prefs.depthEffect = true; Prefs.desktopClock = true; Prefs.wallpaperDark = ""; Prefs.wallpaper = path; }
        function info(): string { return JSON.stringify({ kind: root.kind, image: root.image, hour: root.hour, mask: root.mask, mode: root.depthMode, cut: root.depthCut, cutting: root.cutting, lightTop: root.lightTop, frames: root.frames.length }); }
    }
}
