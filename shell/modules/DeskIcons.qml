import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// The files on the desktop, from the top right corner down. In piles by kind if wanted: every icon always exists, a pile
// is only several of them in one place, so they glide apart and together.
Item {
    id: root
    readonly property real cw: 104
    readonly property real ch: 112
    readonly property int rows: Math.max(1, Math.floor((height - 40 - 96) / ch))
    // free places in reading order; widgets keep theirs
    readonly property var cells: {
        const out = [], cols = Math.floor((width - 40) / cw); Prefs.widgetData; Prefs.widgetOrder;
        for (let c = 0; c < cols && out.length < DeskFiles.files.length + 12; c++) for (let r = 0; r < rows; r++) {
            const x = width - 18 - cw * (c + 1), y = 44 + ch * r;
            if (!Prefs.widgets || !Desk.hits(Qt.rect(x + 8, y + 4, cw - 16, ch - 8), "")) out.push(Qt.point(x, y));
        }
        return out;
    }
    // path → { i: cell, back: how deep in its pile, pile: its name or "" }
    readonly property var plan: {
        const o = {}, fs = DeskFiles.files; let i = 0;
        if (!Prefs.deskStacks) { for (const f of fs) o[f.path] = { i: i++, back: 0, pile: "" }; return { at: o, piles: [] }; }
        const piles = [];
        for (const k of DeskFiles.kinds) {
            const l = fs.filter(f => f.kind === k); if (!l.length) continue;
            if (l.length === 1) { o[l[0].path] = { i: i++, back: 0, pile: "" }; continue; }
            const cell = i++, open = DeskFiles.open === k; piles.push({ kind: k, i: cell, n: l.length, open: open });
            l.forEach((f, n) => o[f.path] = open ? { i: i++, back: 0, pile: "" } : { i: cell, back: n, pile: k });
        }
        return { at: o, piles: piles };
    }
    function cell(i: int): point { return cells[Math.min(i, cells.length - 1)] ?? Qt.point(width - 122, 44); }
    property rect band
    function lasso(r: rect): void { band = r; DeskFiles.sel = DeskFiles.files.filter(f => { const a = plan.at[f.path], p = cell(a?.i ?? 0); return a && a.pile === "" && r.x < p.x + cw - 18 && p.x + 18 < r.x + r.width && r.y < p.y + ch - 14 && p.y + 6 < r.y + r.height; }).map(f => f.path); }
    signal grab                              // something is about to be dragged

    component Label: Item {
        id: lb
        property string text
        property bool on: false
        width: root.cw; height: 34
        Rectangle { visible: lb.on; anchors.horizontalCenter: parent.horizontalCenter; y: -1; width: Math.min(parent.width, t.contentWidth + 10); height: t.contentHeight + 2; radius: 5; color: Theme.accent }
        Txt { id: sh; visible: !lb.on; x: t.x; y: t.y + 1; width: t.width; text: t.text; font: t.font; horizontalAlignment: t.horizontalAlignment; wrapMode: t.wrapMode; maximumLineCount: 2; elide: t.elide; color: Qt.rgba(0, 0, 0, 0.7); layer.enabled: true; layer.effect: MultiEffect { blurEnabled: true; blurMax: 6; blur: 1; brightness: 0 } }
        Txt { id: t; x: 5; width: parent.width - 10; text: lb.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignTop; font.pixelSize: 12; font.weight: Font.Medium; color: "white"; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
    }
    Repeater {
        model: DeskFiles.files.map(f => f.path)
        Item {
            id: ic
            required property string modelData
            required property int index
            readonly property var f: DeskFiles.find(modelData) ?? ({ path: "", title: "", dir: false, pic: false, name: "" })
            readonly property var a: root.plan.at[modelData] ?? ({ i: 0, back: 0, pile: "" })
            readonly property point p: root.cell(a.i)
            readonly property bool on: a.pile === "" && DeskFiles.sel.includes(modelData)
            readonly property bool edit: DeskFiles.renaming === modelData
            property bool placed: false
            Component.onCompleted: Qt.callLater(() => placed = true)
            width: root.cw; height: root.ch
            x: p.x + a.back * 3; y: p.y - Math.min(a.back, 2) * 5; z: edit ? 50 : -a.back
            opacity: a.back > 2 ? 0 : 1
            visible: opacity > 0
            Behavior on x { enabled: ic.placed && !Prefs.reduceMotion; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: ic.placed && !Prefs.reduceMotion; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Item {
                id: pic
                x: (parent.width - 68) / 2; y: 6; width: 68; height: 64
                Rectangle { visible: ic.on; anchors.fill: parent; anchors.margins: -4; radius: 9; color: Qt.rgba(1, 1, 1, 0.18); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22) }
                ClippingRectangle {
                    visible: ic.f.pic
                    readonly property real k: im.implicitWidth > 0 ? Math.min(64 / im.implicitWidth, 60 / im.implicitHeight) : 0
                    anchors.centerIn: parent; width: im.implicitWidth * k; height: im.implicitHeight * k; radius: 4; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.55)
                    Image { id: im; anchors.fill: parent; source: ic.f.pic ? ic.f.url : ""; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true }
                }
                IconImage { visible: !ic.f.pic; anchors.centerIn: parent; implicitSize: 62; mipmap: true; source: ic.f.path && !ic.f.pic ? DeskFiles.iconOf(ic.f) : "" }
            }
            Label { y: 76; visible: ic.a.pile === "" && !ic.edit; text: ic.f.title; on: ic.on }
            Rectangle {
                visible: ic.edit; y: 74; x: (parent.width - width) / 2; width: Math.max(80, Math.min(180, ti.contentWidth + 14)); height: 20; radius: 5; color: Theme.dark ? "#1e1e20" : "white"; border.width: 2; border.color: Theme.accent
                TextInput {
                    id: ti
                    anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                    verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter; clip: true
                    font.family: Theme.font; font.pixelSize: 12; color: Theme.text; selectionColor: Theme.accent; selectedTextColor: "white"; renderType: Text.NativeRendering
                    onVisibleChanged: if (visible) { text = ic.f.title; forceActiveFocus(); const d = text.lastIndexOf("."); ic.f.dir || ic.f.app || d < 1 ? selectAll() : select(0, d); }
                    onAccepted: DeskFiles.rename(ic.modelData, text)
                    Keys.onEscapePressed: DeskFiles.renaming = ""
                    onActiveFocusChanged: if (!activeFocus && ic.edit) DeskFiles.rename(ic.modelData, text)
                }
            }
            MouseArea {
                enabled: ic.a.pile === "" && !ic.edit
                x: 12; y: 2; width: parent.width - 24; height: parent.height - 8
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point at
                property bool moved: false
                onPressed: m => {
                    at = Qt.point(m.x, m.y); moved = false; Shell.closeAll(); DeskFiles.renaming = "";
                    if (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) DeskFiles.sel = ic.on ? DeskFiles.sel.filter(p => p !== ic.modelData) : [...DeskFiles.sel, ic.modelData];
                    else if (!ic.on) DeskFiles.sel = [ic.modelData];
                    if (m.button === Qt.RightButton) { const q = mapToItem(root, m.x, m.y); Shell.openMenu("desktop", DeskFiles.menu(ic.modelData), q.x, q.y, false); }
                    else root.grab();
                }
                onPositionChanged: m => { if ((m.buttons & Qt.LeftButton) && !moved && Math.hypot(m.x - at.x, m.y - at.y) > 7) { moved = true; root.pick(pic); } }
                onReleased: m => { if (!moved && m.button === Qt.LeftButton && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) && DeskFiles.sel.length > 1) DeskFiles.sel = [ic.modelData]; }
                onDoubleClicked: m => { if (m.button === Qt.LeftButton) DeskFiles.openAll([ic.modelData]); }
            }
            DropArea {
                enabled: ic.f.dir && ic.a.pile === ""; anchors.fill: parent; keys: ["text/uri-list"]
                Rectangle { visible: parent.containsDrag; x: 16; y: 2; width: parent.width - 32; height: 72; radius: 10; color: Qt.alpha(Theme.accent, 0.35) }
                onDropped: d => { if (DeskFiles.take(d.urls, ic.modelData)) d.accept(Qt.MoveAction); }
            }
        }
    }
    // a pile's name, and an arrow while it is spread out
    Repeater {
        model: root.plan.piles
        Item {
            id: pl
            required property var modelData
            readonly property point p: root.cell(modelData.i)
            x: p.x; y: p.y; width: root.cw; height: root.ch
            Rectangle {
                visible: pl.modelData.open; x: (parent.width - 60) / 2; y: 8; width: 60; height: 60; radius: 14; color: Qt.rgba(0.2, 0.2, 0.22, 0.5); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25)
                Sym { anchors.centerIn: parent; text: "keyboard_arrow_down"; size: 38; weight: 600; color: "white" }
            }
            Label { y: 76; text: pl.modelData.kind }
            MouseArea { x: 12; y: 2; width: parent.width - 24; height: parent.height - 8; cursorShape: Qt.PointingHandCursor; onClicked: { Shell.closeAll(); DeskFiles.open = pl.modelData.open ? "" : pl.modelData.kind; } }
        }
    }
    Rectangle { visible: root.band.width > 0; x: root.band.x; y: root.band.y; width: root.band.width; height: root.band.height; color: Qt.rgba(1, 1, 1, 0.14); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.45) }

    Item {
        id: src
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.onDragFinished: Drag.active = false
    }
    function pick(from: Item): void {
        src.Drag.mimeData = DeskFiles.mime(DeskFiles.sel);
        from.grabToImage(r => { src.Drag.imageSource = r.url; src.Drag.hotSpot = Qt.point(from.width / 2, from.height / 2); src.Drag.active = true; });
    }
}
