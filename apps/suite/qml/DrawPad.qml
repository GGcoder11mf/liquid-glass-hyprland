import QtQuick
import Kit
// A drawing in a note. Coordinates are 680 wide, whatever the window. Stroke: { t: pen | marker, c: "" (ink) or colour, w, p: [x, y, …] }
Item {
    id: d
    property var strokes: []
    property bool editing: false
    property real hv: 300                   // height in drawing units
    readonly property real k: width / 680
    property string tool: "pen"
    property string col: ""
    property real thick: 3
    property var undone: []
    property var past: []                   // before each change
    height: hv * k
    function ink(c) { return c || (Theme.dark ? "#f2f2f7" : "#1c1c1e"); }
    function change(l) { past = past.concat([strokes]); undone = []; strokes = l; }
    function undo() { if (!past.length) return; undone = undone.concat([strokes]); strokes = past[past.length - 1]; past = past.slice(0, -1); }
    function redo() { if (!undone.length) return; past = past.concat([strokes]); strokes = undone[undone.length - 1]; undone = undone.slice(0, -1); }
    function load(s) { past = []; undone = []; const m = /<!--strokes (.*?)-->/.exec(s); let l = []; try { l = m ? JSON.parse(m[1]) : []; } catch (e) {} const h = /viewBox="0 0 680 ([\d.]+)"/.exec(s); hv = h ? Number(h[1]) : 300; strokes = l; }
    function path(p) { let s = `M${p[0]} ${p[1]}`; if (p.length < 4) return s + "h0.01"; for (let i = 2; i + 3 < p.length; i += 2) s += `Q${p[i]} ${p[i + 1]} ${((p[i] + p[i + 2]) / 2).toFixed(1)} ${((p[i + 1] + p[i + 3]) / 2).toFixed(1)}`; return s + `L${p[p.length - 2]} ${p[p.length - 1]}`; }
    function svg() {
        return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 680 ${Math.round(hv)}" width="680" height="${Math.round(hv)}" fill="none" stroke-linecap="round" stroke-linejoin="round">\n<!--strokes ${JSON.stringify(strokes)}-->\n`
            + strokes.map(s => `<path d="${path(s.p)}" stroke="${s.c || "#1c1c1e"}" stroke-width="${s.w}"${s.t === "marker" ? ' stroke-opacity="0.38"' : ""}/>`).join("\n") + "\n</svg>\n";
    }
    onStrokesChanged: base.requestPaint()
    onKChanged: base.requestPaint()
    onHvChanged: base.requestPaint()
    Connections { target: Theme; function onDarkChanged() { base.requestPaint(); } }
    function stroke(c, s) {
        const p = s.p; c.beginPath(); c.lineCap = c.lineJoin = "round"; c.strokeStyle = ink(s.c); c.lineWidth = s.w; c.globalAlpha = s.t === "marker" ? 0.38 : 1;
        c.moveTo(p[0], p[1]); if (p.length < 4) c.lineTo(p[0] + 0.01, p[1]);
        for (let i = 2; i + 3 < p.length; i += 2) c.quadraticCurveTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2);
        if (p.length >= 4) c.lineTo(p[p.length - 2], p[p.length - 1]);
        c.stroke();
    }
    Rectangle { anchors.fill: parent; radius: 12; color: d.editing ? (Theme.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.45)) : "transparent"; border.width: d.editing ? 1.5 : 0; border.color: Qt.rgba(1, 0.62, 0.04, 0.6) }
    Canvas { id: base; anchors.fill: parent; onAvailableChanged: requestPaint(); onVisibleChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); c.scale(d.k, d.k); for (const s of d.strokes) d.stroke(c, s); } }
    Canvas { id: top; anchors.fill: parent; visible: d.editing; property var s: null; onSChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); if (!s) return; c.scale(d.k, d.k); d.stroke(c, s); } }

    // held still at the end: the line becomes straight, the circle round, the box square-cornered
    function neat(p) {
        const n = p.length / 2; if (n < 6) return p;
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9, area = 0;
        for (let i = 0; i < n; i++) { const x = p[2 * i], y = p[2 * i + 1], j = (i + 1) % n; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); area += x * p[2 * j + 1] - p[2 * j] * y; }
        const w = x1 - x0, h = y1 - y0, gap = Math.hypot(p[0] - p[2 * n - 2], p[1] - p[2 * n - 1]);
        if (gap > 0.3 * Math.max(w, h)) { const o = []; for (let i = 0; i <= 8; i++) o.push(p[0] + (p[2 * n - 2] - p[0]) * i / 8, p[1] + (p[2 * n - 1] - p[1]) * i / 8); return o; }
        const fill = Math.abs(area) / 2 / Math.max(1, w * h), o = [];
        if (fill > 0.88) { const q = [[x0, y0], [x1, y0], [x1, y1], [x0, y1], [x0, y0]]; for (let e = 0; e < 4; e++) for (let i = 0; i <= 12; i++) o.push(q[e][0] + (q[e + 1][0] - q[e][0]) * i / 12, q[e][1] + (q[e + 1][1] - q[e][1]) * i / 12); return o.map(v => +v.toFixed(1)); }
        const round = Math.abs(w - h) < 0.18 * Math.max(w, h), rx = round ? (w + h) / 4 : w / 2, ry = round ? rx : h / 2;
        for (let i = 0; i <= 48; i++) o.push(+((x0 + x1) / 2 + rx * Math.cos(i * Math.PI / 24)).toFixed(1), +((y0 + y1) / 2 + ry * Math.sin(i * Math.PI / 24)).toFixed(1));
        return o;
    }
    function rub(x, y) {
        const near = s => { const p = s.p; for (let i = 0; i < p.length; i += 2) if (Math.hypot(p[i] - x, p[i + 1] - y) < 9 + s.w / 2) return true; return false; };
        const l = strokes.filter(s => !near(s)); if (l.length !== strokes.length) { if (!ma.rubbed) { ma.rubbed = true; past = past.concat([strokes]); undone = []; } strokes = l; }
    }
    MouseArea {
        id: ma
        anchors.fill: parent; enabled: d.editing; visible: enabled; preventStealing: true
        cursorShape: Qt.CrossCursor
        property bool rubbed: false
        property bool fixed: false
        property point still
        onPressed: m => { rubbed = fixed = false; const x = +(m.x / d.k).toFixed(1), y = +(m.y / d.k).toFixed(1); if (d.tool === "eraser") return d.rub(x, y); top.s = { t: d.tool, c: d.col, w: d.tool === "marker" ? d.thick * 5 : d.thick, p: [x, y] }; still = Qt.point(x, y); hold.restart(); }
        onPositionChanged: m => {
            const x = +(Math.max(0, Math.min(width, m.x)) / d.k).toFixed(1), y = +(Math.max(0, m.y) / d.k).toFixed(1);
            if (d.tool === "eraser") return d.rub(x, y);
            if (!top.s || fixed) return;
            const p = top.s.p; if (Math.hypot(x - p[p.length - 2], y - p[p.length - 1]) < 1.6) return;
            if (Math.hypot(x - still.x, y - still.y) > 5) { still = Qt.point(x, y); hold.restart(); }
            top.s = Object.assign({}, top.s, { p: p.concat([x, Math.min(d.hv - 1, y)]) });
        }
        onReleased: { hold.stop(); if (!top.s) return; const s = top.s; top.s = null; d.change(d.strokes.concat([s])); let low = 0; for (let i = 1; i < s.p.length; i += 2) low = Math.max(low, s.p[i]); if (low > d.hv - 40 && d.hv < 900) d.hv += 140; }
        onCanceled: top.s = null
        Timer { id: hold; interval: 550; onTriggered: if (top.s && top.s.p.length > 11) { ma.fixed = true; top.s = Object.assign({}, top.s, { p: d.neat(top.s.p) }); } }
    }
}
