import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Click-outside catcher (also draws the open popup's shadow) + the dropdown menu and its submenu.
Scope {
    id: root

    // ── catcher: everything below the menu bar; a click closes the popup ──
    PanelWindow {
        screen: Shell.screen
        visible: Shell.popup !== "" || Shell.overlay === "spotlight"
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
        Shadow {
            // fades in with the panel's own open animation instead of popping in at full strength
            opacity: Shell.popup !== "" && Shell.popRect.width > 0 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            x: Shell.popRect.x; y: Shell.popRect.y - Theme.barHeight
            width: Shell.popRect.width; height: Shell.popRect.height
            radius: Shell.popup === "menu" ? Theme.radiusMenu : Theme.radiusPanel
        }
        Shadow {
            opacity: sub.visible ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            x: Shell.subRect.x; y: Shell.subRect.y - Theme.barHeight
            width: Shell.subRect.width; height: Shell.subRect.height
            radius: Theme.radiusMenu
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
    PanelWindow {
        id: menu
        readonly property var items: Shell.trayMenu ? root.fromTray(trayOpener.children.values) : Shell.menuItems
        readonly property bool shown: Shell.popup === "menu" && items.length > 0
        screen: Shell.screen
        visible: shown
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-menu:r" + Theme.radiusMenu + ":panel"
        WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        readonly property real sx: screen?.x ?? 0
        readonly property real sw: screen?.width ?? 1920
        margins.left: Math.max(Theme.gap, Math.min(sw - implicitWidth - Theme.gap, Shell.menuX - sx - (Shell.menuCentered ? implicitWidth / 2 : 0)))
        margins.top: Shell.menuAbove ? Shell.menuY - implicitHeight
            : Math.max(0, Math.min(Shell.menuY, (screen?.height ?? 1080) - implicitHeight - Theme.gap))
        implicitWidth: view.implicitWidth
        implicitHeight: view.implicitHeight
        color: "transparent"
        onShownChanged: { view.current = -1; sub.close(); }
        onItemsChanged: { view.current = -1; sub.close(); }      // sliding to another menu-bar title
        // the catcher draws the menu's shadow from this rect: a live binding, so it can never be left behind
        Binding {
            target: Shell; property: "popRect"; when: menu.shown
            value: Qt.rect(menu.margins.left, menu.margins.top, menu.implicitWidth, menu.implicitHeight)
            restoreMode: Binding.RestoreNone
        }

        Glass {
            anchors.fill: parent
            radius: Theme.radiusMenu
            tint: Theme.glassThick
            MenuView {
                id: view
                anchors.fill: parent
                focus: true
                items: menu.items
                onActivated: it => root.run(it)
                onOpenSub: (it, y) => sub.openFor(it, menu.margins.left + menu.width - 4, menu.margins.top + y)
                onCloseSub: sub.close()
                Keys.onPressed: e => {
                    const inSub = sub.visible && subView.current >= 0;
                    if (e.key === Qt.Key_Escape) Shell.closePopup();
                    else if (inSub && e.key === Qt.Key_Down) subView.move(1);
                    else if (inSub && e.key === Qt.Key_Up) subView.move(-1);
                    else if (inSub && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) subView.trigger(subView.current);
                    else if (inSub && e.key === Qt.Key_Left) { subView.current = -1; sub.close(); }
                    else if (e.key === Qt.Key_Down) view.move(1);
                    else if (e.key === Qt.Key_Up) view.move(-1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) view.trigger(view.current);
                    else if (e.key === Qt.Key_Right && view.items[view.current]?.sub) { view.trigger(view.current); sub.focusFirst(); }
                    else if (e.key === Qt.Key_Left && sub.visible) sub.close();
                    else return;
                    e.accepted = true;
                }
            }
        }
    }

    // ── submenu (one level) ──
    PanelWindow {
        id: sub
        property var items: []
        property var trayEntry: null
        property real ax: 0
        property real ay: 0
        readonly property var model: trayEntry ? root.fromTray(subOpener.children.values) : items
        function openFor(it, x, y) {
            trayEntry = it.tray ?? null;
            items = it.tray ? [] : it.sub;
            ax = x; ay = y;
            subView.current = -1;
        }
        function close() { items = []; trayEntry = null; }
        function focusFirst() { subView.current = -1; subView.move(1); }
        screen: Shell.screen
        visible: menu.shown && model.length > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-submenu:r" + Theme.radiusMenu + ":panel"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; left: true }
        readonly property real sw: screen?.width ?? 1920
        // flip to the left of the menu when it would run off-screen
        margins.left: ax + implicitWidth + Theme.gap <= sw ? ax : menu.margins.left - implicitWidth + 4
        margins.top: Math.min(ay, (screen?.height ?? 1080) - implicitHeight - Theme.gap)
        implicitWidth: subView.implicitWidth
        implicitHeight: subView.implicitHeight
        color: "transparent"
        Binding {
            target: Shell; property: "subRect"; when: sub.visible
            value: Qt.rect(sub.margins.left, sub.margins.top, sub.implicitWidth, sub.implicitHeight)
            restoreMode: Binding.RestoreNone
        }
        Glass {
            anchors.fill: parent
            radius: Theme.radiusMenu
            tint: Theme.glassThick
            MenuView {
                id: subView
                anchors.fill: parent
                minWidth: 160
                items: sub.model
                onActivated: it => root.run(it)
            }
        }
    }
}
