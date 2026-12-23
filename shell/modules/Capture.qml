import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// The capture toolbar of macOS (⇧⌘5): pictures and recordings of the screen, a window or a selection.
//   stage   what will be captured: dimming, the selection with its handles, the window under the pointer
//   bar     the glass toolbar
//   marks   the countdown, and rings where the mouse clicks while it records
//   thumb   the finished picture in the corner: click to open or mark up, drag it into an app, swipe it away
Scope {
    id: root
    readonly property var kinds: [
        { id: "shot-screen", name: "Capture Entire Screen" }, { id: "shot-window", name: "Capture Selected Window" }, { id: "shot-area", name: "Capture Selected Portion" },
        { id: "rec-screen", name: "Record Entire Screen" }, { id: "rec-window", name: "Record Selected Window" }, { id: "rec-area", name: "Record Selected Portion" }]

    PanelWindow {
        id: stage
        screen: Shell.screen
        visible: Cap.open
        onVisibleChanged: if (visible) keys.forceActiveFocus()
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-capture"
        // given up while the menu is open, so that the compositor hands it back afterwards
        readonly property bool mine: visible && Shell.popup === ""
        onMineChanged: if (mine) keys.forceActiveFocus()
        WlrLayershell.keyboardFocus: mine ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        readonly property rect a: Cap.area
        readonly property bool sel: Cap.what === "area"
        property real t: Cap.open ? 1 : 0
        Behavior on t { NumberAnimation { duration: 160 } }

        Item {
            id: keys
            focus: true
            Keys.onPressed: e => {
                const s = e.modifiers & Qt.ShiftModifier ? 10 : 1, a = Cap.area, big = e.modifiers & Qt.AltModifier;
                const by = (dx, dy) => { if (!stage.sel) { const i = root.kinds.findIndex(k => k.id === Cap.mode); if (dx) Prefs.capMode = root.kinds[(i + dx + 6) % 6].id; return; }
                    Cap.area = big ? Qt.rect(a.x, a.y, Math.max(8, Math.min(stage.width - a.x, a.width + dx * s)), Math.max(8, Math.min(stage.height - a.y, a.height + dy * s)))
                                   : Qt.rect(Math.max(0, Math.min(stage.width - a.width, a.x + dx * s)), Math.max(0, Math.min(stage.height - a.height, a.y + dy * s)), a.width, a.height); };
                if (e.key === Qt.Key_Escape) Cap.cancel();
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) Cap.go();
                else if (e.key === Qt.Key_Left) by(-1, 0); else if (e.key === Qt.Key_Right) by(1, 0);
                else if (e.key === Qt.Key_Up) by(0, -1); else if (e.key === Qt.Key_Down) by(0, 1);
                else if (e.key === Qt.Key_Tab) { const i = root.kinds.findIndex(k => k.id === Cap.mode); Prefs.capMode = root.kinds[(i + 1) % 6].id; }
                else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) Prefs.capMode = root.kinds[e.key - Qt.Key_1].id;
                else return;
                e.accepted = true;
            }
        }

        // everything but the selection is dimmed
        Item {
            anchors.fill: parent; visible: stage.sel; opacity: stage.t
            component Dim: Rectangle { color: Qt.rgba(0, 0, 0, 0.42) }
            Dim { width: parent.width; height: stage.a.y }
            Dim { y: stage.a.y + stage.a.height; width: parent.width; height: parent.height - y }
            Dim { y: stage.a.y; width: stage.a.x; height: stage.a.height }
            Dim { y: stage.a.y; x: stage.a.x + stage.a.width; width: parent.width - x; height: stage.a.height }
        }
        // the whole screen: a frame round the edge
        Rectangle { anchors.fill: parent; visible: Cap.what === "screen"; opacity: stage.t; color: "transparent"; border.width: 4; border.color: Theme.accent }
        // a window
        Rectangle { anchors.fill: parent; visible: Cap.what === "window"; opacity: stage.t; color: Qt.rgba(0, 0, 0, 0.22) }
        Rectangle {
            readonly property var w: Cap.what === "window" ? Cap.target : null
            visible: w !== null
            property rect r: w ? Qt.rect(w.x, w.y, w.w, w.h) : Qt.rect(0, 0, 0, 0)
            x: r.x; y: r.y; width: r.width; height: r.height; radius: Prefs.rounding
            color: Qt.alpha(Theme.accent, 0.38); border.width: 2; border.color: Theme.accent
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property int edge: 0                     // 1 left 2 right 4 top 8 bottom 16 inside 32 new
            property point from
            property rect was
            function zone(x: real, y: real): int {
                const a = stage.a, m = 9;
                if (x < a.x - m || y < a.y - m || x > a.x + a.width + m || y > a.y + a.height + m) return 32;
                const z = (Math.abs(x - a.x) <= m ? 1 : Math.abs(x - a.x - a.width) <= m ? 2 : 0) | (Math.abs(y - a.y) <= m ? 4 : Math.abs(y - a.y - a.height) <= m ? 8 : 0);
                return z || 16;
            }
            readonly property int over: pressed && edge ? edge : stage.sel ? zone(mouseX, mouseY) : 0
            cursorShape: !stage.sel ? Qt.ArrowCursor : over === 32 ? Qt.CrossCursor : over === 16 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                : over === 1 || over === 2 ? Qt.SizeHorCursor : over === 4 || over === 8 ? Qt.SizeVerCursor : over === 5 || over === 10 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: m => {
                if (Shell.popup !== "") { Shell.closePopup(); return; }
                if (m.button === Qt.RightButton) { Shell.openMenu("capture", Cap.options(), (Shell.screen?.x ?? 0) + m.x, m.y, false); return; }
                if (stage.sel) { edge = zone(m.x, m.y); from = Qt.point(m.x, m.y); was = Cap.area; }
                else Cap.go();
            }
            onPositionChanged: m => {
                if (Cap.what === "window") Cap.target = Cap.frames.find(f => m.x >= f.x && m.x < f.x + f.w && m.y >= f.y && m.y < f.y + f.h) ?? null;
                if (!pressed || !edge) return;
                const W = stage.width, H = stage.height, x = Math.max(0, Math.min(W, m.x)), y = Math.max(0, Math.min(H, m.y));
                if (edge === 16) { Cap.area = Qt.rect(Math.max(0, Math.min(W - was.width, was.x + m.x - from.x)), Math.max(0, Math.min(H - was.height, was.y + m.y - from.y)), was.width, was.height); return; }
                let l = was.x, r = was.x + was.width, t = was.y, b = was.y + was.height;
                if (edge === 32) { if (Math.hypot(m.x - from.x, m.y - from.y) < 5) return; l = from.x; r = x; t = from.y; b = y; }
                if (edge & 1) l = x; if (edge & 2) r = x; if (edge & 4) t = y; if (edge & 8) b = y;
                Cap.area = Qt.rect(Math.min(l, r), Math.min(t, b), Math.max(8, Math.abs(r - l)), Math.max(8, Math.abs(b - t)));
            }
            onReleased: edge = 0
        }
        Item {
            visible: stage.sel; opacity: stage.t
            x: stage.a.x; y: stage.a.y; width: stage.a.width; height: stage.a.height
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "white"; strokeWidth: 1.5; strokeStyle: ShapePath.DashLine; dashPattern: [5, 4]; fillColor: "transparent"
                    PathRectangle { width: stage.a.width; height: stage.a.height }
                }
            }
            Repeater {
                model: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]]
                Rectangle {
                    required property var modelData
                    x: parent.width * modelData[0] - 5; y: parent.height * modelData[1] - 5; width: 10; height: 10; radius: 5
                    color: "white"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.35)
                }
            }
        }
        // size of the selection, name of what is under the pointer in the toolbar
        component Note: Rectangle {
            property alias text: nt.text
            width: nt.implicitWidth + 18; height: 24; radius: 12; color: Qt.rgba(0, 0, 0, 0.72)
            Txt { id: nt; anchors.centerIn: parent; color: "white"; font.pixelSize: 12; font.weight: Font.Medium; font.features: { "tnum": 1 } }
        }
        Note {
            visible: stage.sel && ma.pressed && ma.edge > 0
            x: Math.max(4, Math.min(stage.width - width - 4, stage.a.x + stage.a.width / 2 - width / 2)); y: stage.a.y > 34 ? stage.a.y - 32 : stage.a.y + 8
            text: Math.round(stage.a.width) + " × " + Math.round(stage.a.height)
        }
        Note { visible: bar.hint !== "" && Shell.popup === ""; anchors.horizontalCenter: parent.horizontalCenter; y: bar.want.y - 34; text: bar.hint }
    }

    GlassHost {
        id: bar
        name: "capture"; uid: 41
        keys: WlrKeyboardFocus.None
        origin: 0.5; up: true; radius: 27
        shown: Cap.open
        want: Qt.rect(Math.round((Cap.sw - row.implicitWidth - 20) / 2), Cap.sh - 172, row.implicitWidth + 20, 54)
        property string hint: ""
        Row {
            id: row
            x: 10; height: 54; spacing: 4
            component Line: Rectangle { width: 1; height: 26; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
            Rectangle {
                width: 30; height: 30; radius: 15; anchors.verticalCenter: parent.verticalCenter
                color: xm.containsMouse ? Theme.fillHover : Theme.fill
                Sym { anchors.centerIn: parent; text: "close"; size: 17; weight: 600; color: Theme.text }
                MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: bar.hint = containsMouse ? "Cancel" : ""; onClicked: Cap.cancel() }
            }
            Item { width: 4; height: 1 }
            Line {}
            Item {
                id: modes
                width: 6 * 46 + 13; height: 54
                readonly property int idx: root.kinds.findIndex(k => k.id === Cap.mode)
                function at(i: int): real { return i * 46 + (i > 2 ? 13 : 0); }
                Rectangle {
                    x: modes.at(modes.idx) + 2; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 38; radius: 19; color: Theme.fillPress
                    Behavior on x { enabled: bar.show === 1; NumberAnimation { duration: Prefs.reduceMotion ? 0 : 280; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
                }
                Line { x: 3 * 46 + 6 }
                Repeater {
                    model: root.kinds
                    Item {
                        id: k
                        required property var modelData
                        required property int index
                        readonly property string what: modelData.id.split("-")[1]
                        readonly property bool rec: index > 2
                        x: modes.at(index); width: 46; height: 54
                        readonly property color ink: Theme.text
                        // the picture: a screen, a window, a dashed selection; with a dot when it records
                        Item {
                            id: ic
                            anchors.centerIn: parent; width: 26; height: 20
                            scale: km.pressed ? 0.9 : 1
                            Behavior on scale { NumberAnimation { duration: 110 } }
                            layer.enabled: true; layer.samples: 4
                            Shape {
                                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: k.ink; strokeWidth: 1.7; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    strokeStyle: k.what === "area" ? ShapePath.DashLine : ShapePath.SolidLine; dashPattern: [1.9, 2.35]
                                    PathRectangle { x: 1; y: 1; width: 24; height: 18; radius: k.what === "screen" ? 3 : 4.5 }
                                }
                            }
                            Rectangle { visible: k.what === "window"; x: 1; y: 6; width: 24; height: 1.6; color: k.ink }
                            Repeater { model: k.what === "window" ? 3 : 0; Rectangle { required property int index; x: 4.2 + index * 3.2; y: 2.9; width: 1.9; height: 1.9; radius: 1; color: k.ink } }
                            Rectangle { visible: k.what === "screen"; x: 1; y: 14.6; width: 24; height: 1.6; color: k.ink }
                        }
                        Rectangle {
                            visible: k.rec
                            x: ic.x + 17; y: ic.y + 11; width: 13; height: 13; radius: 6.5; color: Theme.red
                            border.width: 2; border.color: Theme.dark ? "#3a3a3e" : "#f0f0f3"
                        }
                        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: bar.hint = containsMouse ? k.modelData.name : ""; onClicked: Prefs.capMode = k.modelData.id }
                    }
                }
            }
            Line {}
            Item { width: 2; height: 1 }
            Rectangle {
                id: opt
                anchors.verticalCenter: parent.verticalCenter
                width: ot.implicitWidth + 38; height: 34; radius: 17
                color: Shell.menuOwner === "capture" ? Theme.fillPress : om.containsMouse ? Theme.fillHover : "transparent"
                Txt { id: ot; x: 13; anchors.verticalCenter: parent.verticalCenter; text: "Options"; font.weight: Font.Medium }
                Sym { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: "keyboard_arrow_down"; size: 17; color: Theme.text }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: bar.hint = ""
                    onPressed: { if (Shell.menuOwner === "capture") { Shell.closePopup(); return; } Shell.openMenu("capture", Cap.options(), (Shell.screen?.x ?? 0) + bar.want.x + 10 + opt.x + opt.width / 2, bar.want.y - 8, true); } }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: gt.implicitWidth + 32; height: 34; radius: 17
                readonly property bool ok: Cap.what === "area"
                color: ok ? (gm.pressed ? Qt.darker(Theme.accent, 1.15) : Theme.accent) : gm.containsMouse ? Theme.fillHover : Theme.fill
                Txt { id: gt; anchors.centerIn: parent; text: Cap.what === "window" ? "Click a Window" : Cap.rec ? "Record" : "Capture"; color: parent.ok ? Theme.accentInk : Theme.text; font.weight: Font.DemiBold }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; enabled: Cap.what !== "window"; onClicked: Cap.go() }
            }
        }
    }

    // ── while it records ──
    PanelWindow {
        id: marks
        screen: Shell.screen
        visible: Cap.count > 0 || Cap.recording && Prefs.capClicks
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-capture-marks"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region {}
        Rectangle {
            visible: Cap.count > 0
            anchors.centerIn: parent; width: 132; height: 132; radius: 66; color: Qt.rgba(0, 0, 0, 0.55)
            Txt {
                id: ct
                anchors.centerIn: parent; text: Cap.count; color: "white"; font.family: Theme.display; font.pixelSize: 72; font.weight: Font.DemiBold
                onTextChanged: if (Cap.count > 0) pop.restart()
                NumberAnimation { id: pop; target: ct; property: "scale"; from: 1.35; to: 1; duration: 420; easing.type: Easing.OutBack }
            }
        }
        Connections { target: Cap; function onClicked(x: real, y: real): void { if (Cap.recording && Prefs.capClicks) ring.createObject(marks.contentItem, { cx: x, cy: y }); } }
        Component {
            id: ring
            Rectangle {
                id: rg
                property real cx
                property real cy
                property real k: 0
                x: cx - width / 2; y: cy - width / 2; width: 18 + 34 * k; height: width; radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.16 * (1 - k)); border.width: 3; border.color: Qt.rgba(1, 1, 1, 0.95 * (1 - k))
                NumberAnimation on k { from: 0; to: 1; duration: 480; easing.type: Easing.OutCubic; onFinished: rg.destroy() }
            }
        }
    }

    // ── the result ──
    PanelWindow {
        id: th
        readonly property var it: Cap.thumb
        property var kept: null
        onItChanged: if (it) kept = it
        property real t: 0                            // 0 off the screen … 1 in the corner
        property real drift: 0                        // swiped to the right
        screen: Shell.screen
        visible: t > 0.001
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "macos-capture-thumb"
        exclusionMode: ExclusionMode.Ignore
        anchors { right: true; bottom: true }
        implicitWidth: 300; implicitHeight: 330
        color: "transparent"
        mask: Region { item: card }
        Connections { target: Cap; function onArrived(): void { th.drift = 0; come.restart(); wait.restart(); } }
        NumberAnimation { id: come; target: th; property: "t"; from: 0; to: 1; duration: Prefs.reduceMotion ? 1 : 420; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
        NumberAnimation { id: leave; target: th; property: "t"; to: 0; duration: Prefs.reduceMotion ? 1 : 260; easing.type: Easing.InCubic; onFinished: { Cap.thumb = null; th.drift = 0; } }
        function go(): void { come.stop(); leave.restart(); }
        Timer { id: wait; interval: 6000; running: th.it !== null && !cm.containsMouse && Shell.menuOwner !== "thumb" && !src.Drag.active; onTriggered: th.go() }
        readonly property string file: kept?.file ?? ""
        function sh(cmd: string): void { Quickshell.execDetached(["sh", "-c", cmd, "thumb", file]); }
        function open(): void { if (kept.video) Menus.open(file); else markup(); go(); }
        function markup(): void { sh('exec satty --filename "$1" --output-filename "$1" --early-exit --copy-command wl-copy'); }
        readonly property var menu: !kept ? [] : [
            { text: "Open", icon: "open_in_new", action: () => { Menus.open(th.file); th.go(); } },
            { text: "Mark Up…", icon: "draw", hidden: kept.video, action: () => { th.markup(); th.go(); } },
            { text: "Show in Files", icon: "folder_open", action: () => { Menus.open(th.file.replace(/\/[^\/]*$/, "")); th.go(); } },
            { sep: true },
            { text: "Copy", icon: "content_copy", action: () => { if (th.kept.video) Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", "file://" + encodeURI(th.file)]); else th.sh('wl-copy --type image/png < "$1"'); th.go(); } },
            { text: "Keep on the Shelf", icon: "move_to_inbox", action: () => { Shelf.add("file", "file://" + encodeURI(th.file), th.file); th.go(); } },
            { text: "Save as GIF", icon: "gif_box", hidden: !kept.video, action: () => { Shell.script("record.sh", ["gif", th.file]); Shell.islandEvent("gif_box", "Making a GIF", "", "transparent"); th.go(); } },
            { sep: true },
            { text: "Move to Trash", icon: "delete", action: () => { th.sh('gio trash "$1"'); th.go(); } }
        ].filter(i => !i.hidden)
        Item {
            id: card
            readonly property real k: pic.implicitWidth > 0 ? pic.implicitWidth / pic.implicitHeight : 16 / 9
            width: k > 1.1 ? 236 : Math.max(90, 236 * k * 0.9); height: Math.min(260, width / k)
            x: th.width - (width + 22) * th.t + th.drift; y: th.height - height - 22
            opacity: 1 - Math.min(0.7, th.drift / 260)
            scale: cm.pressed ? 0.97 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            RectangularShadow { anchors.fill: parent; radius: 11; blur: 26; offset.y: 7; color: Qt.rgba(0, 0, 0, 0.42) }
            ClippingRectangle {
                anchors.fill: parent; radius: 11; color: Theme.dark ? "#2c2c2e" : "#ececef"
                Image { id: pic; anchors.fill: parent; source: th.kept?.pic ?? ""; sourceSize.width: 640; fillMode: Image.PreserveAspectFit; asynchronous: true; mipmap: true }
            }
            Rectangle { anchors.fill: parent; radius: 11; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.45) }
            Rectangle {
                visible: th.kept?.video ?? false
                anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: Qt.rgba(0, 0, 0, 0.5); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
                Sym { anchors.centerIn: parent; text: "play_arrow"; size: 28; fill: 1; color: "white" }
            }
            MouseArea {
                id: cm
                anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point g
                property int way: 0                   // 1 swiped away, 2 dragged into something
                onPressed: m => { const p = mapToItem(null, m.x, m.y); g = p; way = 0; if (m.button === Qt.RightButton) Shell.openMenu("thumb", th.menu, (Shell.screen?.x ?? 0) + Cap.sw - 150, Cap.sh - card.height - 34, true); }
                onPositionChanged: m => {
                    if (!(pressedButtons & Qt.LeftButton)) return;
                    const p = mapToItem(null, m.x, m.y), dx = p.x - g.x, dy = p.y - g.y;
                    if (!way && Math.hypot(dx, dy) > 7) { way = dx > Math.abs(dy) ? 1 : 2; if (way === 2) card.grabToImage(r => { src.Drag.mimeData = Shelf.mime([{ kind: "file", url: "file://" + encodeURI(th.file) }]); src.Drag.imageSource = r.url; src.Drag.hotSpot = Qt.point(card.width / 2, card.height / 2); src.Drag.active = true; }); }
                    if (way === 1) th.drift = Math.max(0, dx);
                }
                onReleased: m => {
                    if (way === 1) { if (th.drift > 50) th.go(); else back.restart(); }
                    else if (!way && m.button === Qt.LeftButton) th.open();
                }
                NumberAnimation { id: back; target: th; property: "drift"; to: 0; duration: 260; easing.type: Easing.OutBack }
            }
        }
        Item { id: src; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction; Drag.onDragFinished: { Drag.active = false; th.go(); } }
    }
}
