pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Clock faces: the catalogue, the time they show, and the digit tables they share.
// To add one: a line in `faces` and a Component with the same id in clock/Face.qml.
Singleton {
    id: root

    // font: uses Font/Weight · secs: can show seconds · full: spans the screen · home: [x, y] anchor when Position is Automatic
    // sky: tallest it gets on Automatic with depth, as a fraction of the screen (two rows must both stay readable)
    // date: above | below | top (centred at the top of the screen) · w: sizes offered as a desktop widget
    readonly property var faces: [
        { id: "classic", name: "Classic", group: "Numerals", font: true, secs: true, w: "smlx" },
        { id: "banner", name: "Billboard", group: "Numerals", font: true, secs: false, w: "mx" },
        { id: "duo", name: "Duo", group: "Numerals", font: true, secs: true, w: "sml" },
        { id: "serif", name: "Editorial", group: "Numerals", secs: true, w: "smlx" },
        { id: "wide", name: "Panorama", group: "Numerals", secs: true, w: "mx" },
        { id: "liquid", name: "Liquid", group: "Numerals", secs: false, w: "smx" },
        { id: "outline", name: "Outline", group: "Numerals", secs: true, w: "smx" },

        { id: "tall", name: "Skyline", group: "Tall", secs: true, sky: 0.33, w: "slt" },
        { id: "tower", name: "Tower", group: "Tall", secs: true, home: [0.5, 0], sky: 0.30, w: "slt" },
        { id: "stack", name: "Stacked", group: "Tall", font: true, secs: true, sky: 0.30, w: "slt" },

        { id: "seven", name: "Seven Segment", group: "Digital", secs: true, w: "smx" },
        { id: "flip", name: "Flip", group: "Digital", font: true, secs: true, w: "smx" },
        { id: "dots", name: "Dot Matrix", group: "Digital", secs: true, w: "smx" },
        { id: "pixel", name: "Pixel", group: "Digital", secs: true, w: "smx" }
    ]
    readonly property var groups: ["Numerals", "Tall", "Digital"]
    // where the desktop shows the clock (its digits and date, screen pixels); moving and resizing work on this
    property rect deskBox: Qt.rect(0, 0, 0, 0)
    property real deskFit: 1                 // how much Automatic shrank it
    property bool moving: false
    // from Automatic to a free position without a jump
    function release(w: real, h: real): void {
        if (Prefs.clockPos === "free") return;
        const b = deskBox, f = deskFit;
        Prefs.clockSize = Math.round(Prefs.clockSize * f * 100) / 100;
        Prefs.clockDX = (b.x + b.width / 2) / w; Prefs.clockDY = (b.y + b.height / 2) / h; Prefs.clockPos = "free";
    }
    // put the clock's centre at a point of the screen (fractions); snaps to the middle
    property bool snapX: false
    property bool snapY: false
    function putAt(x: real, y: real): void {
        snapX = Math.abs(x - 0.5) < 0.012; snapY = Math.abs(y - 0.5) < 0.014;
        Prefs.clockDX = snapX ? 0.5 : Math.max(0.03, Math.min(0.97, x));
        Prefs.clockDY = snapY ? 0.5 : Math.max(0.06, Math.min(0.94, y));
        Prefs.clockPos = "free";
    }
    function step(n: int): void { const i = faces.findIndex(f => f.id === current.id); Prefs.clockFace = faces[(i + n + faces.length) % faces.length].id; }
    function info(id: string): var { return faces.find(f => f.id === id) ?? faces[0]; }
    readonly property var current: info(Prefs.clockFace)

    // ── time ──
    property string fake: ""                 // "HH:MM:SS" for tests
    function parts(d: var): var {
        let H = d.getHours(), M = d.getMinutes(), S = d.getSeconds();
        if (fake) { const a = fake.split(":").map(Number); H = a[0]; M = a[1]; S = a[2] ?? 0; }
        const h12 = H % 12 || 12, z = n => String(n).padStart(2, "0"), h = Prefs.clock24h ? z(H) : String(h12);
        return { H: H, M: M, S: S, h12: h12, h: h, hh: Prefs.clock24h ? z(H) : z(h12), m: z(M), s: z(S), pm: Prefs.clock24h ? "" : (H < 12 ? "AM" : "PM"), hm: h + ":" + z(M) };
    }
    readonly property var sample: ({ H: 10, M: 8, S: 36, h12: 10, h: "10", hh: "10", m: "08", s: "36", pm: Prefs.clock24h ? "" : "AM", hm: "10:08" })

    // 5 × 7 dot font
    readonly property var dot: ({
        "0": "01110100011001110101110011000101110", "1": "00100011000010000100001000010001110", "2": "01110100010000100010001000100011111",
        "3": "11111000100010000010000011000101110", "4": "00010001100101010010111110001000010", "5": "11111100001111000001000011000101110",
        "6": "00110010001000011110100011000101110", "7": "11111000010001000100010000100001000", "8": "01110100011000101110100011000101110",
        "9": "01110100011000101111000010001001100" })
    // digits as 30 blobs along their stroke, for the liquid face: blobs travel from one digit to the next.
    // Unit box: 1 wide, 1.7 high.
    readonly property var blobs: { const o = {}; for (let i = 0; i < 10; i++) { const dx = (1 - strokeW(String(i), 1, 0.30)) / 2; o[i] = samples(stroke(String(i), 1, 1.7, 0.30), 30).map(p => [p[0] + dx, p[1]]); } return o; }
    function samples(d: string, n: int): var {
        const p = [];                        // fine polyline: [x, y, length so far]; a jump (M) adds no length
        let x = 0, y = 0, len = 0;
        const to = (a, b, jump) => { if (!jump) len += Math.hypot(a - x, b - y); p.push([a, b, len]); x = a; y = b; };
        for (const m of d.match(/[MLAC][^MLAC]*/g)) {
            const v = m.slice(1).trim().split(/[ ,]+/).map(Number), x0 = x, y0 = y;
            if (m[0] === "M") to(v[0], v[1], true);
            else if (m[0] === "L") for (let i = 1; i <= 8; i++) to(x0 + (v[0] - x0) * i / 8, y0 + (v[1] - y0) * i / 8);
            else if (m[0] === "C") for (let i = 1; i <= 16; i++) { const t = i / 16, u = 1 - t; to(u * u * u * x0 + 3 * u * u * t * v[0] + 3 * u * t * t * v[2] + t * t * t * v[4], u * u * u * y0 + 3 * u * u * t * v[1] + 3 * u * t * t * v[3] + t * t * t * v[5]); }
            else {
                const f = v[4], ex = v[5], ey = v[6];       // always quarter circles
                let cx = ex, cy = y0;
                if (((x0 - cx) * (ey - cy) - (y0 - cy) * (ex - cx) > 0) !== (f === 1)) { cx = x0; cy = ey; }
                const a = Math.atan2(y0 - cy, x0 - cx), r = v[0], q = (f ? 1 : -1) * Math.PI / 2;
                for (let i = 1; i <= 8; i++) to(cx + r * Math.cos(a + q * i / 8), cy + r * Math.sin(a + q * i / 8));
            }
        }
        const out = [];
        let k = 0;
        for (let i = 0; i < n; i++) { const w = len * i / (n - 1); while (k < p.length - 1 && p[k][2] < w - 1e-6) k++; const b = p[k], a = p[Math.max(0, k - 1)], q = b[2] - a[2] > 1e-9 ? (w - a[2]) / (b[2] - a[2]) : 1; out.push([a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q]); }
        return out;
    }

    // ── digits as strokes: the same line width at any width and height, round curves stay round ──
    function strokeW(c: string, w: real, s: real): real { return c === "1" ? Math.max(s * 1.0, Math.min(w * 0.52, s * 2.6)) : w; }
    function stroke(c: string, w: real, h: real, s: real): string {
        const L = s / 2, R = strokeW(c, w, s) - s / 2, T = s / 2, B = h - s / 2, H = B - T, M = T + H * 0.485;
        const r = Math.max(0.01, Math.min((R - L) / 2, (B - M) / 2, (M - T) / 2));
        const a = (x, y, f) => `A${r} ${r} 0 0 ${f} ${x} ${y}`;
        switch (c) {
        case "0": { const q = Math.min((R - L) / 2, H / 2); const b = (x, y) => `A${q} ${q} 0 0 1 ${x} ${y}`; return `M${(L + R) / 2} ${T}L${R - q} ${T}${b(R, T + q)}L${R} ${B - q}${b(R - q, B)}L${L + q} ${B}${b(L, B - q)}L${L} ${T + q}${b(L + q, T)}L${(L + R) / 2} ${T}`; }
        case "1": { const f = Math.max(0.01, R - L); return `M${L} ${T + Math.min(f * 0.85, H * 0.22)}L${R} ${T}L${R} ${B}`; }
        case "2": { const y = T + r + (M - T - r) * 0.35, k = B - y; return `M${L} ${T + r}${a(L + r, T, 1)}L${R - r} ${T}${a(R, T + r, 1)}L${R} ${y}C${R} ${y + k * 0.42} ${L} ${B - k * 0.42} ${L} ${B}L${R} ${B}`; }
        case "3": return `M${L} ${T + r}${a(L + r, T, 1)}L${R - r} ${T}${a(R, T + r, 1)}L${R} ${M - r}${a(R - r, M, 1)}L${L + (R - L) * 0.32} ${M}L${R - r} ${M}${a(R, M + r, 1)}L${R} ${B - r}${a(R - r, B, 1)}L${L + r} ${B}${a(L, B - r, 1)}`;
        case "4": { const x = L + (R - L) * 0.74, y = T + H * 0.70; return `M${x} ${B}L${x} ${T}L${L} ${y}L${R} ${y}`; }
        case "5": { const y = T + H * 0.42, q = Math.max(0.01, Math.min((R - L) / 2, (B - y) / 2)); const b = (x, z) => `A${q} ${q} 0 0 1 ${x} ${z}`; return `M${R} ${T}L${L} ${T}L${L} ${y}L${R - q} ${y}${b(R, y + q)}L${R} ${B - q}${b(R - q, B)}L${L + q} ${B}${b(L, B - q)}`; }
        case "6": return `M${R} ${T + r}${a(R - r, T, 0)}L${L + r} ${T}${a(L, T + r, 0)}L${L} ${B - r}${a(L + r, B, 0)}L${R - r} ${B}${a(R, B - r, 0)}L${R} ${M + r}${a(R - r, M, 0)}L${L + r} ${M}${a(L, M + r, 0)}`;
        case "7": { const x = L + (R - L) * 0.30; return `M${L} ${T}L${R} ${T}C${R} ${T + H * 0.38} ${x} ${T + H * 0.52} ${x} ${B}`; }
        case "8": return `M${L + r} ${M}${a(L, M - r, 1)}L${L} ${T + r}${a(L + r, T, 1)}L${R - r} ${T}${a(R, T + r, 1)}L${R} ${M - r}${a(R - r, M, 1)}L${L + r} ${M}${a(L, M + r, 0)}L${L} ${B - r}${a(L + r, B, 0)}L${R - r} ${B}${a(R, B - r, 0)}L${R} ${M + r}${a(R - r, M, 0)}`;
        case "9": { const N = T + B - M; return `M${L} ${B - r}${a(L + r, B, 0)}L${R - r} ${B}${a(R, B - r, 0)}L${R} ${T + r}${a(R - r, T, 0)}L${L + r} ${T}${a(L, T + r, 0)}L${L} ${N - r}${a(L + r, N, 0)}L${R - r} ${N}${a(R, N - r, 0)}`; }
        }
        return "";
    }

    IpcHandler {
        target: "clock"
        function face(id: string): void { Prefs.clockFace = id; }
        function list(): string { return root.faces.map(f => f.id).join(" "); }
        function fake(t: string): void { root.fake = t; }
    }
}
