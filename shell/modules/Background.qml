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
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "black"

        WallView {
            anchors.fill: parent
            clockT: Prefs.desktopClock ? 1 : 0
            Behavior on clockT { NumberAnimation { duration: Theme.slow } }
            playing: !Windows.fullscreen && !Shell.locked
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: m => {
                if (m.button === Qt.RightButton) Shell.openMenu("desktop", Menus.desktop, win.modelData.x + m.x, win.modelData.y + m.y, false);
                else if (Shell.widgetEdit) Shell.widgetEdit = false;
                else Shell.closeAll();
            }
        }
    }
}
