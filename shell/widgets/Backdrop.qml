import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The frosted desktop behind Launchpad and Mission Control. A surface of its own, so the compositor can cross-fade the
// blur; on the same surface as the icons it could only be on or off. (rules.lua: "macos-full", above the Dock, below the rest)
PanelWindow {
    id: back
    property bool shown: false
    property color wash: "transparent"            // needs an alpha above ignore_alpha (0.01), or nothing is blurred
    readonly property int bleed: 48               // overhang: the lens edge sits off-screen
    screen: Shell.screen
    visible: shown
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-full:r0:c0"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    margins { top: -bleed; bottom: -bleed; left: -bleed; right: -bleed }
    mask: Region {}
    color: wash
}
