import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

// Stocks: name, the day's line, price and change. Right-click › Edit Watchlist changes the list in place.
Item {
    id: st
    required property var w_
    readonly property bool live: w_.live
    readonly property bool edit: live && Stocks.editing === w_.uid
    Component.onCompleted: if (live) Stocks.users++
    Component.onDestruction: { if (live) Stocks.users--; if (edit) Stocks.editing = ""; }
    readonly property var demo: [["NIFTY 50", 25526, -0.79, 1], ["Reliance", 1235, 0.8, 2], ["Apple", 341.8, 0.4, 3], ["Google", 312.4, 1.2, 4], ["Bitcoin", 46857, -2.3, 5], ["Sensex", 82815, -1, 6]].map(d => ({ sym: d[0], name: d[0], price: d[1], prev: d[1] / (1 + d[2] / 100), cur: "", part: 1, line: Array.from({ length: 24 }, (_, i) => d[1] * (1 + (d[2] / 100) * (i / 23 - 1) + 0.004 * Math.sin(i * 0.7 + d[3]))) }))
    readonly property var list: live ? Stocks.symbols.map(s => Stocks.quotes[s] ?? { sym: s, name: "", price: 0 }) : demo
    readonly property color up: Desk.lightInk ? "#4ade80" : "#1f9d47"
    readonly property color down: Desk.lightInk ? "#ff7a70" : "#d92d20"
    function hue(q: var): color { return Stocks.change(q) >= 0 ? up : down; }
    component T: Txt { color: Desk.ink; style: Desk.clear ? Text.Raised : Text.Normal; styleColor: Qt.rgba(0, 0, 0, 0.22) }
    component Line: Item {
        id: ln
        property var q
        property bool area: false
        readonly property color c: q?.price ? st.hue(q) : "transparent"
        readonly property var pts: {
            const l = q?.line ?? []; if (l.length < 2 || width < 4 || height < 4) return [];
            const lo = Math.min(...l, q.prev), hi = Math.max(...l, q.prev), k = Math.max(1e-9, hi - lo), W = width * (q.part ?? 1);
            return l.map((v, i) => Qt.point(i / (l.length - 1) * W, 1.5 + (1 - (v - lo) / k) * (height - 3)));
        }
        readonly property real base: { const l = q?.line ?? []; if (!l.length) return 0; const lo = Math.min(...l, q.prev), hi = Math.max(...l, q.prev); return 1.5 + (1 - (q.prev - lo) / Math.max(1e-9, hi - lo)) * (height - 3); }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; visible: ln.pts.length > 1
            ShapePath { strokeWidth: 1; strokeColor: Desk.ink3; strokeStyle: ShapePath.DashLine; dashPattern: [2, 3]; fillColor: "transparent"; startX: 0; startY: ln.base; PathLine { x: ln.width; y: ln.base } }
            ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillGradient: LinearGradient { y1: 0; y2: ln.height; GradientStop { position: 0; color: Qt.alpha(ln.c, ln.area ? 0.38 : 0.24) } GradientStop { position: 1; color: Qt.alpha(ln.c, 0) } } PathPolyline { path: ln.pts.length > 1 ? [Qt.point(0, ln.height)].concat(ln.pts, [Qt.point(ln.pts[ln.pts.length - 1].x, ln.height)]) : [] } }
            ShapePath { strokeWidth: 1.8; strokeColor: ln.c; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: ln.pts } }
        }
    }
    function open(s: string): void { Quickshell.execDetached(["xdg-open", "https://finance.yahoo.com/quote/" + encodeURIComponent(s)]); }

    // small: the first one
    Item {
        anchors.fill: parent; visible: !st.edit && st.w_.size === "s"
        readonly property var q: st.list[0] ?? null
        Row { x: 14; y: 12; spacing: 4
            Sym { visible: !!parent.parent.q?.price; text: parent.parent.q && Stocks.change(parent.parent.q) < 0 ? "arrow_drop_down" : "arrow_drop_up"; size: 20; fill: 1; color: parent.parent.q?.price ? st.hue(parent.parent.q) : Desk.ink; height: 18 }
            T { text: parent.parent.q ? Stocks.head(parent.parent.q) : ""; font.weight: Font.Bold; font.pixelSize: 14; height: 18; width: Math.min(implicitWidth, 104) } }
        T { x: 14; y: 31; width: parent.width - 28; text: parent.q ? Stocks.tail(parent.q) : ""; font.pixelSize: 11; color: Desk.ink2 }
        Line { x: 14; y: 52; width: parent.width - 28; height: 46; q: parent.q; area: true }
        T { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 28; text: parent.q?.price ? Stocks.pct(parent.q) : ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.q?.price ? st.hue(parent.q) : Desk.ink }
        T { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 9; text: parent.q?.price ? Stocks.price(parent.q) : Stocks.offline ? "Offline" : ""; font.pixelSize: 17; font.weight: Font.DemiBold; font.family: Theme.display }
        TapHandler { enabled: st.live && !!parent.q; onTapped: st.open(parent.q.sym) }
    }
    // medium and large: a list
    Column {
        visible: !st.edit && st.w_.size !== "s"
        x: 8; y: st.w_.size === "l" ? 10 : 7; width: parent.width - 16
        readonly property int n: st.w_.size === "l" ? 6 : 3
        readonly property real rh: (parent.height - 2 * y) / n
        id: rows
        Repeater {
            model: st.w_.size === "s" ? [] : st.list.slice(0, rows.n)
            Item {
                id: r
                required property var modelData
                required property int index
                width: rows.width; height: rows.rh
                Rectangle { anchors.fill: parent; radius: 12; color: Desk.ink; opacity: rh.hovered && st.live ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                Rectangle { visible: r.index > 0; x: 8; width: parent.width - 16; height: 1; color: Desk.ink3; opacity: 0.4 }
                T { x: 8; y: parent.height / 2 - 17; width: 108; text: Stocks.head(r.modelData); font.weight: Font.Bold; font.pixelSize: 14; height: 18 }
                T { x: 8; y: parent.height / 2 + 1; width: 108; text: Stocks.tail(r.modelData); font.pixelSize: 11; color: Desk.ink2; height: 15 }
                Line { x: 126; width: parent.width - 126 - 104; height: Math.min(34, parent.height - 16); anchors.verticalCenter: parent.verticalCenter; q: r.modelData }
                T { visible: r.modelData.price > 0; anchors.right: parent.right; anchors.rightMargin: 8; y: parent.height / 2 - 18; text: r.modelData.price ? Stocks.price(r.modelData) : ""; font.weight: Font.DemiBold; font.pixelSize: 14; height: 18 }
                Rectangle {
                    visible: r.modelData.price > 0; anchors.right: parent.right; anchors.rightMargin: 8; y: parent.height / 2 + 1; width: Math.max(58, pt.implicitWidth + 12); height: 17; radius: 5
                    color: r.modelData.price ? (Stocks.change(r.modelData) >= 0 ? "#1f9d47" : "#d9362b") : "transparent"
                    Txt { id: pt; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: r.modelData.price ? Stocks.pct(r.modelData) : ""; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
                }
                T { visible: !r.modelData.price; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: Stocks.offline ? "Offline" : "…"; color: Desk.ink2 }
                HoverHandler { id: rh }
                TapHandler { enabled: st.live; onTapped: st.open(r.modelData.sym) }
            }
        }
    }
    T { visible: !st.edit && st.list.length === 0; anchors.centerIn: parent; width: parent.width - 28; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: "Right-click › Edit Watchlist"; color: Desk.ink2 }

    // changing the list
    Loader {
        anchors.fill: parent; active: st.edit
        sourceComponent: Item {
            id: ed
            property var hits: []
            MouseArea { anchors.fill: parent }                  // no dragging meanwhile
            Rectangle {
                x: 10; y: 10; width: parent.width - 20 - (ok.width + 6); height: 28; radius: 14; color: Desk.lightInk ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.07)
                TextInput {
                    id: ti
                    anchors { fill: parent; leftMargin: 12; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true; focus: true
                    color: Desk.ink; font.family: Theme.font; font.pixelSize: 13; selectionColor: Theme.accent
                    Component.onCompleted: forceActiveFocus()
                    onTextChanged: { if (text.trim().length > 1) seek.restart(); else { seek.stop(); ed.hits = []; } }
                    onAccepted: if (ed.hits.length) { Stocks.add(ed.hits[0].sym); text = ""; }
                    Keys.onEscapePressed: if (text) text = ""; else Stocks.editing = ""
                    T { visible: ti.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Add a company"; color: Desk.ink3 }
                }
            }
            Rectangle { id: ok; anchors.right: parent.right; anchors.rightMargin: 10; y: 10; width: 28; height: 28; radius: 14; color: Theme.accent; Sym { anchors.centerIn: parent; text: "check"; size: 17; color: Theme.accentInk; weight: 600 } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Stocks.editing = "" } }
            Timer { id: seek; interval: 300; onTriggered: { find.command = ["python3", Stocks.script, "search", ti.text.trim()]; find.running = false; find.running = true; } }
            Process { id: find; stdout: StdioCollector { onStreamFinished: { try { ed.hits = JSON.parse(text); } catch (e) { ed.hits = []; } } } }
            ListView {
                x: 10; y: 44; width: parent.width - 20; height: parent.height - 52; clip: true; boundsBehavior: Flickable.StopAtBounds
                readonly property bool finding: ti.text.trim().length > 1
                model: finding ? ed.hits : Stocks.symbols.map(s => ({ sym: s, name: Stocks.quotes[s]?.name ?? "" }))
                delegate: Item {
                    id: e
                    required property var modelData
                    required property int index
                    readonly property bool finding: ListView.view.finding
                    readonly property bool has: Stocks.symbols.includes(modelData.sym)
                    width: ListView.view.width; height: 32
                    Rectangle { anchors.fill: parent; radius: 9; color: Desk.ink; opacity: em.containsMouse && e.finding ? 0.1 : 0 }
                    T { x: 6; width: parent.width - 66; y: 1; height: 17; text: Stocks.head(e.modelData); font.weight: Font.DemiBold }
                    T { x: 6; width: parent.width - 66; y: 16; height: 14; text: Stocks.tail(e.modelData) + (e.modelData.where ? " · " + e.modelData.where : ""); font.pixelSize: 10; color: Desk.ink2 }
                    MouseArea { id: em; anchors.fill: parent; enabled: e.finding; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (e.has) Stocks.remove(e.modelData.sym); else Stocks.add(e.modelData.sym); } }
                    component B: Item { id: b; property string s; signal hit; width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter; Sym { anchors.centerIn: parent; text: b.s; size: 17; fill: 1; color: bm.containsMouse ? Desk.ink : Desk.ink2 } MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() } }
                    B { visible: !e.finding && e.index > 0; anchors.right: parent.right; anchors.rightMargin: 26; s: "arrow_upward"; onHit: Stocks.up(e.modelData.sym) }
                    B { visible: !e.finding; anchors.right: parent.right; s: "cancel"; onHit: Stocks.remove(e.modelData.sym) }
                    Sym { visible: e.finding; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: e.has ? "check_circle" : "add_circle"; size: 18; fill: 1; color: e.has ? "#34c759" : Desk.ink }
                }
            }
        }
    }
}
