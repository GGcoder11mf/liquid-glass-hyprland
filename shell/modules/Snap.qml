import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Drag a window to an edge or corner of the screen: a pane of glass shows the half, quarter or whole it will fill.
Scope {
id: root
GlassHost {
    id: snap
    property string zone: ""
    name: "snap"; uid: 30
    keys: WlrKeyboardFocus.None
    through: true
    WlrLayershell.layer: WlrLayer.Top
    radius: Math.max(12, Prefs.rounding)
    tint: Qt.alpha(Theme.accent, 0.10)
    shown: zone !== ""

    function area(z: string): rect {          // the same numbers as MAC.tile in windows.lua
        const g = 10, r = Hyprland.focusedMonitor?.lastIpcObject?.reserved ?? [0, 0, 0, 0];
        const x = r[0] + g, y = r[1] + g, W = (screen?.width ?? 1920) - r[0] - r[2] - 2 * g, H = (screen?.height ?? 1080) - r[1] - r[3] - 2 * g;
        const hw = Math.floor((W - g) / 2), hh = Math.floor((H - g) / 2);
        const left = ["left", "tl", "bl"].includes(z), right = ["right", "tr", "br"].includes(z), low = ["bl", "br"].includes(z), quarter = z.length === 2;
        return Qt.rect(right ? x + hw + g : x, low ? y + hh + g : y, left || right ? hw : W, quarter ? hh : H);
    }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name === "custom" && e.data.startsWith("macos-split,")) { const [, a, side] = e.data.split(","); root.offerSplit(a, side === "left" ? "right" : "left"); return; }
            if (e.name !== "custom" || !/^macos-(snap|drop),/.test(e.data)) return;
            const [what, zone, addr, x, y] = e.data.split(",");
            const on = Prefs.edgeTiling && !Prefs.tiling && !Windows.split;
            if (what === "macos-snap") {
                if (on && zone !== "") {
                    root.side = "";
                    if (snap.zone === "") { Hyprland.refreshMonitors(); snap.start = Qt.rect(x - (snap.screen?.x ?? 0) - 80, y - (snap.screen?.y ?? 0) - 50, 160, 100); }
                    snap.want = snap.area(zone);
                }
                snap.zone = on ? zone : "";
            } else {
                snap.start = snap.want;       // let go: it dissolves where the window lands
                snap.zone = "";
                if (on && Prefs.snapAssist && /^(left|right)$/.test(zone)) root.offer(addr, zone === "left" ? "right" : "left"); else root.side = "";
                Shell.hypr(`MAC.drop("${addr}", "${on ? zone : ""}", ${x}, ${y})`);
            }
        }
    }
}

// One half is taken: the other windows line up in the other half, click one and it fills it.
property string side: ""
property var others: []
function offer(addr: string, half: string): void {
    const ws = Hyprland.focusedWorkspace?.id;
    others = Windows.all.filter(t => t.address !== addr && t.workspace?.id === ws && !Windows.isSpecial(t)).sort((a, b) => Windows.rank(a) - Windows.rank(b)).slice(0, 6);
    if (!others.length) return;
    late.half = half; late.restart();
}
// Split View: the other half of a whole screen, and every window from every desktop to choose from
property bool full: false
property int splitWs: 101
function offerSplit(addr: string, half: string): void {
    others = Windows.all.filter(t => t.address !== addr && !Windows.isSpecial(t) && (t.workspace?.id ?? 0) < 101).sort((a, b) => Windows.rank(a) - Windows.rank(b)).slice(0, 6);
    full = true; late.half = half; late.interval = 480; late.restart();
}
onSideChanged: if (side === "" && full) { full = false; late.interval = 260; Shell.hypr("MAC.split_alone()"); }
function choose(t: var): void {
    const half = side;
    if (full) { full = false; side = ""; late.interval = 260; Shell.hypr(`MAC.split_add("${t.address}", ${splitWs}, true)`); return; }
    side = "";
    Shell.hypr(`MAC.drop("${t.address}", "${half}", 0, 0)`);
    Windows.focus(t);
}
Timer { id: late; property string half; interval: 260; onTriggered: { root.splitWs = Hyprland.focusedWorkspace?.id ?? 101; root.side = half; } }        // the first window lands first
Connections { target: Shell; function onAnyOpenChanged(): void { if (Shell.anyOpen) root.side = ""; } }
Connections { target: Hyprland; function onRawEvent(e: HyprlandEvent): void { if (["workspacev2", "openwindow", "closewindow"].includes(e.name)) root.side = ""; } }

GlassHost {
    id: pickr
    name: "snapassist"; uid: 32
    keys: root.full ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    radius: Math.max(12, Prefs.rounding)
    tint: Theme.glassThick
    origin: root.side === "left" ? 1 : 0
    shown: root.side !== ""
    onShownChanged: if (shown) {
        const W = screen?.width ?? 1920, H = screen?.height ?? 1080, w = Math.floor((W - 8) / 2);
        want = root.full ? Qt.rect(root.side === "left" ? 10 : w + 18, 10, w - 20, H - 20) : snap.area(root.side);
        esc.forceActiveFocus();
    }
    Item { id: esc; focus: true; Keys.onEscapePressed: root.side = "" }
    MouseArea { anchors.fill: parent; onClicked: root.side = "" }
    Column {
        anchors.centerIn: parent
        spacing: 18
        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: root.others.length ? "Choose a window for this side" : "No other windows are open"; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
        Grid {
            id: g
            anchors.horizontalCenter: parent.horizontalCenter
            columns: root.others.length < 2 ? 1 : 2
            spacing: 18
            readonly property real cw: Math.min(root.others.length < 2 ? 520 : 380, (pickr.want.width - 80 - (columns - 1) * spacing) / columns)
            readonly property real ch: Math.min(cw * 0.6, (pickr.want.height - 150) / Math.ceil(root.others.length / columns) - 50)
            Repeater {
                model: root.others
                Column {
                    id: o
                    required property var modelData
                    readonly property var sz: modelData.lastIpcObject?.size ?? [800, 500]
                    readonly property real k: Math.min(g.cw / sz[0], g.ch / sz[1])
                    width: g.cw; spacing: 8
                    Item {
                        width: g.cw; height: g.ch
                        ClippingRectangle {
                            anchors.centerIn: parent
                            width: o.sz[0] * o.k; height: o.sz[1] * o.k; radius: 10
                            color: Theme.dark ? "#1c1c1e" : "#f2f2f4"
                            scale: om.pressed ? 0.97 : om.containsMouse ? 1.03 : 1
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            ScreencopyView { anchors.fill: parent; captureSource: pickr.visible ? o.modelData.wayland ?? null : null; live: true }
                            Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: om.containsMouse ? 3 : 0; border.color: Theme.accent }
                            MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose(o.modelData) }
                        }
                    }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, g.cw); text: o.modelData.title || Apps.name(Apps.idOf(Windows.cls(o.modelData))); textFormat: Text.PlainText }
                }
            }
        }
    }
}
}
