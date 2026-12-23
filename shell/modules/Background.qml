import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Wallpaper + the clock on it, and the desktop's own right-click menu.
// Static between changes, so Hyprland never has to re-blur the windows above it.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "macos-wall"
        visible: Windows.ground
        readonly property bool first: modelData === Quickshell.screens[0]
        readonly property bool files: Prefs.deskIcons && first
        // Hyprland only keeps a drag on its surface while something has keyboard focus: on an empty desktop, take it
        WlrLayershell.keyboardFocus: files && DeskFiles.renaming !== "" ? WlrKeyboardFocus.Exclusive : files && !Windows.active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "black"

        WallView {
            id: wall
            anchors.fill: parent
            lock: Shell.lockT                    // both clocks travel together: never two of them
            clockT: Prefs.desktopClock ? 1 : 0
            Behavior on clockT { NumberAnimation { duration: Theme.slow } }
            playing: !Windows.fullscreen && !Shell.locked
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            readonly property rect b: wall.clockItem.block
            readonly property bool over: Prefs.desktopClock && Prefs.clockOnDesktop && mouseX > b.x && mouseX < b.x + b.width && mouseY > b.y && mouseY < b.y + b.height
            property bool held: false                  // pressed on the clock: moving the pointer moves it
            property point grab
            cursorShape: Clocks.moving ? Qt.ClosedHandCursor : over ? Qt.OpenHandCursor : Qt.ArrowCursor
            property point from                        // the lasso
            property bool lasso: false
            onPositionChanged: m => {
                if (lasso && !(m.buttons & Qt.LeftButton)) { lasso = false; if (icons.item) icons.item.band = Qt.rect(0, 0, 0, 0); }
                if (lasso && !held) { icons.item?.lasso(Qt.rect(Math.min(from.x, m.x), Math.min(from.y, m.y), Math.abs(m.x - from.x), Math.abs(m.y - from.y))); return; }
                if (!held || !Clocks.moving && Math.hypot(m.x - grab.x - b.x - b.width / 2, m.y - grab.y - b.y - b.height / 2) < 6) return;
                if (!Clocks.moving) Clocks.release(width, height);
                Clocks.moving = true;
                Clocks.putAt((m.x - grab.x) / width, (m.y - grab.y) / height);
            }
            onReleased: { lasso = false; if (icons.item) icons.item.band = Qt.rect(0, 0, 0, 0); held = false; Clocks.moving = false; }
            onCanceled: { lasso = false; if (icons.item) icons.item.band = Qt.rect(0, 0, 0, 0); held = false; Clocks.moving = false; }
            onDoubleClicked: if (over) { Clocks.moving = false; Shell.clockEdit = true; }
            onPressed: m => {
                held = m.button === Qt.LeftButton && over;
                DeskFiles.sel = []; DeskFiles.renaming = "";
                from = Qt.point(m.x, m.y); lasso = m.button === Qt.LeftButton && !held && win.files;
                grab = Qt.point(m.x - b.x - b.width / 2, m.y - b.y - b.height / 2);
                if (m.button === Qt.RightButton) Shell.openMenu("desktop", over ? Menus.clock : Menus.desktop, win.modelData.x + m.x, win.modelData.y + m.y, false);
                else if (Shell.widgetEdit) Shell.widgetEdit = false;
                else Shell.closeAll();
            }
        }
        DropArea { anchors.fill: parent; enabled: win.files; keys: ["text/uri-list"]; onDropped: d => { if (DeskFiles.take(d.urls, "")) d.accept(Qt.MoveAction); } }
        Loader {
            id: icons
            anchors.fill: parent; active: win.files
            focus: true
            opacity: Stage.busy || Shell.clockEdit ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            sourceComponent: DeskIcons {}
            Keys.onPressed: e => {
                const s = DeskFiles.sel; if (!s.length) return;
                if (e.key === Qt.Key_Delete) DeskFiles.trash(s); else if (e.key === Qt.Key_Escape) DeskFiles.sel = [];
                else if (e.key === Qt.Key_F2) DeskFiles.renaming = s[0]; else if (e.key === Qt.Key_Return) DeskFiles.openAll(s); else return;
                e.accepted = true;
            }
        }
        Binding { target: Clocks; property: "deskBox"; value: wall.clockItem.block; when: win.modelData === Quickshell.screens[0] }
        Binding { target: Login; property: "view"; value: wall; when: win.modelData === Quickshell.screens[0] }
        Binding { target: Clocks; property: "deskFit"; value: wall.clockItem.fit; when: win.modelData === Quickshell.screens[0] }
        // guides while it lines up with the middle
        Rectangle { visible: Clocks.moving && Clocks.snapX; x: parent.width / 2; width: 1; height: parent.height; color: Theme.accent }
        Rectangle { visible: Clocks.moving && Clocks.snapY; y: parent.height / 2; height: 1; width: parent.width; color: Theme.accent }
    }
}
