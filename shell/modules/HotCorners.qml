import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Hot Corners (System Settings › Desktop & Dock): a 2 px trigger in each screen corner. Push the pointer
// into the corner and rest ~150 ms to run its action. Corners set to "none" create no surface at all.
Scope {
    id: hc

    function run(action: string): void {
        switch (action) {
        case "mission": Shell.toggleOverlay("mission"); break;
        case "launchpad": Shell.toggleOverlay("launchpad"); break;
        case "spotlight": Shell.toggleOverlay("spotlight"); break;
        case "notifs": Shell.togglePopup("notifs", -1); break;
        case "control": Shell.togglePopup("control", -1); break;
        case "desktop": Windows.showDesktop(); break;
        case "note": Shell.run("\"$HOME/.local/bin/rice-suite\" notes --new"); break;
        case "clip": Shell.spotlight("clip"); break;
        case "saver": Saver.start(); break;
        case "lock": Quickshell.execDetached(["loginctl", "lock-session"]); break;
        case "sleep": Shell.hypr('hl.dispatch(hl.dsp.dpms({ action = "off" }))'); break;
        }
    }

    Variants {
        model: Quickshell.screens
        Scope {
            id: scr
            required property var modelData

            component Corner: PanelWindow {
                id: c
                property string action: "none"
                property bool top: false
                property bool left: false
                screen: scr.modelData
                visible: action !== "none" && !Windows.fullscreen
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "macos-hotcorner"
                exclusionMode: ExclusionMode.Ignore
                anchors { top: c.top; bottom: !c.top; left: c.left; right: !c.left }
                implicitWidth: 2
                implicitHeight: 2
                color: "transparent"
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: dwell.restart()
                    onExited: dwell.stop()
                }
                Timer { id: dwell; interval: 150; onTriggered: hc.run(c.action) }
            }

            Corner { action: Prefs.hotTL; top: true; left: true }
            Corner { action: Prefs.hotTR; top: true; left: false }
            Corner { action: Prefs.hotBL; top: false; left: true }
            Corner { action: Prefs.hotBR; top: false; left: false }
        }
    }
}
