import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// The screen saver over the desktop. On the lock screen LockView draws the same thing.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        visible: Saver.show > 0 && (!Shell.locked || Shell.lockT < 0.5)      // until the lock screen has drawn it too
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-saver"
        WlrLayershell.keyboardFocus: Saver.on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        SaverCover { anchors.fill: parent }
    }
}
