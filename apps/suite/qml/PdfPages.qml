import QtQuick
import QtQuick.Pdf
import QtQuick.Shapes
import Kit
// Continuous page view. Every page's place is computed from the document, so jumps land exactly.
Item {
    id: v
    required property PdfDocument document
    property real scale_: 1
    property int turn: 0                         // 0 90 180 270
    property string find: ""
    readonly property alias results: sm
    property var sel: null                       // selection of the page last dragged on
    readonly property string selectedText: sel ? sel.text : ""
    readonly property bool side: turn % 180 !== 0
    readonly property int count: document.status === PdfDocument.Ready ? document.pageCount : 0
    readonly property real gap: 12
    readonly property var sizes: { const a = []; for (let i = 0; i < count; i++) a.push(document.pagePointSize(i)); return a; }
    readonly property real maxW: sizes.reduce((m, s) => Math.max(m, side ? s.height : s.width), 1)
    readonly property var tops: { const a = []; let y = gap; for (const s of sizes) { a.push(y); y += Math.round((side ? s.width : s.height) * scale_) + gap; } a.push(y); return a; }
    readonly property int page: { const y = fl.contentY + Math.min(fl.height / 2, 260); let lo = 0, hi = Math.max(0, count - 1); while (lo < hi) { const m = (lo + hi + 1) >> 1; if (tops[m] <= y) lo = m; else hi = m - 1; } return lo; }
    signal menu
    property real zoomFit: 0                     // 1 width, 2 page: kept while the window is resized
    onWidthChanged: Qt.callLater(refit); onHeightChanged: Qt.callLater(refit); onSizesChanged: Qt.callLater(refit); onSideChanged: Qt.callLater(refit)
    function refit() { if (zoomFit === 1) fitWidth(); else if (zoomFit === 2) fitPage(); }
    function fitWidth() { if (width > 80 && count) { zoom((width - 40) / maxW); zoomFit = 1; } }
    function fitPage() { if (width > 80 && count) { const s = sizes[page], p = page; zoom(Math.min((width - 40) / (side ? s.height : s.width), (height - 2 * gap) / (side ? s.width : s.height))); zoomFit = 2; go(p); } }
    function zoom(n, cx, cy) {
        n = Math.max(0.1, Math.min(8, n)); if (cx === undefined) { cx = width / 2; cy = 0; }
        const p = page, fy = (fl.contentY + cy - tops[p]) / scale_, fx = (fl.contentX + cx - fl.contentWidth / 2) / scale_;
        zoomFit = 0; scale_ = n;
        fl.contentY = lim(tops[p] + fy * n - cy); fl.contentX = Math.max(0, Math.min(fl.contentWidth - fl.width, fl.contentWidth / 2 + fx * n - cx));
    }
    function lim(y) { return Math.max(0, Math.min(Math.max(0, fl.contentHeight - fl.height), y)); }
    function go(p) { p = Math.max(0, Math.min(count - 1, p)); fl.contentY = lim(tops[p] - gap); }
    function scroll(d) { fl.contentY = lim(fl.contentY + d); }
    function show(l) { if (!l || l.page < 0) return; const r = l.rectangles.length ? l.rectangles[0] : Qt.rect(l.location.x, l.location.y, 1, 1), y = tops[l.page] + (turn === 0 ? r.y * scale_ : 0); if (y < fl.contentY + 20 || y + r.height * scale_ > fl.contentY + fl.height - 20) fl.contentY = lim(y - fl.height / 3); }
    PdfSearchModel { id: sm; document: v.document; searchString: v.find; onCurrentResultChanged: Qt.callLater(() => v.show(currentResultLink)) }
    Flickable {
        id: fl
        anchors.fill: parent; clip: true; boundsBehavior: Flickable.StopAtBounds; acceptedButtons: Qt.NoButton
        contentWidth: Math.max(width, v.maxW * v.scale_ + 40); contentHeight: v.tops[v.tops.length - 1] ?? 0
        Repeater {
            model: v.count
            Item {
                id: h
                required property int index
                readonly property size s: v.sizes[index] ?? Qt.size(1, 1)
                readonly property real pw: s.width * v.scale_
                readonly property real ph: s.height * v.scale_
                width: v.side ? ph : pw; height: v.side ? pw : ph
                x: Math.round((fl.contentWidth - width) / 2); y: v.tops[index] ?? 0
                readonly property bool near: y < fl.contentY + fl.height * 2 && y + height > fl.contentY - fl.height
                Loader {
                    active: h.near; width: h.pw; height: h.ph; anchors.centerIn: parent; rotation: v.turn
                    sourceComponent: Rectangle {
                        id: paper
                        color: "white"
                        border.width: Theme.dark ? 0 : 1; border.color: Qt.rgba(0, 0, 0, 0.10)
                        PdfPageImage { id: im; anchors.fill: parent; document: v.document; currentFrame: h.index; asynchronous: true; retainWhileLoading: true; fillMode: Image.PreserveAspectFit; sourceSize.width: later; property real later: h.pw * Screen.devicePixelRatio
                            Timer { id: sharp; interval: 120; onTriggered: im.later = h.pw * Screen.devicePixelRatio } Connections { target: h; function onPwChanged() { sharp.restart(); } } Component.onCompleted: later = later }
                        Shape {
                            anchors.fill: parent
                            ShapePath { strokeWidth: -1; fillColor: Qt.rgba(1, 0.8, 0, 0.40); scale: Qt.size(v.scale_, v.scale_); PathMultiline { paths: { sm.count; v.find; sm.currentPageBoundingPolygons; return sm.boundingPolygonsOnPage(h.index); } } }
                            ShapePath { strokeWidth: -1; fillColor: Qt.rgba(0.04, 0.52, 1, 0.32); scale: Qt.size(v.scale_, v.scale_); PathMultiline { paths: se.geometry } }
                        }
                        Shape { anchors.fill: parent; visible: sm.currentPage === h.index; ShapePath { strokeWidth: 2; strokeColor: "#ff9500"; fillColor: "transparent"; scale: Qt.size(v.scale_, v.scale_); PathMultiline { paths: sm.currentResultBoundingPolygons } } }
                        PdfSelection { id: se; anchors.fill: parent; document: v.document; page: h.index; renderScale: v.scale_; from: ma.a; to: ma.b; hold: !ma.on; }
                        MouseArea {
                            id: ma
                            anchors.fill: parent; cursorShape: Qt.IBeamCursor; preventStealing: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            property point a; property point b; property bool on: false
                            onPressed: m => { v.forceActiveFocus(); if (m.button === Qt.RightButton) return v.menu(); if (v.sel && v.sel !== se) v.sel.clear(); on = true; a = Qt.point(m.x, m.y); b = a; v.sel = se; }
                            onReleased: on = false
                            onCanceled: on = false
                            onPositionChanged: m => { if (pressedButtons & Qt.LeftButton) b = Qt.point(m.x, m.y); }
                            Component.onDestruction: if (v.sel === se) v.sel = null
                        }
                        Repeater { model: PdfLinkModel { document: v.document; page: h.index }
                            Item { required property var link; required property rect rectangle; required property url url; required property int page; required property point location; x: rectangle.x * v.scale_; y: rectangle.y * v.scale_; width: rectangle.width * v.scale_; height: rectangle.height * v.scale_; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.page >= 0 ? fl.contentY = v.lim(v.tops[parent.page] + parent.location.y * v.scale_ - 10) : Os.open(parent.url.toString()) } } }
                    }
                }
            }
        }
        WheelHandler { acceptedModifiers: Qt.ControlModifier; onWheel: e => v.zoom(v.scale_ * Math.pow(1.0016, e.angleDelta.y), point.position.x, point.position.y - fl.contentY * 0) }
    }
    PinchHandler { target: null; onScaleChanged: d => v.zoom(v.scale_ * d, centroid.position.x, centroid.position.y) }
    ScrollBar { flick: fl }
}
