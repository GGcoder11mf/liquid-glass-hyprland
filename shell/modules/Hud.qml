import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Volume HUD (Tahoe): a small glass capsule under the menu bar, top-right, for 1.5 s after a change.
PanelWindow {
    id: hud
    property string kind: "volume"
    property bool on: false
    screen: Shell.screen
    visible: on && Shell.popup === "" && !(Prefs.island && Prefs.islandEvents)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-glass-hud:pill:clear"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: Theme.barHeight + Theme.gap
    margins.right: Theme.gap
    implicitWidth: 250
    implicitHeight: 52
    color: "transparent"

    Connections {
        target: Shell
        function onHud(k: string): void { hud.kind = k; hud.on = true; hide.restart(); }
    }
    Timer { id: hide; interval: 1500; onTriggered: hud.on = false }

    Glass {
        anchors.fill: parent
        radius: height / 2
        tint: Theme.glassThick
        Sym {
            id: ic
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            text: hud.kind === "mic" ? (Audio.micMuted ? "mic_off" : "mic") : Audio.icon
            size: 20
            fill: 1
        }
        Rectangle {
            id: track
            anchors.left: ic.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            height: 6
            radius: 3
            color: Theme.fill
            Rectangle {
                height: parent.height
                radius: 3
                width: parent.width * (hud.kind === "mic" ? (Audio.micMuted ? 0 : 1) : (Audio.muted ? 0 : Math.min(1, Audio.volume)))
                color: Theme.text
                Behavior on width { NumberAnimation { duration: 90 } }
            }
        }
    }
}
