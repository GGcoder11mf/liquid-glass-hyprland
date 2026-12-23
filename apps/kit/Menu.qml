import QtQuick
import QtQuick.Window
// Glass context menu on its own popup surface, so it can leave the window and gets the desktop's lens.
// menu.popup(items) opens at the pointer; menu.popupAt(item, items) opens under a button.
Item {
    id: root
    z: 2000
    readonly property bool open: pop.visible
    property var keep: null                 // focus goes back here
    signal closed
    HoverHandler { id: hh; parent: root.parent }      // on the window itself: on this item it would keep every hover from what is underneath
    anchors.fill: parent
    function point() { return Qt.point(hh.point.position.x, hh.point.position.y); }
    function popup(items) { show(items, hh.point.position.x, hh.point.position.y, 1, 1); }
    function popupAt(item, items) { const p = item.mapToItem(null, 0, 0); show(items, p.x, p.y, item.width, item.height + 5); }
    function show(items, x, y, w, h) {
        const v = items.filter(i => i && i.hidden !== true);
        if (pop.visible) pop.close();
        body.items = v; body.current = -1;
        Os.placePopup(pop, Math.round(x), Math.round(y), Math.round(w), Math.round(h));
        pop.visible = true; body.forceActiveFocus(); fade.restart();
    }
    function close() { sub.visible = false; pop.visible = false; }
    function fire(it) { close(); if (it.action) Qt.callLater(it.action); }
    component Face: Rectangle { anchors.fill: parent; radius: 12; color: Theme.popup; border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12) }
    MouseArea { anchors.fill: parent; enabled: pop.visible; hoverEnabled: enabled; acceptedButtons: Qt.AllButtons; onPressed: root.close(); onWheel: w => w.accepted = true }      // a click elsewhere only closes the menu
    Window {
        id: pop
        flags: Qt.Popup | Qt.FramelessWindowHint
        transientParent: root.Window.window
        color: "transparent"
        width: body.implicitWidth; height: body.implicitHeight
        onVisibleChanged: if (!visible) { sub.visible = false; root.closed(); }
        Item {
            id: face
            anchors.fill: parent
            NumberAnimation { id: fade; target: face; property: "opacity"; from: 0; to: 1; duration: Theme.fast * 0.6 }
            Face {}
            MenuBody {
                id: body
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => {
                    const m = sub.visible && sbody.current >= 0 ? sbody : body;
                    if (e.key === Qt.Key_Down) m.move(1); else if (e.key === Qt.Key_Up) m.move(-1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) m.trigger(m.current);
                    else if (e.key === Qt.Key_Right && m === body) { if (body.items[body.current]?.sub) { trigger(current); sbody.move(1); } }
                    else if (e.key === Qt.Key_Left) sub.visible = false;
                    else if (e.key === Qt.Key_Escape) root.close();
                    else if (e.text && !e.modifiers) { const i = m.items.findIndex((x, n) => n > m.current && m.ok(n) && (x.text ?? "").toLowerCase().startsWith(e.text.toLowerCase())); if (i >= 0) m.current = i; }
                    e.accepted = true;
                }
                onActivated: it => root.fire(it)
                onOpenSub: (it, y) => {
                    if (sub.visible && sub.owner === it) return;
                    sub.visible = false; sub.owner = it; sbody.items = it.sub.filter(i => i && i.hidden !== true); sbody.current = -1;
                    Os.placePopup(sub, 4, y, pop.width - 8, 24, true);
                    sub.visible = true;
                }
                onCloseSub: sub.visible = false
            }
        }
    }
    Window {
        id: sub
        property var owner: null
        flags: Qt.Popup | Qt.FramelessWindowHint      // a tooltip surface would get no pointer input
        transientParent: pop
        color: "transparent"
        width: sbody.implicitWidth; height: sbody.implicitHeight
        onVisibleChanged: if (!visible) owner = null
        Face {}
        MenuBody { id: sbody; anchors.fill: parent; onActivated: it => root.fire(it) }
    }
}
