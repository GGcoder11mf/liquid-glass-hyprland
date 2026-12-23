import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// An open Dock folder: its newest files fan out over the Dock, or stand in a pane of glass.
Scope {
    id: root
    readonly property var all: Stacks.files[Stacks.open] ?? []
    property string last: ""                 // keeps its content while it closes
    property var shown: []
    property string mode: "fan"
    readonly property string now: Stacks.open
    onNowChanged: if (now) { last = now; mode = Stacks.mode; shown = all.slice(0, mode === "fan" ? 9 : 24); }
    onAllChanged: if (now) shown = all.slice(0, mode === "fan" ? 9 : 24)
    readonly property int more: Math.max(0, all.length - shown.length)
    readonly property string openText: more > 0 && now ? more + (all.length >= 60 ? "+" : "") + " more in Files" : "Open in Files"
    function shut(): void { Stacks.open = ""; }
    function launch(f: var): void { shut(); Menus.open(f.path); }

    component Pic: Item {
        id: pc
        property var f
        property bool dark: false
        ClippingRectangle {
            visible: pc.f?.pic ?? false
            anchors.centerIn: parent
            readonly property real k: im.implicitWidth > 0 ? Math.min(pc.width / im.implicitWidth, pc.height / im.implicitHeight) : 0
            width: im.implicitWidth * k; height: im.implicitHeight * k
            radius: 5; color: "transparent"
            Image { id: im; antialiasing: true; anchors.fill: parent; source: pc.f?.pic ? pc.f.url : ""; sourceSize: Qt.size(192, 192); fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true }
        }
        IconImage { visible: pc.f && !pc.f.pic; anchors.centerIn: parent; implicitSize: Math.min(pc.width, pc.height); mipmap: true; source: pc.f && !pc.f.pic ? Stacks.icon(pc.f) : "" }
        Rectangle { anchors.fill: parent; radius: 6; color: "#000"; opacity: pc.dark ? 0.25 : 0 }
    }
    // dragging a file out copies it
    Item {
        id: src
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.onDragFinished: { Drag.active = false; root.shut(); }
    }
    function pick(f: var, from: Item): void {
        src.Drag.mimeData = { "text/uri-list": f.url + "\r\n", "text/plain": f.path };
        from.grabToImage(r => { src.Drag.imageSource = r.url; src.Drag.hotSpot = Qt.point(from.width / 2, from.height / 2); src.Drag.active = true; });
    }
    component Hit: MouseArea {
        property var f
        property Item pic
        property point at
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: m => at = Qt.point(m.x, m.y)
        onPositionChanged: m => { if (pressed && !src.Drag.active && Math.hypot(m.x - at.x, m.y - at.y) > 8) root.pick(f, pic); }
        onClicked: root.launch(f)
    }

    // ── the fan ──
    PanelWindow {
        id: fan
        readonly property bool on: root.now !== "" && root.mode === "fan"
        property real t: on ? 1 : 0
        Behavior on t { NumberAnimation { duration: Prefs.reduceMotion ? 0 : fan.on ? 340 : 240; easing.type: fan.on ? Easing.OutCubic : Easing.InCubic } }
        screen: Shell.screen
        visible: t > 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-stackfan"
        WlrLayershell.keyboardFocus: on ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region { item: fan.on ? back : null }
        MouseArea { id: back; anchors.fill: parent; onPressed: root.shut() }
        Item { focus: true; Keys.onEscapePressed: root.shut() }
        readonly property int n: root.shown.length + 1
        readonly property real cell: 64
        // the arc: item k stands k cells up and a little further to the right each time, leaning along
        function px(k: real): real { return Stacks.from.x + Stacks.from.width / 2 + 1.55 * k * k; }
        function py(k: real): real { return Stacks.from.y - 14 - (k + 0.5) * cell; }
        Repeater {
            model: fan.n
            Item {
                id: c
                required property int index
                readonly property bool end: index === fan.n - 1
                readonly property var f: end ? null : root.shown[index]
                // they leave one after the other, all along the same arc
                readonly property real k: Math.max(0, Math.min(1, fan.t * 1.35 - 0.35 * index / Math.max(1, fan.n))) * (index + 1) - 1
                readonly property bool hot: hm.containsMouse || (end && em.containsMouse)
                width: 56; height: 56
                x: fan.px(Math.max(0, k)) - 28; y: k >= 0 ? fan.py(k) - 28 : fan.py(0) - 28 + (-k) * (Stacks.from.y + Stacks.from.height / 2 - fan.py(0))
                rotation: Math.max(0, k) * 1.75
                opacity: Math.min(1, fan.t * 2.2); z: -index; antialiasing: true
                scale: k < 0 ? 1 + k * 0.25 : 1
                Pic { id: cp; visible: !c.end; anchors.fill: parent; f: c.f; dark: hm.pressed }
                Rectangle {
                    visible: c.end; antialiasing: true; anchors.fill: parent; radius: 28; color: Theme.dark ? Qt.rgba(0.35, 0.36, 0.38, 0.86) : Qt.rgba(0.9, 0.94, 0.94, 0.86)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
                    Sym { renderType: Text.CurveRendering; anchors.centerIn: parent; text: "redo"; size: 32; weight: 600; color: Theme.text }
                }
                Rectangle {
                    anchors { right: parent.left; rightMargin: 9; verticalCenter: parent.verticalCenter }
                    width: tx.width + 26; height: 26; radius: 13; antialiasing: true
                    opacity: Math.max(0, fan.t * 2 - 1)
                    color: c.hot ? Theme.accent : Theme.dark ? Qt.rgba(0.17, 0.17, 0.19, 0.88) : Qt.rgba(0.95, 0.97, 0.97, 0.88)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, Theme.dark ? 0.16 : 0.5)
                    Txt { id: tx; renderType: Text.CurveRendering; anchors.centerIn: parent; text: c.end ? root.openText : c.f?.name ?? ""; textFormat: Text.PlainText; width: Math.min(implicitWidth, 260); elide: Text.ElideMiddle; font.weight: Font.Medium; color: c.hot ? "white" : Theme.text }
                }
                Hit { id: hm; enabled: !c.end; visible: enabled; anchors { fill: parent; leftMargin: -tx.width - 38; topMargin: -4; bottomMargin: -4 } f: c.f; pic: cp }
                MouseArea { id: em; enabled: c.end; visible: enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; anchors { fill: parent; leftMargin: -tx.width - 38 } onClicked: { root.shut(); Menus.open(Stacks.full(root.last)); } }
            }
        }
    }

    // ── the grid ──
    GlassHost {
        id: grid
        readonly property int cols: Math.max(3, Math.min(6, Math.ceil(Math.sqrt(root.shown.length * 1.4))))
        readonly property int rows: Math.max(1, Math.ceil(root.shown.length / cols))
        readonly property real cw: 104
        readonly property real ch: 106
        name: "stack"; uid: 33
        shown: root.now !== "" && root.mode === "grid"
        up: true; origin: 0.5; scales: true; inMs: 280; outMs: 240
        radius: Theme.radiusPanel
        start: Stacks.from
        readonly property real wd: cols * cw + 24
        readonly property real hg: rows * ch + 92
        want: Qt.rect(Math.round(Math.max(8, Math.min((screen?.width ?? 1920) - wd - 8, Stacks.from.x + Stacks.from.width / 2 - wd / 2))), Math.round(Stacks.from.y - hg - 18), wd, hg)
        HoverHandler { id: gh }
        Item {
            anchors.fill: parent; focus: true
            Keys.onEscapePressed: root.shut()
            Txt { x: 18; y: 13; text: Stacks.name(root.last); font.pixelSize: 15; font.weight: Font.DemiBold }
            Txt { visible: root.shown.length === 0; anchors.centerIn: parent; text: "Empty"; color: Theme.text2 }
            Grid {
                x: 12; y: 42; columns: grid.cols
                Repeater {
                    model: root.shown
                    Item {
                        id: g
                        required property var modelData
                        width: grid.cw; height: grid.ch
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 12; color: gm.containsMouse ? Theme.fill : "transparent" }
                        Pic { id: gp; x: 20; y: 8; width: 64; height: 56; f: g.modelData; dark: gm.pressed }
                        Txt { x: 5; y: 68; width: parent.width - 10; horizontalAlignment: Text.AlignHCenter; text: g.modelData.name; textFormat: Text.PlainText; font.pixelSize: Theme.textSm; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                        Hit { id: gm; anchors.fill: parent; f: g.modelData; pic: gp }
                    }
                }
            }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                width: ot.implicitWidth + 32; height: 28; radius: 14; color: om.containsMouse ? Theme.fillHover : Theme.fill
                Txt { id: ot; anchors.centerIn: parent; text: root.openText; font.weight: Font.Medium }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.shut(); Menus.open(Stacks.full(root.last)); } }
            }
        }
    }
    PanelWindow {                            // a click anywhere else closes it
        visible: grid.shown
        screen: Shell.screen
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "macos-stackback"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        MouseArea { anchors.fill: parent; onPressed: root.shut() }
    }
}
