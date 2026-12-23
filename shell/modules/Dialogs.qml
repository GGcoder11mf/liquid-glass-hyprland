import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Alert dialogs: Shut Down / Restart / Log Out (with the macOS 60-second countdown) and Empty Trash.
Scope {
    id: dlg
    readonly property bool open: Shell.overlay === "confirm"
    readonly property var kinds: ({
        shutdown: { sym: "power_settings_new", title: "Are you sure you want to shut down your computer now?", verb: "Shut Down", auto: "shut down",
                    run: () => Quickshell.execDetached(["systemctl", "poweroff"]) },
        restart: { sym: "restart_alt", title: "Are you sure you want to restart your computer now?", verb: "Restart", auto: "restart",
                   run: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        logout: { sym: "logout", title: "Are you sure you want to quit all applications and log out now?", verb: "Log Out", auto: "log out",
                  run: () => Quickshell.env("LIQUID_GLASS_SESSION") === "1"       // start afresh, locked (login/session)
                      ? Quickshell.execDetached(["sh", "-c", ': > "$XDG_RUNTIME_DIR/liquid-glass-again"; hyprctl dispatch "hl.dsp.exit()"']) : Shell.dispatch("hl.dsp.exit()") },
        sleep: { sym: "bedtime", title: "Put the computer to sleep?", verb: "Sleep", auto: "",
                 run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        trash: { sym: "delete", title: "Are you sure you want to permanently erase the items in the Trash?", verb: "Empty Trash", auto: "",
                 body: "You can’t undo this action.", run: () => Trash.empty() }
    })
    readonly property var k: kinds[Shell.confirmKind] ?? kinds.shutdown
    property int left: 60
    onOpenChanged: left = 60

    Timer {
        running: dlg.open && dlg.k.auto !== ""
        interval: 1000; repeat: true
        onTriggered: if (--dlg.left <= 0) { const r = dlg.k.run; Shell.closeAll(); r(); }
    }

    // dim + click-catcher
    PanelWindow {
        screen: Shell.screen
        visible: dlg.open
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-dim"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: Qt.rgba(0, 0, 0, 0.18)
        MouseArea { anchors.fill: parent }
    }

    PanelWindow {
        id: alert
        screen: Shell.screen
        visible: dlg.open
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-alert:r20:panel"
        WlrLayershell.keyboardFocus: dlg.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 280
        implicitHeight: col.implicitHeight + 32
        color: "transparent"

        Glass {
            anchors.fill: parent
            radius: 20
            tint: Theme.glassThick
            focus: true
            Keys.onEscapePressed: Shell.closeAll()
            Keys.onReturnPressed: { const r = dlg.k.run; Shell.closeAll(); r(); }

            Column {
                id: col
                x: 16; y: 18
                width: parent.width - 32
                spacing: 10
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56; height: 56; radius: 14
                    gradient: Gradient {
                        GradientStop { position: 0; color: Shell.confirmKind === "trash" ? "#8e8e93" : Qt.lighter(Theme.accent, 1.25) }
                        GradientStop { position: 1; color: Shell.confirmKind === "trash" ? "#5b5b60" : Theme.accent }
                    }
                    Sym { anchors.centerIn: parent; text: dlg.k.sym; size: 32; fill: 1; color: "white" }
                }
                Txt {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: dlg.k.title
                    font.weight: Font.Bold
                    font.pixelSize: Theme.textMd
                }
                Txt {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: text !== ""
                    text: dlg.k.auto ? `If you do nothing, the computer will ${dlg.k.auto} automatically in ${dlg.left} seconds.` : (dlg.k.body ?? "")
                    font.pixelSize: Theme.textSm
                    color: Theme.text2
                    font.features: { "tnum": 1 }
                }
                Item { width: 1; height: 4 }
                Row {
                    width: parent.width
                    spacing: 8
                    component Btn: Rectangle {
                        id: b
                        property string label
                        property bool primary: false
                        signal clicked
                        width: (col.width - 8) / 2; height: 28; radius: 14
                        color: primary ? (ma.pressed ? Qt.darker(Theme.accent, 1.15) : Theme.accent) : (ma.pressed ? Theme.fillPress : ma.containsMouse ? Theme.fillHover : Theme.fill)
                        Txt { anchors.centerIn: parent; text: b.label; font.weight: Font.Medium; color: b.primary ? Theme.accentInk : Theme.text }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
                    }
                    Btn { label: "Cancel"; onClicked: Shell.closeAll() }
                    Btn { label: dlg.k.verb; primary: true; onClicked: { const r = dlg.k.run; Shell.closeAll(); r(); } }
                }
            }
        }
    }
}
