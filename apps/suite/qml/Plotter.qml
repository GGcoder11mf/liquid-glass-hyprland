import QtQuick
import Kit
// Up to four functions of x. Drag to move, scroll to zoom, hover to read values.
Item {
    id: g
    property bool deg: false
    property var fs: Os.setting("graphs", ["sin(x)", "x^2/4-2", ""])
    readonly property var inks: ["#0a84ff", "#ff453a", "#30d158", "#ff9f0a"]
    property real cx: 0
    property real cy: 0
    property real unit: 44                       // pixels per 1
    property real hx: -1
    property var ys: []
    function set(i, t) { const l = fs.slice(); l[i] = t; fs = l; Os.setSetting("graphs", l); cv.requestPaint(); }
    function home() { cx = 0; cy = 0; unit = 44; }
    onCxChanged: cv.requestPaint(); onCyChanged: cv.requestPaint(); onUnitChanged: cv.requestPaint(); onDegChanged: cv.requestPaint(); onVisibleChanged: if (visible) cv.requestPaint()
    Connections { target: Theme; function onDarkChanged() { cv.requestPaint(); } }
    function at(x) { return fs.map(f => { if (!f.trim()) return null; const r = Sys.plot(f, x, x, 1, deg); return r.ok ? r.y[0] : null; }); }
    function num(v) { return Math.abs(v) >= 1e5 || v !== 0 && Math.abs(v) < 1e-3 ? v.toExponential(2) : String(Math.round(v * 1000) / 1000).replace("-", "−"); }
    Rectangle {
        id: area
        width: parent.width; height: parent.height - lst.height - 12; radius: 14; clip: true
        color: Theme.fill; border.width: 1; border.color: Theme.separator
        Canvas {
            id: cv
            anchors.fill: parent; anchors.margins: 1
            onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), W = width, H = height, u = g.unit, X = x => W / 2 + (x - g.cx) * u, Y = y => H / 2 - (y - g.cy) * u;
                c.reset();
                const raw = 70 / u, p = Math.pow(10, Math.floor(Math.log10(raw))), st = [1, 2, 5, 10].map(k => k * p).find(k => k >= raw), ink = Theme.dark ? "255,255,255" : "0,0,0";
                c.font = `11px "${Theme.font}"`; c.lineWidth = 1;
                const x0 = g.cx - W / 2 / u, x1 = g.cx + W / 2 / u, y0 = g.cy - H / 2 / u, y1 = g.cy + H / 2 / u;
                const ax = Math.max(4, Math.min(W - 30, X(0) + 4)), ay = Math.max(12, Math.min(H - 5, Y(0) + 13));
                for (let i = Math.ceil(x0 / st); i * st <= x1; i++) { const x = Math.round(X(i * st)) + 0.5; c.strokeStyle = `rgba(${ink},${i ? 0.09 : 0.45})`; c.beginPath(); c.moveTo(x, 0); c.lineTo(x, H); c.stroke(); if (i) { c.fillStyle = `rgba(${ink},0.5)`; c.fillText(g.num(i * st), x + 3, ay); } }
                for (let i = Math.ceil(y0 / st); i * st <= y1; i++) { const y = Math.round(Y(i * st)) + 0.5; c.strokeStyle = `rgba(${ink},${i ? 0.09 : 0.45})`; c.beginPath(); c.moveTo(0, y); c.lineTo(W, y); c.stroke(); if (i) { c.fillStyle = `rgba(${ink},0.5)`; c.fillText(g.num(i * st), ax, y - 3); } }
                const n = Math.round(W * 1.5), errs = [];
                c.lineWidth = 2.4; c.lineJoin = "round";
                g.fs.forEach((f, k) => {
                    if (!f.trim()) { errs.push(""); return; }
                    const r = Sys.plot(f, x0, x1, n, g.deg); errs.push(r.ok ? "" : r.error);
                    if (!r.ok) return;
                    c.strokeStyle = g.inks[k]; c.beginPath();
                    let pen = false, last = 0;
                    for (let i = 0; i < n; i++) {
                        const v = r.y[i], y = Y(v);
                        if (!isFinite(v)) { pen = false; continue; }
                        if (pen && Math.abs(y - last) > H * 2 && (y < 0) !== (last < 0)) pen = false;          // tan and 1/x: no line across the jump
                        const q = Math.max(-H * 4, Math.min(H * 5, y));
                        pen ? c.lineTo(i * W / (n - 1), q) : c.moveTo(i * W / (n - 1), q); pen = true; last = y;
                    }
                    c.stroke();
                });
                g.errs = errs;
            }
        }
        MouseArea {
            anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.CrossCursor
            property real px; property real py
            onPressed: m => { px = m.x; py = m.y; }
            onPositionChanged: m => { if (pressed) { g.cx -= (m.x - px) / g.unit; g.cy += (m.y - py) / g.unit; px = m.x; py = m.y; } g.hx = m.x; g.ys = g.at(g.cx + (m.x - width / 2) / g.unit); }
            onExited: g.hx = -1
            onDoubleClicked: g.home()
            onWheel: e => { const k = Math.pow(1.0015, e.angleDelta.y), n = Math.max(0.5, Math.min(20000, g.unit * k)), dx = e.x - width / 2, dy = height / 2 - e.y, o = g.unit; g.cx += dx / o - dx / n; g.cy += dy / o - dy / n; g.unit = n; }
        }
        Rectangle { visible: g.hx >= 0; x: g.hx; width: 1; height: parent.height; color: Theme.text3 }
        Repeater { model: 4; Rectangle { required property int index; readonly property var v: g.ys[index] ?? null; visible: g.hx >= 0 && v !== null && isFinite(v); x: g.hx - 5; y: area.height / 2 - ((v ?? 0) - g.cy) * g.unit - 5; width: 10; height: 10; radius: 5; color: g.inks[index]; border.width: 2; border.color: "white" } }
        Txt { visible: g.hx >= 0; x: 10; y: 8; height: 18; font.pixelSize: 12; color: Theme.text2; text: "x = " + g.num(g.cx + (g.hx - area.width / 2) / g.unit) }
        IconBtn { anchors { right: parent.right; top: parent.top; margins: 6 } icon: "center_focus_strong"; tip: "Back to the start"; onClicked: g.home() }
    }
    property var errs: []
    Column {
        id: lst
        anchors.bottom: parent.bottom; width: parent.width; spacing: 6
        Repeater {
            model: 3
            Item {
                id: ln
                required property int index
                width: lst.width; height: 30
                Rectangle { y: 9; width: 12; height: 12; radius: 6; color: g.inks[ln.index] }
                Txt { x: 20; height: 30; text: "y ="; color: Theme.text2 }
                Field { id: ff; x: 46; width: parent.width - 46 - (vl.visible ? 96 : 0); height: 30; text: g.fs[ln.index] ?? ""; placeholder: ln.index ? "Another function of x" : "for example  sin(x) + x/2"; clearable: true; onTextChanged: if (input.activeFocus || text === "") g.set(ln.index, text) }
                Txt { visible: !!g.errs[ln.index] && !!ff.text; anchors { right: ff.right; rightMargin: 30 } height: 30; color: Theme.orange; font.pixelSize: 12; text: g.errs[ln.index] ?? "" }
                Txt { id: vl; visible: g.hx >= 0 && (g.ys[ln.index] ?? null) !== null; anchors.right: parent.right; width: 88; height: 30; horizontalAlignment: Text.AlignRight; text: visible ? g.num(g.ys[ln.index]) : "" }
            }
        }
    }
}
