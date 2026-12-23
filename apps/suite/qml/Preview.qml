import QtQuick
import Kit
Frame {
    id: w
    width: 980; height: 680; minimumWidth: 560
    title: isPdf ? Sys.baseName(path) : pic.path ? Sys.baseName(pic.path) : "Preview"
    dim: full || show ? "black" : "transparent"
    property string path: ""
    readonly property bool isPdf: path.toLowerCase().endsWith(".pdf")
    property var files: []
    readonly property int at: files.indexOf(path)
    property real zoom: 1
    property bool fit: true
    property string mode: ""               // "" | crop | markup | tune
    property bool show: false              // slideshow
    property bool full: false
    lights: !full
    readonly property real fitZoom: pic.w > 0 ? Math.min((view.width - (show || full ? 0 : 40)) / pic.w, (view.height - (show || full ? 0 : 40)) / pic.h) : 1
    readonly property real z: fit ? Math.min(show || full ? 100 : 1, fitZoom) : zoom
    readonly property var globs: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.bmp", "*.svg", "*.tif", "*.tiff", "*.heic", "*.heif", "*.avif", "*.jxl", "*.ico", "*.pdf", "*.psd", "*.tga", "*.jp2", "*.qoi", "*.icns", "*.xcf", "*.kra", "*.dng", "*.cr2", "*.nef", "*.arw"]
    function open(p) { guard(() => load(p)); }
    function load(p) { mode = ""; path = p; fit = true; if (!p.toLowerCase().endsWith(".pdf")) { pic.load(p); files = pic.siblings(p); } }
    function go(n) { if (isPdf || files.length < 2) return; const i = ((at < 0 ? 0 : at) + n + files.length) % files.length; open(files[i]); }
    function guard(next) { if (!pic.modified || isPdf) return next(); ask.show({ title: `Save changes to “${Sys.baseName(pic.path)}”?`, text: "Your edits will be lost if you don’t save them.", buttons: [{ text: "Don’t Save", danger: true, action: () => { pic.modified = false; next(); } }, { text: "Cancel", cancel: true }, { text: "Save", primary: true, action: () => save(next) }] }); }
    function fail(t) { ask.show({ title: "The picture couldn’t be saved", text: t, buttons: [{ text: "OK", primary: true, cancel: true }] }); }
    function save(then) { if (!pic.writable(pic.path)) return saveAs(then); const r = pic.save(pic.path); if (r) return fail(r); if (then) then(); }
    function saveAs(then) { const n = Sys.baseName(pic.path), okx = pic.writable(pic.path); picker.show({ mode: "save", title: "Save As", dir: Sys.dirName(pic.path), name: okx ? n : n.replace(/\.[^.]*$/, "") + ".png", done: l => { let p = l[0]; if (!/\.[A-Za-z0-9]+$/.test(p)) p += ".png"; const r = pic.save(p); if (r) return fail(r); path = p; files = pic.siblings(p); if (then) then(); } }); }
    function trash() { const p = path, i = at, nx = files[i + 1] ?? files[i - 1]; pic.modified = false; if (!Sys.trash(p)) return ask.show({ title: "The file couldn’t be moved to the Trash", buttons: [{ text: "OK", primary: true, cancel: true }] }); if (nx) load(nx); else w.close(); }
    function setZoom(n, cx, cy) { n = Math.max(0.02, Math.min(40, n)); const o = z, px = (fl.contentX + cx - pic.x) / o, py = (fl.contentY + cy - pic.y) / o; zoom = n; fit = false; fl.contentX = Math.max(0, Math.min(Math.max(0, fl.contentWidth - fl.width), px * n + pic.x - cx)); fl.contentY = Math.max(0, Math.min(Math.max(0, fl.contentHeight - fl.height), py * n + pic.y - cy)); }
    function flip() { if (fit) setZoom(Math.max(1, z * 2), fl.width / 2, fl.height / 2); else fit = true; }
    function openDialog() { picker.show({ mode: "open", globs: globs, dir: path ? Sys.dirName(path) : Sys.folder("pictures"), done: l => w.open(l[0]) }); }
    // name, brightness, contrast, colour, warmth
    readonly property var looks: [["Enhance", 0.05, 0.14, 0.14, 0], ["Vivid", 0.02, 0.18, 0.42, 0.04], ["Warm", 0.04, 0.04, 0.10, 0.36], ["Cool", 0.02, 0.06, 0.04, -0.34], ["Faded", 0.12, -0.24, -0.26, 0.08], ["Mono", 0.02, 0.10, -1, 0], ["Noir", -0.06, 0.42, -1, 0], ["Silver", 0.12, -0.08, -1, 0]]
    function quick(a, done) { flash("Working…"); Os.quick(a, [path], (ok, out, err) => ok ? done(out) : flash(err || "That didn’t work")); }
    function setFull(on) { if (on !== full) { full = on; Os.fullscreen(); } }
    function slides(on) { if (on === show) return; show = on; setFull(on); fit = true; }
    onClosing: e => { if (pic.modified && !isPdf) { e.accepted = false; guard(() => { pic.modified = false; w.close(); }); } }
    Component.onCompleted: { const a = Sys.args.filter(x => !x.startsWith("-")); if (a.length) { load(Sys.local(a[0])); if (a.length > 1) files = a; if (Sys.args.includes("--markup")) mode = "markup"; } keys.forceActiveFocus(); }
    Timer { interval: 4000; running: w.show; repeat: true; onTriggered: w.go(1) }
    Shortcut { sequence: "Ctrl+O"; onActivated: w.openDialog() }
    Shortcut { sequence: "Ctrl+S"; enabled: !w.isPdf && pic.modified; onActivated: w.save() }
    Shortcut { sequence: "Ctrl+Shift+S"; enabled: !w.isPdf && w.path !== ""; onActivated: w.saveAs() }
    Shortcut { sequence: "Ctrl+C"; enabled: !w.isPdf; onActivated: { pic.copy(); w.flash("Copied"); } }
    Shortcut { sequence: "Ctrl+Z"; onActivated: pic.undo() }
    Shortcut { sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]; onActivated: pic.redo() }
    Shortcut { sequences: ["Ctrl++", "Ctrl+=", "+", "="]; enabled: !w.isPdf; onActivated: w.setZoom(w.z * 1.25, fl.width / 2, fl.height / 2) }
    Shortcut { sequences: ["Ctrl+-", "-"]; enabled: !w.isPdf; onActivated: w.setZoom(w.z / 1.25, fl.width / 2, fl.height / 2) }
    Shortcut { sequences: ["Ctrl+0", "0"]; enabled: !w.isPdf; onActivated: w.fit = true }
    Shortcut { sequences: ["Ctrl+1", "1"]; enabled: !w.isPdf; onActivated: w.setZoom(1, fl.width / 2, fl.height / 2) }
    Shortcut { sequence: "Ctrl+R"; enabled: !w.isPdf; onActivated: pic.rotate(90) }
    Shortcut { sequence: "Ctrl+Shift+R"; enabled: !w.isPdf; onActivated: pic.rotate(-90) }
    Shortcut { sequence: "Ctrl+I"; onActivated: inf.open = true }
    Shortcut { sequences: ["F5"]; enabled: !w.isPdf; onActivated: w.slides(!w.show) }
    Shortcut { sequences: ["F11"]; onActivated: w.setFull(!w.full) }
    Item {
        id: keys
        focus: true
        Keys.onPressed: e => {
            e.accepted = true;
            if (w.isPdf) { e.accepted = false; return; }
            if (e.key === Qt.Key_Left || e.key === Qt.Key_PageUp) w.go(-1); else if (e.key === Qt.Key_Right || e.key === Qt.Key_PageDown) w.go(1);
            else if (e.key === Qt.Key_Space && !w.mode) w.show ? w.go(1) : w.flip();
            else if (e.key === Qt.Key_Escape) { if (w.mode) { if (w.mode === "tune") pic.preview(0, 0, 0, 0); w.mode = ""; } else if (w.show) w.slides(false); else w.setFull(false); }
            else if (e.key === Qt.Key_Delete && !e.modifiers) w.trash();
            else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && w.mode === "crop") crop.apply();
            else e.accepted = false;
        }
    }
    function flash(t) { toast.text = t; tt.restart(); }

    Item {
        id: view
        readonly property real tools: w.mode ? 44 : 0
        y: w.full ? 0 : w.barH + tools; width: parent.width; height: parent.height - y
        Rectangle { anchors.fill: parent; visible: w.full; color: "black" }
        Flickable {
            id: fl
            anchors.fill: parent; visible: !w.isPdf && pic.w > 0; clip: true; boundsBehavior: Flickable.StopAtBounds
            interactive: w.mode === "" ; contentWidth: Math.max(width, pic.width + (w.fit ? 0 : 40)); contentHeight: Math.max(height, pic.height + (w.fit ? 0 : 40))
            Picture {
                id: pic
                width: Math.max(1, pic.w * wz); height: Math.max(1, pic.h * wz)
                readonly property real wz: rootWin.z
                x: Math.round((fl.contentWidth - width) / 2); y: Math.round((fl.contentHeight - height) / 2)
                visible: !anim.active
                // transparent pictures get a checkerboard
                onLoaded: chk.requestPaint()
            }
            Canvas { id: chk; z: -1; x: pic.x; y: pic.y; width: Math.min(pic.width, 4000); height: Math.min(pic.height, 4000); visible: ["PNG", "WEBP", "SVG", "SVGZ", "GIF", "ICO", "AVIF"].includes(pic.format); onPaint: { const c = getContext("2d"); c.clearRect(0, 0, width, height); c.fillStyle = Theme.dark ? "#2c2c2e" : "#ffffff"; c.fillRect(0, 0, width, height); c.fillStyle = Theme.dark ? "#3a3a3c" : "#e4e4e7"; for (let y = 0; y < height; y += 10) for (let x = (y / 10 % 2) * 10; x < width; x += 20) c.fillRect(x, y, Math.min(10, width - x), Math.min(10, height - y)); } onWidthChanged: requestPaint(); onHeightChanged: requestPaint() }
            Loader { id: anim; active: pic.animated && !pic.modified && !pic.loading; x: pic.x; y: pic.y; sourceComponent: AnimatedImage { source: Sys.url(pic.path); width: pic.width; height: pic.height; cache: false } }
            MouseArea {
                anchors.fill: parent; enabled: w.mode === ""; acceptedButtons: Qt.LeftButton | Qt.RightButton; propagateComposedEvents: true
                onClicked: m => { keys.forceActiveFocus(); if (m.button === Qt.RightButton) w.picMenu(); else m.accepted = false; }
                onDoubleClicked: m => { if (w.fit) w.setZoom(Math.max(1, w.z * 2), m.x - fl.contentX, m.y - fl.contentY); else w.fit = true; }
            }
            // crop
            Item {
                id: crop
                visible: w.mode === "crop"; x: pic.x; y: pic.y; width: pic.width; height: pic.height
                property rect r: Qt.rect(0, 0, 1, 1)       // in picture fractions
                property real ratio: 0
                function reset() { r = Qt.rect(0.08, 0.08, 0.84, 0.84); if (ratio) lock(); }
                function lock() { const a = ratio * pic.h / pic.w; let nw = r.width, nh = nw / a; if (nh > 1) { nh = 1; nw = a; } if (nw > 1) { nw = 1; nh = 1 / a; } r = Qt.rect(Math.min(r.x, 1 - nw), Math.min(r.y, 1 - nh), nw, nh); }
                function apply() { pic.crop(r.x * pic.w, r.y * pic.h, r.width * pic.w, r.height * pic.h); w.mode = ""; w.fit = true; keys.forceActiveFocus(); }
                readonly property color shade: Qt.rgba(0, 0, 0, 0.55)
                Rectangle { color: crop.shade; width: parent.width; height: box.y } Rectangle { color: crop.shade; y: box.y + box.height; width: parent.width; height: parent.height - y } Rectangle { color: crop.shade; y: box.y; width: box.x; height: box.height } Rectangle { color: crop.shade; x: box.x + box.width; y: box.y; width: parent.width - x; height: box.height }
                Item {
                    id: box
                    x: crop.r.x * crop.width; y: crop.r.y * crop.height; width: crop.r.width * crop.width; height: crop.r.height * crop.height
                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1.5; border.color: "white" }
                    Repeater { model: 2; Rectangle { required property int index; x: box.width * (index + 1) / 3; width: 1; height: box.height; color: Qt.rgba(1, 1, 1, 0.45) } } Repeater { model: 2; Rectangle { required property int index; y: box.height * (index + 1) / 3; height: 1; width: box.width; color: Qt.rgba(1, 1, 1, 0.45) } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.SizeAllCursor; property point p; property rect s; onPressed: m => { p = mapToItem(crop, m.x, m.y); s = crop.r; } onPositionChanged: m => { const q = mapToItem(crop, m.x, m.y); crop.r = Qt.rect(Math.max(0, Math.min(1 - s.width, s.x + (q.x - p.x) / crop.width)), Math.max(0, Math.min(1 - s.height, s.y + (q.y - p.y) / crop.height)), s.width, s.height); } }
                    Repeater { model: [[0, 0], [1, 0], [0, 1], [1, 1], [0.5, 0], [0.5, 1], [0, 0.5], [1, 0.5]]
                        Rectangle { id: hd; required property var modelData; x: modelData[0] * box.width - 6; y: modelData[1] * box.height - 6; width: 12; height: 12; radius: 6; color: "white"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.3); visible: !crop.ratio || (modelData[0] !== 0.5 && modelData[1] !== 0.5)
                            MouseArea { anchors { fill: parent; margins: -7 } onPositionChanged: m => { const q = mapToItem(crop, m.x, m.y), fx = Math.max(0, Math.min(1, q.x / crop.width)), fy = Math.max(0, Math.min(1, q.y / crop.height)), k = hd.modelData, c = crop.r, min = 0.02; let l = c.x, t = c.y, r = c.x + c.width, b = c.y + c.height; if (k[0] === 0) l = Math.min(fx, r - min); if (k[0] === 1) r = Math.max(fx, l + min); if (k[1] === 0) t = Math.min(fy, b - min); if (k[1] === 1) b = Math.max(fy, t + min); if (crop.ratio) { const a = crop.ratio * pic.h / pic.w; let nh = (r - l) / a; if (k[1] === 0) { if (b - nh < 0) { nh = b; } t = b - nh; } else { if (t + nh > 1) nh = 1 - t; b = t + nh; } const nw = nh * a; if (k[0] === 0) l = r - nw; else r = l + nw; } crop.r = Qt.rect(l, t, r - l, b - t); } } } }
                }
            }
            // markup
            Item {
                id: mk
                visible: w.mode === "markup"; x: pic.x; y: pic.y; width: pic.width; height: pic.height
                property string tool: "arrow"; property color col: "#ff3b30"; property real thick: 4
                property var pts: []
                readonly property real pw: thick * Math.max(1, Math.max(pic.w, pic.h) / 1200)       // so marks look alike on any size
                onPtsChanged: cv.requestPaint()
                Canvas {
                    id: cv
                    x: Math.max(0, fl.contentX - mk.x); y: Math.max(0, fl.contentY - mk.y); width: Math.min(fl.width, mk.width); height: Math.min(fl.height, mk.height)
                    onPaint: {
                        const c = getContext("2d"), p = mk.pts, t = mk.tool; c.reset(); if (!p.length) return; const k = w.z; c.translate(-x, -y); c.lineCap = "round"; c.lineJoin = "round"; c.strokeStyle = mk.col; c.fillStyle = mk.col; c.lineWidth = mk.pw * k;
                        const a = p[0], b = p[p.length - 1], ax = a.x * k, ay = a.y * k, bx = b.x * k, by = b.y * k; c.beginPath();
                        if (t === "pen" || t === "marker") { if (t === "marker") { c.globalAlpha = 0.4; c.lineWidth *= 4; c.lineCap = "butt"; } c.moveTo(ax, ay); for (let i = 1; i + 1 < p.length; i++) c.quadraticCurveTo(p[i].x * k, p[i].y * k, (p[i].x + p[i + 1].x) / 2 * k, (p[i].y + p[i + 1].y) / 2 * k); c.lineTo(bx + 0.01, by); c.stroke(); }
                        else if (t === "line") { c.moveTo(ax, ay); c.lineTo(bx, by); c.stroke(); }
                        else if (t === "arrow") { const h = Math.max(mk.pw * 4, 10) * k, n = Math.atan2(ay - by, ax - bx); c.moveTo(ax, ay); c.lineTo(bx + Math.cos(n) * h * 0.6, by + Math.sin(n) * h * 0.6); c.stroke(); c.beginPath(); c.moveTo(bx, by); c.lineTo(bx + Math.cos(n + 0.45) * h, by + Math.sin(n + 0.45) * h); c.lineTo(bx + Math.cos(n - 0.45) * h, by + Math.sin(n - 0.45) * h); c.closePath(); c.fill(); }
                        else { const x0 = Math.min(ax, bx), y0 = Math.min(ay, by), ww = Math.abs(bx - ax), hh = Math.abs(by - ay); if (t === "oval") { c.ellipse(x0, y0, ww, hh); c.stroke(); } else if (t === "blur") { c.fillStyle = "rgba(128,128,128,0.55)"; c.fillRect(x0, y0, ww, hh); } else { c.rect(x0, y0, ww, hh); c.stroke(); } }
                    }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: mk.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor; preventStealing: true
                    function pt(m) { return Qt.point(m.x / w.z, m.y / w.z); }
                    onPressed: m => { if (mk.tool === "text") return; mk.pts = [pt(m)]; }
                    onPositionChanged: m => { if (!mk.pts.length) return; let q = pt(m); if (m.modifiers & Qt.ShiftModifier && mk.tool !== "pen" && mk.tool !== "marker") { const a = mk.pts[0], dx = q.x - a.x, dy = q.y - a.y; if (mk.tool === "line" || mk.tool === "arrow") { const n = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * Math.PI / 4, l = Math.hypot(dx, dy); q = Qt.point(a.x + Math.cos(n) * l, a.y + Math.sin(n) * l); } else { const l = Math.max(Math.abs(dx), Math.abs(dy)); q = Qt.point(a.x + Math.sign(dx) * l, a.y + Math.sign(dy) * l); } } mk.pts = mk.tool === "pen" || mk.tool === "marker" ? mk.pts.concat([q]) : [mk.pts[0], q]; }
                    onReleased: { const p = mk.pts; mk.pts = []; if (p.length > 1 || (p.length && (mk.tool === "pen" || mk.tool === "marker"))) pic.draw(mk.tool, p, mk.col, mk.pw); }
                    onClicked: m => { if (mk.tool !== "text") return; const at = pt(m); w.ask.show({ title: "Add Text", field: "", placeholder: "Text", buttons: [{ text: "Cancel", cancel: true }, { text: "Add", primary: true, action: v => { if (v) pic.draw("text", [at], mk.col, mk.pw, v); keys.forceActiveFocus(); } }] }); }
                }
            }
        }
        WheelHandler { enabled: !w.isPdf; acceptedModifiers: Qt.ControlModifier; onWheel: e => w.setZoom(w.z * Math.pow(1.0018, e.angleDelta.y), point.position.x, point.position.y) }
        PinchHandler { enabled: !w.isPdf; target: null; onScaleChanged: d => w.setZoom(w.z * d, centroid.position.x, centroid.position.y) }
        Loader { id: pdf; anchors.fill: parent; active: w.isPdf; source: "PdfPane.qml"; onLoaded: { item.win = w; item.path = Qt.binding(() => w.path); keys.forceActiveFocus(); } }
        Column {
            anchors.centerIn: parent; spacing: 12; visible: !w.isPdf && !pic.loading && pic.w === 0
            Sym { anchors.horizontalCenter: parent.horizontalCenter; text: pic.error ? "broken_image" : "imagesmode"; size: 56; color: Theme.text3 }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; text: pic.error ? "This file can’t be opened: " + pic.error : "Open a picture or a PDF, or drop one here"; color: Theme.text2 }
            Btn { anchors.horizontalCenter: parent.horizontalCenter; text: "Open…"; primary: true; onClicked: w.openDialog() }
        }
        DropArea { anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => { if (d.hasUrls) { w.open(Sys.local(d.urls[0].toString())); d.accept(); } } }
        // previous / next on hover
        component Side: Rectangle { property string icon; signal hit; width: 40; height: 40; radius: 20; color: sm.containsMouse ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(0, 0, 0, 0.35); opacity: vh.hovered && w.files.length > 1 && !w.isPdf && !w.mode && !w.show ? 1 : 0; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Sym { anchors.centerIn: parent; text: parent.icon; size: 26; color: "white" } MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: parent.hit() } }
        HoverHandler { id: vh }
        Side { x: 14; anchors.verticalCenter: parent.verticalCenter; icon: "chevron_left"; onHit: w.go(-1) }
        Side { x: parent.width - 54; anchors.verticalCenter: parent.verticalCenter; icon: "chevron_right"; onHit: w.go(1) }
        Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 } width: toast.implicitWidth + 28; height: 32; radius: 16; color: Qt.rgba(0, 0, 0, 0.7); opacity: tt.running ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.med } } Txt { id: toast; anchors.centerIn: parent; color: "white" } Timer { id: tt; interval: 1200 } }
    }
    readonly property var rootWin: w

    // ── toolbar ──
    Rectangle { visible: !w.full; width: parent.width; height: w.barH; color: "transparent"; Rectangle { y: w.barH - 1; width: parent.width; height: 1; color: Theme.separator } }
    Item {
        visible: !w.full; width: parent.width; height: w.barH
        Column { x: 88; anchors.verticalCenter: parent.verticalCenter; Txt { width: Math.max(60, w.width - 470); text: (w.path ? Sys.baseName(w.path) : "Preview") + (pic.modified && !w.isPdf ? " — Edited" : ""); font.weight: Font.DemiBold; elide: Text.ElideMiddle } Txt { visible: w.path !== ""; font.pixelSize: 11; color: Theme.text2; text: w.isPdf ? (pdf.item ? `Page ${pdf.item.page + 1} of ${pdf.item.pages}` : "") : pic.w ? `${pic.w} × ${pic.h}  ·  ${Math.round(w.z * 100)}%${w.files.length > 1 && w.at >= 0 ? `  ·  ${w.at + 1} of ${w.files.length}` : ""}` : "" } }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 2
            Row { visible: !w.isPdf; enabled: pic.w > 0; spacing: 2
                Btn { visible: pic.modified; text: "Save"; primary: true; implicitWidth: 56; onClicked: w.save() }
                IconBtn { icon: "zoom_out"; tip: "Zoom out"; onClicked: w.setZoom(w.z / 1.25, fl.width / 2, fl.height / 2) } IconBtn { icon: "fit_screen"; tip: "Fit"; active: w.fit; onClicked: w.flip() } IconBtn { icon: "zoom_in"; tip: "Zoom in"; onClicked: w.setZoom(w.z * 1.25, fl.width / 2, fl.height / 2) }
                IconBtn { icon: "rotate_right"; tip: "Rotate"; onClicked: pic.rotate(90) } IconBtn { icon: "crop"; tip: "Crop"; active: w.mode === "crop"; onClicked: { w.mode = w.mode === "crop" ? "" : "crop"; w.fit = true; crop.reset(); keys.forceActiveFocus(); } } IconBtn { icon: "tune"; tip: "Adjust colours"; active: w.mode === "tune"; onClicked: { pic.preview(0, 0, 0, 0); w.mode = w.mode === "tune" ? "" : "tune"; tune.reset(); } } IconBtn { icon: "draw"; tip: "Mark up"; active: w.mode === "markup"; onClicked: { w.mode = w.mode === "markup" ? "" : "markup"; keys.forceActiveFocus(); } } }
            Loader { active: w.isPdf && pdf.item; sourceComponent: pdf.item ? pdf.item.tools : null }
            IconBtn { id: mr; icon: "more_horiz"; onClicked: w.picMenu(mr) }
        }
    }
    function picMenu(b) {
        const img = !isPdf && pic.w > 0, items = [{ text: "Open…", icon: "folder_open", shortcut: "⌃O", action: openDialog }, { text: "Save", icon: "save", shortcut: "⌃S", hidden: !img, enabled: pic.modified, action: () => save() }, { text: "Save As…", icon: "save_as", shortcut: "⇧⌃S", hidden: !img, action: () => saveAs() }, { sep: true, hidden: !img },
            { text: "Undo", icon: "undo", shortcut: "⌃Z", hidden: !img, enabled: pic.canUndo, action: () => pic.undo() }, { text: "Redo", icon: "redo", shortcut: "⇧⌃Z", hidden: !img, enabled: pic.canRedo, action: () => pic.redo() }, { text: "Copy", icon: "content_copy", shortcut: "⌃C", hidden: !img, action: () => { pic.copy(); flash("Copied"); } },
            { text: "Flip Horizontally", icon: "flip", hidden: !img, action: () => pic.flip(true) }, { text: "Flip Vertically", icon: "swap_vert", hidden: !img, action: () => pic.flip(false) }, { text: "Resize…", icon: "photo_size_select_large", hidden: !img, action: () => rs.show() },
            { text: "Looks", icon: "filter_vintage", hidden: !img, sub: looks.map(l => ({ text: l[0], action: () => pic.adjust(l[1], l[2], l[3], l[4]) })) }, { sep: true, hidden: !img },
            { text: "Remove Background", icon: "background_replace", hidden: !img, enabled: !pic.modified, action: () => quick("cutout", p => load(p)) }, { text: "Copy Text in Picture", icon: "text_fields", hidden: !img, enabled: !pic.modified, action: () => quick("text", t => { if (!t) return flash("No text found"); Os.copyText(t); flash("Text copied"); }) },
            { text: "Make Depth Wallpaper", icon: "layers", hidden: !img, enabled: !pic.modified, action: () => { Os.shell(["wall", "depth", path]); flash("The clock will stand behind it in a few seconds"); } }, { sep: true },
            { text: "Slideshow", icon: "slideshow", shortcut: "F5", hidden: !img, enabled: files.length > 1, action: () => slides(true) }, { text: "Full Screen", icon: "fullscreen", shortcut: "F11", action: () => setFull(!full) }, { text: "Information", icon: "info", shortcut: "⌃I", enabled: path !== "", action: () => inf.open = true }, { text: "Set as Wallpaper", icon: "wallpaper", hidden: !img || pic.modified, action: () => Os.shell(["wall", "set", path]) }, { text: "Show in Files", icon: "folder", enabled: path !== "", action: () => Sys.reveal(path) }, { sep: true }, { text: "Move to Trash", icon: "delete", danger: true, enabled: path !== "", action: trash }];
        b ? menu.popupAt(b, items) : menu.popup(items);
    }
    // ── tool strips ──
    Rectangle {
        visible: w.mode !== "" && !w.full; y: w.barH; width: parent.width; height: 44; color: "transparent"
        Rectangle { y: 43; width: parent.width; height: 1; color: Theme.separator }
        Row { visible: w.mode === "crop"; anchors.centerIn: parent; spacing: 8; Segmented { options: [{ value: 0, label: "Free" }, { value: 1, label: "1:1" }, { value: 4 / 3, label: "4:3" }, { value: 3 / 2, label: "3:2" }, { value: 16 / 9, label: "16:9" }, { value: 9 / 16, label: "9:16" }]; value: crop.ratio; onPicked: v => { crop.ratio = v; if (v) crop.lock(); } } Txt { height: 28; width: 100; horizontalAlignment: Text.AlignHCenter; color: Theme.text2; text: `${Math.round(crop.r.width * pic.w)} × ${Math.round(crop.r.height * pic.h)}` } Btn { text: "Cancel"; onClicked: w.mode = "" } Btn { text: "Crop"; primary: true; onClicked: crop.apply() } }
        Row { visible: w.mode === "markup"; anchors.centerIn: parent; spacing: 3
            Repeater { model: [["pen", "stylus", "Pen"], ["marker", "ink_highlighter", "Highlighter"], ["line", "horizontal_rule", "Line"], ["arrow", "north_east", "Arrow"], ["rect", "rectangle", "Rectangle"], ["oval", "circle", "Oval"], ["text", "title", "Text"], ["blur", "blur_on", "Hide details"]]; IconBtn { required property var modelData; icon: modelData[1]; tip: modelData[2]; active: mk.tool === modelData[0]; activeColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35); onClicked: mk.tool = modelData[0] } }
            Item { width: 10; height: 1 }
            Repeater { model: ["#ff3b30", "#ff9500", "#ffcc00", "#34c759", "#007aff", "#af52de", "#000000", "#ffffff"]; Item { id: cc; required property string modelData; width: 24; height: 28; Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: cc.modelData; border.width: 1; border.color: Theme.fillPress } Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: 12; color: "transparent"; border.width: 2; border.color: Theme.accent; visible: Qt.colorEqual(mk.col, cc.modelData) } TapHandler { onTapped: mk.col = cc.modelData } } }
            Item { width: 10; height: 1 } Slide { y: 4; width: 90; from: 2; to: 14; value: mk.thick; onMoved: v => mk.thick = v } Item { width: 10; height: 1 }
            IconBtn { icon: "undo"; tip: "Undo"; enabled: pic.canUndo; onClicked: pic.undo() } IconBtn { icon: "redo"; tip: "Redo"; enabled: pic.canRedo; onClicked: pic.redo() } Btn { text: "Done"; implicitWidth: 60; onClicked: w.mode = "" } }
        Row {
            id: tune
            visible: w.mode === "tune"; anchors.centerIn: parent; spacing: 14
            property var v: [0, 0, 0, 0]
            function reset() { v = [0, 0, 0, 0]; }
            function set(i, x) { const n = v.slice(); n[i] = Math.abs(x) < 0.04 ? 0 : x; v = n; pic.preview(n[0], n[1], n[2], n[3]); }
            Repeater { model: ["Brightness", "Contrast", "Colour", "Warmth"]; Row { required property string modelData; required property int index; spacing: 6; Txt { height: 28; text: parent.modelData; font.pixelSize: 12; color: Theme.text2 } Slide { y: 4; width: Math.max(50, Math.min(100, w.width / 11)); from: -1; to: 1; value: tune.v[parent.index]; onMoved: x => tune.set(parent.index, x) } } }
            Btn { text: "Cancel"; implicitWidth: 60; onClicked: { pic.preview(0, 0, 0, 0); w.mode = ""; } } Btn { text: "Apply"; primary: true; implicitWidth: 60; onClicked: { pic.adjust(tune.v[0], tune.v[1], tune.v[2], tune.v[3]); w.mode = ""; } }
        }
    }
    Sheet {
        id: rs
        w: 320; title: "Resize Picture"; property bool keep: true
        function show() { rw.text = pic.w; rh.text = pic.h; open = true; rw.input.forceActiveFocus(); rw.input.selectAll(); }
        function go() { const a = parseInt(rw.text), b = parseInt(rh.text); if (a > 0 && b > 0) { pic.resizeTo(a, b); open = false; } }
        Row { spacing: 8; Field { id: rw; width: 90; onAccepted: rs.go(); onEscaped: rs.close(); onTextChanged: if (input.activeFocus && rs.keep && parseInt(text) > 0) rh.text = Math.max(1, Math.round(parseInt(text) * pic.h / pic.w)) } Txt { text: "×"; height: 28 } Field { id: rh; width: 90; onAccepted: rs.go(); onEscaped: rs.close(); onTextChanged: if (input.activeFocus && rs.keep && parseInt(text) > 0) rw.text = Math.max(1, Math.round(parseInt(text) * pic.w / pic.h)) } Txt { text: "pixels"; height: 28; color: Theme.text2 } }
        Row { spacing: 8; Toggle { y: 5; checked: rs.keep; onToggled: v => rs.keep = v } Txt { height: 28; text: "Keep proportions" } }
        Row { anchors.right: parent.right; spacing: 8; Btn { text: "Cancel"; onClicked: rs.close() } Btn { text: "Resize"; primary: true; onClicked: rs.go() } }
    }
    Sheet {
        id: inf
        w: 380; title: "Information"
        readonly property var d: open ? pic.info() : ({})
        readonly property var rows: { if (!open) return []; if (w.isPdf) return [["Name", Sys.baseName(w.path)], ["Folder", Sys.dirName(w.path).replace(Os.home, "~")]].concat(pdf.item ? pdf.item.info() : []); const r = [["Name", d.name], ["Folder", Sys.dirName(pic.path).replace(Os.home, "~")], ["Kind", d.mime], ["Size", Os.bytes(d.size)], ["Dimensions", `${pic.w} × ${pic.h} pixels`], ["Resolution", `${d.dpi} dpi`], ["Changed", Qt.formatDateTime(d.time, "d MMM yyyy, hh:mm")]]; for (const k in d.text) if (String(d.text[k]).length < 120) r.push([k, d.text[k]]); return r.slice(0, 16); }
        Repeater { model: inf.rows; Row { required property var modelData; spacing: 10; Txt { width: 90; horizontalAlignment: Text.AlignRight; text: parent.modelData[0]; color: Theme.text2; font.pixelSize: 12 } Txt { width: 240; text: parent.modelData[1]; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone } } }
        Row { anchors.right: parent.right; Btn { text: "Done"; primary: true; onClicked: inf.close() } }
    }
}
