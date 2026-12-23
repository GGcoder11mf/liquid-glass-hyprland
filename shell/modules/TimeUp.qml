import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// "You've reached your limit": in front of an app whose time is up (services/ScreenTime.qml).
Scope {
    id: root
    readonly property bool open: ScreenTime.block !== null && !Shell.locked
    property var b: ({ app: "", name: "", why: "limit", limit: 0 })
    property bool asking: false
    property bool used: false
    onOpenChanged: if (open) { used = true; b = ScreenTime.block; asking = false; Shell.closeAll(); }
    Connections { target: ScreenTime; function onBlockChanged(): void { if (ScreenTime.block) root.b = ScreenTime.block; } }
    LazyLoader {
        active: root.used
        component: GlassHost {
            id: h
            name: "timeup"; uid: 51; radius: 24; scales: true; inMs: 280; origin: 0.5
            shown: root.open
            readonly property real sw: screen?.width ?? 1920
            readonly property real sh: screen?.height ?? 1080
            readonly property real hh: col.implicitHeight + 40
            function around(k: real): rect { return Qt.rect(Math.round((sw - 320 * k) / 2), Math.round((sh - hh * k) / 2), Math.round(320 * k), Math.round(hh * k)); }
            want: around(1); start: around(root.open ? 1.16 : 0.94)
            Item {
                anchors.fill: parent; focus: true
                Keys.onEscapePressed: ScreenTime.dismiss()
                Keys.onReturnPressed: ScreenTime.dismiss()
                Column {
                    id: col
                    x: 20; y: 20; width: 280; spacing: 10
                    Item { anchors.horizontalCenter: parent.horizontalCenter; width: 60; height: 60; IconImage { anchors.fill: parent; source: root.b.app ? Apps.icon(root.b.app) : "" } Rectangle { anchors { right: parent.right; bottom: parent.bottom; margins: -5 } width: 26; height: 26; radius: 13; color: "#5e5ce6"; Sym { anchors.centerIn: parent; text: root.b.why === "down" ? "bedtime" : "hourglass_bottom"; size: 16; fill: 1; color: "white" } } }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.b.why === "down" ? "Downtime" : "Time Limit"; font.weight: Font.Bold; font.pixelSize: 17 }
                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: Theme.text2; text: root.b.why === "down" ? root.b.name + " is not one of the apps you allow right now." : "You have used your " + ScreenTime.span(root.b.limit * 60) + " of " + root.b.name + " for today." }
                    Item { width: 1; height: 2 }
                    component Btn: Rectangle {
                        id: bt
                        property string label
                        property bool primary: false
                        signal clicked
                        width: col.width; height: 32; radius: 16
                        color: primary ? (ma.pressed ? Qt.darker(Theme.accent, 1.15) : Theme.accent) : (ma.pressed ? Theme.fillPress : ma.containsMouse ? Theme.fillHover : Theme.fill)
                        Txt { anchors.centerIn: parent; text: bt.label; font.weight: Font.Medium; color: bt.primary ? Theme.accentInk : Theme.text }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: bt.clicked() }
                    }
                    Btn { label: "OK"; primary: true; onClicked: ScreenTime.dismiss() }
                    Btn { visible: !root.asking; label: "More Time…"; onClicked: root.asking = true }
                    Btn { visible: root.asking; label: "1 More Minute"; onClicked: ScreenTime.grant(1) }
                    Btn { visible: root.asking; label: "15 Minutes"; onClicked: ScreenTime.grant(15) }
                    Btn { visible: root.asking; label: "Ignore for Today"; onClicked: ScreenTime.grant(-1) }
                }
            }
        }
    }
    PanelWindow {
        screen: Shell.screen
        visible: root.open
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-dim"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: Qt.rgba(0, 0, 0, 0.55)
        MouseArea { anchors.fill: parent }
    }
}
