import QtQuick
import Kit
// All pointer work of a file view in one place: select, open, rubber band, drag out, drop in, context menu.
// The view supplies at(x, y) → row index or -1, and within(rect) → row indexes.
MouseArea {
    id: m
    required property var pane
    required property var view               // the Flickable
    required property var dir                // DirModel
    property var at: (x, y) => -1
    property var within: r => []
    property int hoverIndex: -1
    property int dropIndex: -1
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
    property point p0
    property int i0: -1
    property bool band: false
    property bool dragging: false
    property var keep: []
    property var onName: (x, y) => x > 34     // is the name there? (only a click on the name renames)
    property real lastAt: 0                  // the last press on a file: the same one again soon after opens it, however leisurely
    property int lastI: -1
    property bool again: false
    property bool opened: false
    property bool late: false                // plain click on a selected item collapses the selection on release

    onPressed: e => {
        pane.focusView();
        if (e.button === Qt.BackButton) return pane.back();
        if (e.button === Qt.ForwardButton) return pane.forward();
        const i = at(e.x, e.y), sel = i >= 0 && dir.get(i).selected;
        const now = Date.now();
        slow.stop(); opened = false;
        again = e.button === Qt.LeftButton && i >= 0 && i === lastI && now - lastAt < 850;
        lastAt = e.button === Qt.LeftButton && !again ? now : 0; lastI = i;
        p0 = Qt.point(e.x, e.y); i0 = i; band = dragging = late = false;
        if (e.button === Qt.MiddleButton) { if (i >= 0 && dir.get(i).isDir) pane.openTab(dir.get(i).path); return; }
        const tog = e.modifiers & Qt.ControlModifier, rng = e.modifiers & Qt.ShiftModifier;
        if (e.button === Qt.RightButton) { if (i < 0) dir.clear(); else if (!sel) dir.click(i, false, false); pane.contextMenu(i); return; }
        if (i < 0) { keep = tog || rng ? dir.selected : []; if (!tog && !rng) dir.clear(); return; }
        if (sel && !tog && !rng) { late = true; return; }
        dir.click(i, tog, rng);
    }
    onPositionChanged: e => {
        if (!pressed) { hoverIndex = at(e.x, e.y); return; }
        if (!(pressedButtons & Qt.LeftButton) || dragging) return;
        if (!band && Math.hypot(e.x - p0.x, e.y - p0.y) < 7) return;
        if (i0 >= 0 && !band) { dragging = true; late = false; pane.startDrag(); return; }
        band = true;
        rubber.x1 = e.x; rubber.y1 = e.y; pick();
    }
    onExited: hoverIndex = -1
    onReleased: e => {
        const opens = !pane.app.cfg.single || pane.win.picker;
        if (late && !dragging && i0 >= 0) {
            dir.click(i0, false, false);
            if (again && opens) { if (!opened) pane.openSelected(); }
            else if (opens && !pane.win.picker && onName(p0.x, p0.y)) slow.start();
        }
        if (pane.app.cfg.single && !pane.win.picker && e.button === Qt.LeftButton && !band && !dragging && i0 >= 0 && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) pane.openSelected();
        band = dragging = late = false; scroller.stop();
    }
    onCanceled: { band = dragging = late = false; scroller.stop(); }
    onDoubleClicked: e => { slow.stop(); opened = true; if (e.button === Qt.LeftButton && (!pane.app.cfg.single || pane.win.picker) && !(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) { if (at(e.x, e.y) >= 0) pane.openSelected(); } }
    onWheel: w => { if (w.modifiers & Qt.ControlModifier) { pane.zoom(w.angleDelta.y > 0 ? 8 : -8); w.accepted = true; } else w.accepted = false; }
    Timer { id: slow; interval: 650; onTriggered: if (m.dir.selCount === 1 && m.pane.activeFocusOK()) m.pane.beginRename() }      // click, wait, click again: rename
    function pick() {
        const y0 = p0.y - (view.contentY - rubber.c0);
        dir.selectMany(within(Qt.rect(Math.min(p0.x, rubber.x1), Math.min(y0, rubber.y1), Math.abs(rubber.x1 - p0.x), Math.abs(rubber.y1 - y0))), keep);
        if (rubber.y1 < 14 || rubber.y1 > height - 14) scroller.start(); else scroller.stop();
    }
    onBandChanged: rubber.c0 = view.contentY
    Timer { id: scroller; interval: 16; repeat: true; onTriggered: { const v = m.view, d = rubber.y1 < 14 ? -9 : 9; v.contentY = Math.max(v.originY, Math.min(v.originY + Math.max(0, v.contentHeight - v.height), v.contentY + d)); m.pick(); } }
    Rectangle {
        id: rubber
        property real x1; property real y1; property real c0
        readonly property real ys: m.p0.y - (m.view.contentY - c0)
        visible: m.band
        x: Math.min(m.p0.x, x1); y: Math.min(ys, y1); width: Math.abs(x1 - m.p0.x); height: Math.abs(y1 - ys)
        radius: 3; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16); border.width: 1; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7)
    }
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onPositionChanged: d => { const i = m.at(d.x, d.y), ok = i >= 0 && m.dir.get(i).isDir && !m.dir.get(i).selected; const n = ok ? i : -1; if (n !== m.dropIndex) { m.dropIndex = n; spring.stop(); if (n >= 0) spring.start(); } }
        onExited: { m.dropIndex = -1; spring.stop(); }
        onDropped: d => { spring.stop(); const t = m.dropIndex >= 0 ? m.dir.get(m.dropIndex).path : m.dir.path; m.dropIndex = -1; m.pane.dropOn(d, t); }
        Timer { id: spring; interval: 900; onTriggered: if (m.dropIndex >= 0) { const p = m.dir.get(m.dropIndex).path; m.dropIndex = -1; m.pane.go(p); } }
    }
}
