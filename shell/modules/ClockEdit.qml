import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Editing the clock where it stands: drag it anywhere, pull a corner for size, the sides for width and height.
// Arrow keys nudge it, ⎋ or a click beside it is done. The lock screen shows the same clock.
Scope {
    PanelWindow {
        id: win
        visible: Shell.clockEdit
        onVisibleChanged: if (visible) keys.forceActiveFocus()
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-clockedit"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        readonly property rect b: Clocks.deskBox
        MouseArea { anchors.fill: parent; onClicked: Shell.clockEdit = false }
        Item {
            id: keys
            focus: true
            Keys.onPressed: e => {
                const s = (e.modifiers & Qt.ShiftModifier ? 20 : 2), x = (win.b.x + win.b.width / 2) / win.width, y = (win.b.y + win.b.height / 2) / win.height;
                const by = (dx, dy) => { Clocks.release(win.width, win.height); Prefs.clockDX = Math.max(0.03, Math.min(0.97, x + dx * s / win.width)); Prefs.clockDY = Math.max(0.06, Math.min(0.94, y + dy * s / win.height)); Prefs.clockPos = "free"; };
                if (e.key === Qt.Key_Escape || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Shell.clockEdit = false;
                else if (e.key === Qt.Key_Left) by(-1, 0); else if (e.key === Qt.Key_Right) by(1, 0);
                else if (e.key === Qt.Key_Up) by(0, -1); else if (e.key === Qt.Key_Down) by(0, 1);
                else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) Clocks.step(e.key === Qt.Key_Tab ? 1 : -1);
                else if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) Prefs.clockSize = Math.min(2.4, Prefs.clockSize + 0.05);
                else if (e.key === Qt.Key_Minus) Prefs.clockSize = Math.max(0.3, Prefs.clockSize - 0.05);
                else return;
                e.accepted = true;
            }
        }
        Rectangle { visible: mv.pressed && Clocks.snapX; x: parent.width / 2; width: 1; height: parent.height; color: Theme.accent }
        Rectangle { visible: mv.pressed && Clocks.snapY; y: parent.height / 2; height: 1; width: parent.width; color: Theme.accent }
        Rectangle {
            id: frame
            x: win.b.x - 18; y: win.b.y - 14; width: win.b.width + 36; height: win.b.height + 28
            radius: 22; color: Qt.rgba(1, 1, 1, 0.05); border.width: 2; border.color: Qt.rgba(1, 1, 1, 0.85)
            MouseArea {
                id: mv
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property point g
                onPressed: m => { const p = mapToItem(null, m.x, m.y); g = Qt.point(p.x - win.b.x - win.b.width / 2, p.y - win.b.y - win.b.height / 2); }
                onPositionChanged: m => { Clocks.release(win.width, win.height); const p = mapToItem(null, m.x, m.y); Clocks.putAt((p.x - g.x) / win.width, (p.y - g.y) / win.height); }
            }
            component Handle: Rectangle {
                id: h
                property string what: "size"
                width: what === "tall" ? 34 : what === "wide" ? 8 : 18; height: what === "wide" ? 34 : what === "tall" ? 8 : 18
                radius: Math.min(width, height) / 2
                color: "white"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.18)
                MouseArea {
                    anchors.fill: parent; anchors.margins: -8
                    cursorShape: h.what === "wide" ? Qt.SizeHorCursor : h.what === "tall" ? Qt.SizeVerCursor : Qt.SizeFDiagCursor
                    property real d0
                    property real v0
                    // measured from the clock's centre, which stays where it is
                    function dist(m) { const p = mapToItem(null, m.x, m.y), x = Math.abs(p.x - win.b.x - win.b.width / 2), y = Math.abs(p.y - win.b.y - win.b.height / 2); return Math.max(12, h.what === "wide" ? x : h.what === "tall" ? y : Math.hypot(x, y)); }
                    readonly property string key: h.what === "wide" ? "clockWide" : h.what === "tall" ? "clockStretch" : "clockSize"
                    onPressed: m => {
                        Clocks.release(win.width, win.height);
                        d0 = dist(m); v0 = Prefs[key];
                    }
                    onPositionChanged: m => Prefs[key] = Math.round(Math.max(h.what === "size" ? 0.3 : 0.6, Math.min(h.what === "wide" ? 1.8 : 2.4, v0 * dist(m) / d0)) * 100) / 100
                }
            }
            Handle { x: parent.width - 11; y: parent.height - 11 }
            Handle { what: "wide"; x: parent.width - 5; y: (parent.height - height) / 2 }
            Handle { what: "tall"; x: (parent.width - width) / 2; y: parent.height - 5 }
        }
    }

    PanelWindow {
        id: bar
        visible: Shell.clockEdit
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-glass-clockbar:pill:panel"
        exclusionMode: ExclusionMode.Ignore
        anchors.bottom: true
        margins.bottom: 104
        implicitWidth: row.implicitWidth + 28
        implicitHeight: 52
        color: "transparent"
        Glass {
            anchors.fill: parent; radius: 26; tint: Theme.glassThick
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 10
                component B: Rectangle {
                    property string text: ""
                    property string sym: ""
                    property string tip: ""
                    property bool on: false
                    property bool main: false
                    signal clicked()
                    anchors.verticalCenter: parent.verticalCenter
                    width: sym !== "" ? 32 : t.implicitWidth + 24; height: 32; radius: 16
                    color: main ? Theme.accent : on ? Theme.fillPress : bm.containsMouse ? Theme.fillHover : "transparent"
                    Sym { visible: parent.sym !== ""; anchors.centerIn: parent; text: parent.sym; size: 19; color: Theme.text }
                    Txt { id: t; visible: parent.sym === ""; anchors.centerIn: parent; text: parent.text; color: parent.main ? Theme.accentInk : Theme.text; font.weight: Font.Medium }
                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
                }
                component Line: Rectangle { width: 1; height: 22; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
                B { sym: "chevron_left"; onClicked: Clocks.step(-1) }
                Txt { width: 104; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; text: Clocks.current.name; font.weight: Font.DemiBold }
                B { sym: "chevron_right"; onClicked: Clocks.step(1) }
                Line {}
                B { text: "Glass"; on: Prefs.clockStyle === "glass"; onClicked: Prefs.clockStyle = "glass" }
                B { text: "Solid"; on: Prefs.clockStyle === "solid"; onClicked: Prefs.clockStyle = "solid" }
                B { text: "Tinted"; on: Prefs.clockStyle === "tinted"; onClicked: Prefs.clockStyle = "tinted" }
                Line {}
                B { text: "Depth"; on: Prefs.depthEffect; onClicked: Prefs.depthEffect = !Prefs.depthEffect }
                B { text: "Date"; on: Prefs.clockShowDate; onClicked: Prefs.clockShowDate = !Prefs.clockShowDate }
                Line {}
                B { text: "Automatic"; on: Prefs.clockPos === "auto"; onClicked: { Prefs.reset(["clockPos", "clockDX", "clockDY", "clockSize", "clockWide", "clockStretch"]); } }
                B { sym: "tune"; onClicked: { Shell.clockEdit = false; Shell.openSettings("clock"); } }
                B { text: "Done"; main: true; onClicked: Shell.clockEdit = false }
            }
        }
    }
}
