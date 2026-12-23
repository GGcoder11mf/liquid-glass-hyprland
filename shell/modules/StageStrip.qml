import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Stage Manager on the screen: the strip of waiting windows, and the pictures that fly between it and the desktop.
Scope {
    id: root
    // a picture that stands at an angle: its right side is further away
    component Tilt: Matrix4x4 {
        property real k: 1                  // 0 flat … 1 tilted
        property real w: 100
        property real h: 100
        matrix: {
            const a = 0.40 * k, c = Math.cos(a), p = Math.sin(a) / 420, x = w / 2, y = h / 2;
            // move the centre to 0, turn, look at it from 420 px away, move back
            return Qt.matrix4x4(c + x * p, 0, 0, x - x * (c + x * p),   y * p, 1, 0, y - y - x * y * p,   0, 0, 1, 0,   p, 0, 0, 1 - x * p);
        }
    }

    PanelWindow {
        id: strip
        property bool raised: false          // windows cover it: the pointer at the edge brings it up
        screen: Shell.screen
        visible: Stage.on && Stage.groups.length > 0 && !Windows.fullscreen && !Windows.split && Shell.lockT < 0.05
        WlrLayershell.layer: raised ? WlrLayer.Top : WlrLayer.Bottom
        WlrLayershell.namespace: "macos-stage"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true }
        implicitWidth: 172
        color: "transparent"
        mask: Region { item: col }
        HoverHandler { id: over; onHoveredChanged: if (!hovered) down.restart(); else down.stop() }
        Timer { id: down; interval: 350; onTriggered: if (!over.hovered) strip.raised = false }
        Item {
            id: col
            readonly property int n: Math.min(Stage.groups.length, Stage.shownMax)
            y: ((strip.screen?.height ?? 1080) - 60) / 2 - n * Stage.slotH / 2
            width: 166; height: n * Stage.slotH
        }
        Repeater {
            model: Stage.groups.slice(0, Stage.shownMax)
            Item {
                id: g
                required property var modelData
                required property int index
                readonly property bool gone: modelData.wins.some(t => Stage.inAir(t.address))
                x: 0; y: col.y + index * Stage.slotH
                width: 166; height: Stage.slotH
                Behavior on y { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 320; easing.type: Easing.InOutCubic } }
                opacity: gone ? 0 : 1
                scale: ma.pressed ? 0.96 : ma.containsMouse ? 1.05 : 1
                transformOrigin: Item.Left
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Repeater {
                    model: g.modelData.wins.slice(0, 3).reverse()
                    Item {
                        id: th
                        required property var modelData
                        required property int index
                        readonly property int back: Math.min(3, g.modelData.wins.length) - 1 - index      // 0 = in front
                        readonly property var sz: modelData.lastIpcObject?.size ?? [1200, 800]
                        readonly property rect r: Stage.slot(0, 1, sz[0], sz[1])
                        width: r.width; height: r.height
                        x: r.x + back * 7; y: (Stage.slotH - height) / 2 - back * 6
                        opacity: 1 - back * 0.25
                        transform: Tilt { w: th.width; h: th.height; k: ma.containsMouse ? 0.55 : 1; Behavior on k { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } }
                        Shadow { anchors.fill: parent; radius: 7 }
                        ClippingRectangle {
                            anchors.fill: parent; radius: 7; color: Theme.dark ? "#1c1c1e" : "#f2f2f4"
                            ScreencopyView { anchors.fill: parent; captureSource: th.modelData.wayland ?? null; live: false }
                        }
                    }
                }
                AppIcon {
                    source: Apps.icon(Apps.idOf(Windows.cls(g.modelData.wins[0])))
                    size: 34; x: 12; y: Stage.slotH / 2 + Stage.slot(0, 1, ...(g.modelData.wins[0].lastIpcObject?.size ?? [1200, 800])).height / 2 - 24
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        const id = g.modelData.id;
                        if (m.button === Qt.RightButton) Shell.openMenu("stage", [{ header: Apps.name(Apps.idOf(Windows.cls(g.modelData.wins[0]))) }, { text: "Show", icon: "select_window", action: () => Stage.show(id) }, { text: "Add to This Stage", icon: "library_add", shortcut: "⇧ click", action: () => Stage.join(id) }, { sep: true },
                            { text: g.modelData.wins.length > 1 ? "Close Windows" : "Close Window", icon: "close", action: () => g.modelData.wins.forEach(t => Windows.close(t)) }, { sep: true }, { text: "Turn Off Stage Manager", icon: "view_sidebar", action: () => Prefs.stageManager = false }], m.x + 20, g.y + m.y, false);
                        else if (m.modifiers & Qt.ShiftModifier) Stage.join(id);
                        else Stage.show(id);
                        strip.raised = false;
                    }
                }
            }
        }
    }
    PanelWindow {                            // the edge: brings the strip in front of the windows
        screen: Shell.screen
        visible: strip.visible && !strip.raised
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-hotcorner"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true }
        margins { top: 200; bottom: 200 }
        implicitWidth: 2
        color: "transparent"
        MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: rest.restart(); onExited: rest.stop() }
        Timer { id: rest; interval: 120; onTriggered: { strip.raised = true; down.restart(); } }
    }

    // ── on the way ──
    LazyLoader {
        active: Stage.flights.length > 0
        PanelWindow {
            id: air
            screen: Shell.screen
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "macos-genie"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}
            property int ready: 0
            onReadyChanged: if (ready >= Stage.flights.length) Stage.begin()
            Repeater {
                model: Stage.flights
                Item {
                    id: p
                    required property var modelData
                    readonly property var f: modelData
                    readonly property real t: Stage.t
                    readonly property real near: f.out ? t : 1 - t           // 1 = at the strip
                    function mix(a: real, b: real): real { return a + (b - a) * t; }
                    x: mix(f.from.x, f.to.x) - (air.screen?.x ?? 0); y: mix(f.from.y, f.to.y) - (air.screen?.y ?? 0)
                    width: mix(f.from.width, f.to.width); height: mix(f.from.height, f.to.height)
                    visible: Stage.flying
                    transform: Tilt { w: p.width; h: p.height; k: p.near }
                    ClippingRectangle {
                        anchors.fill: parent; radius: 16 + (7 - 16) * p.near; color: "transparent"
                        ScreencopyView { anchors.fill: parent; captureSource: p.f.win?.wayland ?? null; live: false; onHasContentChanged: if (hasContent) air.ready++ }
                    }
                    AppIcon { source: p.f.icon; size: 34; x: -8; y: parent.height - 24; opacity: Math.max(0, p.near * 3 - 2) }
                }
            }
        }
    }
}
