import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Click-outside catcher + the dropdown menu and its submenu.
Scope {
    id: root

    // ── catcher: everything below the menu bar; a click closes the popup ──
    PanelWindow {
        screen: Shell.screen
        visible: Shell.popup !== "" || ["spotlight", "emoji", "lookup"].includes(Shell.overlay)
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-catcher"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        margins.top: Theme.barHeight
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: Shell.closeAll()
        }
    }

    // tray menus arrive as DBus menu handles: convert to the MenuView model
    function fromTray(entries: var): var {
        return entries.map(e => e.isSeparator ? { sep: true } : {
            text: (e.text ?? "").replace(/_(?=\w)/, ""),
            enabled: e.enabled,
            checked: e.buttonType !== 0 ? e.checkState === Qt.Checked : undefined,
            image: e.icon || undefined,
            sub: e.hasChildren ? [] : undefined,
            tray: e
        });
    }
    QsMenuOpener { id: trayOpener; menu: Shell.trayMenu }
    QsMenuOpener { id: subOpener; menu: sub.trayEntry }

    function run(item: var): void {
        Shell.closeAll();
        if (item.tray) item.tray.triggered();
        else if (item.action) item.action();
    }

    // ── main menu ──
    GlassHost {
        id: menu
        name: "menu"; uid: 1
        readonly property var items: Shell.trayMenu ? root.fromTray(trayOpener.children.values) : Shell.menuItems
        shown: Shell.popup === "menu" && items.length > 0
        up: Shell.menuAbove; centered: Shell.menuCentered
        readonly property real sx: screen?.x ?? 0
        readonly property real sw: screen?.width ?? 1920
        readonly property real vw: view.implicitWidth
        readonly property real vh: view.implicitHeight
        want: Qt.rect(Math.max(Theme.gap, Math.min(sw - vw - Theme.gap, Shell.menuX - sx - (Shell.menuCentered ? vw / 2 : 0))),
                      Shell.menuAbove ? Shell.menuY - vh : Math.max(0, Math.min(Shell.menuY, (screen?.height ?? 1080) - vh - Theme.gap)), vw, vh)
        onShownChanged: { view.current = -1; sub.close(); }
        // sliding to another menu-bar title. The old entries stay on the glass while it closes.
        property var kept: []
        onItemsChanged: { if (items.length) kept = items; view.current = -1; sub.close(); }

        MenuView {
            id: view
            anchors.fill: parent
            focus: true
            items: menu.kept
            onActivated: it => root.run(it)
            onOpenSub: (it, y) => sub.openFor(it, menu.want.x + menu.want.width - 4, menu.want.y + y)
            onCloseSub: sub.close()
            Keys.onPressed: e => {
                const inSub = sub.shown && subView.current >= 0;
                if (e.key === Qt.Key_Escape) Shell.closePopup();
                else if (inSub && e.key === Qt.Key_Down) subView.move(1);
                else if (inSub && e.key === Qt.Key_Up) subView.move(-1);
                else if (inSub && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) subView.trigger(subView.current);
                else if (inSub && e.key === Qt.Key_Left) { subView.current = -1; sub.close(); }
                else if (e.key === Qt.Key_Down) view.move(1);
                else if (e.key === Qt.Key_Up) view.move(-1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) view.trigger(view.current);
                else if (e.key === Qt.Key_Right && view.items[view.current]?.sub) { view.trigger(view.current); sub.focusFirst(); }
                else if (e.key === Qt.Key_Left && sub.shown) sub.close();
                else return;
                e.accepted = true;
            }
        }
    }

    // ── submenu (one level) ──
    GlassHost {
        id: sub
        name: "submenu"; uid: 2
        keys: WlrKeyboardFocus.None
        property var items: []
        property var trayEntry: null
        property real ax: 0
        property real ay: 0
        readonly property var model: trayEntry ? root.fromTray(subOpener.children.values) : items
        property var kept: []
        onModelChanged: if (model.length) kept = model
        function openFor(it, x, y) {
            trayEntry = it.tray ?? null;
            items = it.tray ? [] : it.sub;
            ax = x; ay = y;
            subView.current = -1;
        }
        function close() { items = []; trayEntry = null; }
        function focusFirst() { subView.current = -1; subView.move(1); }
        shown: menu.shown && model.length > 0
        readonly property real sw: screen?.width ?? 1920
        readonly property real vw: subView.implicitWidth
        readonly property real vh: subView.implicitHeight
        // flip to the left of the menu when it would run off-screen
        want: Qt.rect(ax + vw + Theme.gap <= sw ? ax : menu.want.x - vw + 4, Math.min(ay, (screen?.height ?? 1080) - vh - Theme.gap), vw, vh)

        MenuView {
            id: subView
            anchors.fill: parent
            minWidth: 160
            items: sub.kept
            onActivated: it => root.run(it)
        }
    }
}
