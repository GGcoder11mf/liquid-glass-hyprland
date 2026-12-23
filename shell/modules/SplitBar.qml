import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// Split View's divider: drag it to give one app more room, double click for equal halves.
// The surface covers the screen (so a drag has steady coordinates) but only takes input on the divider.
PanelWindow {
    id: sb
    screen: Shell.screen
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "macos-splitbar"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    readonly property int gap: 8
    readonly property int ws: Hyprland.focusedWorkspace?.id ?? 1
    readonly property var here: Windows.split ? Windows.all.filter(t => t.workspace?.id === ws && t.lastIpcObject?.at) : []
    readonly property var tiled: here.filter(t => !t.lastIpcObject.floating)
    readonly property bool on: tiled.length === 2 && here.length === 2 && !Windows.fullscreen && Shell.lockT < 0.05
    readonly property real edge: on ? Math.min(...tiled.map(t => t.lastIpcObject.at[0] + t.lastIpcObject.size[0])) - (screen?.x ?? 0) : width / 2
    property real held: -1
    readonly property real at: held >= 0 ? held : edge
    visible: on || fade > 0
    property real fade: on ? 1 : 0
    Behavior on fade { NumberAnimation { duration: sb.on ? 260 : 90 } }
    onOnChanged: if (on) held = -1
    mask: Region { x: Math.round(sb.at) - 2; width: sb.on ? sb.gap + 4 : 0; height: sb.height }

    function send(): void {
        const v = Math.max(0.2, Math.min(0.8, held / (width - gap)));
        Hyprland.dispatch(`hl.dsp.layout("ratio ${v.toFixed(4)}")`);
    }
    Timer { id: pace; interval: 16; onTriggered: sb.send() }
    Timer { id: settle; interval: 420; onTriggered: { Hyprland.refreshToplevels(); done.restart(); } }
    Timer { id: done; interval: 120; onTriggered: sb.held = -1 }

    Rectangle {
        x: Math.round(sb.at); width: sb.gap; height: parent.height
        opacity: sb.fade
        color: Qt.rgba(0, 0, 0, 0.6)
        Rectangle {
            anchors.centerIn: parent
            width: 4; radius: 2
            height: ma.pressed ? 72 : ma.containsMouse ? 60 : 44
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            color: Qt.rgba(1, 1, 1, ma.pressed || ma.containsMouse ? 0.95 : 0.55)
        }
    }
    MouseArea {
        id: ma
        x: Math.round(sb.at) - 2; width: sb.gap + 4; height: parent.height
        hoverEnabled: true
        cursorShape: Qt.SplitHCursor
        property real off: 0
        onPressed: m => { off = mapToItem(null, m.x, 0).x - sb.at; settle.stop(); done.stop(); sb.held = sb.at; Shell.hypr("MAC.split_drag(true)"); }
        onPositionChanged: m => {
            if (!pressed) return;
            const w = sb.width - sb.gap, x = mapToItem(null, m.x, 0).x - off;
            sb.held = Math.max(w * 0.2, Math.min(w * 0.8, Math.abs(x - w / 2) < 14 ? w / 2 : x));       // sticks to the middle a little
            if (!pace.running) pace.start();
        }
        onReleased: { pace.stop(); sb.send(); Shell.hypr("MAC.split_drag(false)"); settle.restart(); }
        onDoubleClicked: { sb.held = (sb.width - sb.gap) / 2; sb.send(); settle.restart(); }
    }
}
