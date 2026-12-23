import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import qs.services
import qs.widgets

// The Dock. Two surfaces per screen, both anchored to the bottom edge at full width:
//   vis  — glass platter + icons + indicators + badges on ONE surface. The compositor's lens is the
//          platter only: the liquidglass plugin's ":in" mode reads it from this surface's input region,
//          which is exactly the platter. Glass and icons move together, in the same commits, and no
//          layer surface is resized per frame. (Top layer.)
//   ui   — invisible pointer tracker + tooltip + drag ghost. One MouseArea handles hover, clicks and
//          drags for every icon, so moving between icons never "leaves" anything (no flicker); its
//          input region only grows while magnified. (Overlay layer, not blurred.)
// Magnification: raised-cosine falloff around the pointer; the dock grows around the pointer so the
// icon under it stays under it (like macOS) instead of re-centring and sliding icons away.
Variants {
    model: Quickshell.screens

    Scope {
        id: dock
        required property var modelData
        readonly property real screenW: modelData.width

        // ── metrics ──
        readonly property int size: Prefs.dockSize
        readonly property int maxSize: Prefs.dockMagnify ? Math.max(size, Prefs.dockMagnifySize) : size
        readonly property int pad: Math.round(size * 0.235)
        readonly property int spacing: Math.round(size * 0.18)
        readonly property int dockH: size + 2 * pad
        readonly property int bottomGap: 6
        readonly property int sepW: Math.round(size * 0.32)
        readonly property real radius: Math.round(dockH * 0.34)
        readonly property real reach: size * 2.7                       // magnification reaches ~2.7 icons each side
        readonly property int stripH: Math.max(maxSize, Math.round(size * 1.45)) + pad + bottomGap + 4
        readonly property int uiH: stripH + 140                        // + tooltip / drag-to-remove room
        readonly property int slotW: size + spacing

        // ── model: pinned + running, | minimised windows, Trash ──
        readonly property var pinned: DesktopEntries.applications.values.length >= 0 ? Prefs.dockPinned.filter(id => id === "launchpad" || id === "settings" || DesktopEntries.byId(id)) : []
        readonly property var extra: Prefs.dockShowRecents ? Windows.apps.filter(a => !pinned.includes(a)) : []
        readonly property var items: {
            const out = pinned.map(id => ({ kind: "app", id: id, pinned: true }));
            for (const id of extra) out.push({ kind: "app", id: id, pinned: false });
            out.push({ kind: "sep", id: "sep" });
            for (const p of Stacks.list) out.push({ kind: "stack", id: p });
            for (const w of Windows.minimized) out.push({ kind: "min", id: Apps.idOf(Windows.cls(w)), win: w });
            out.push({ kind: "trash", id: "trash" });
            return out;
        }

        // ── pointer state ──
        property real mouseX: -1e4          // screen-local; kept after leaving so the shrink is smooth
        property bool hovered: false
        readonly property bool menuOpen: Shell.popup === "menu" && Shell.menuOwner.startsWith("dock:")
        property real mag: hovered && Prefs.dockMagnify && !menuOpen && dragIndex < 0 ? 1 : 0
        Behavior on mag { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }

        // ── drag to reorder / remove ──
        property int pressIndex: -1
        property real pressX: 0
        property real pressY: 0
        property int dragIndex: -1
        property real dragX: 0
        property real dragY: 0
        readonly property bool removing: dragIndex >= 0 && items[dragIndex]?.pinned === true && dragY < ui.height - stripH - 40
        readonly property int dragTarget: {           // insertion slot among the pinned apps
            if (dragIndex < 0) return -1;
            const first = (screenW - restWidth) / 2 + pad;
            const t = Math.round((dragX - first - size / 2) / slotW);
            const max = items[dragIndex].pinned ? pinned.length - 1 : pinned.length;
            return Math.max(0, Math.min(max, t));
        }

        // ── layout (one pass, shared by both surfaces) ──
        // an app that joins grows into its place, one that leaves lets the others close up
        function keyOf(it) { return it.kind === "min" ? "min:" + it.win.address : it.kind + ":" + it.id; }
        property var known: null
        property var fresh: ({})
        property real freshT: 1
        property int gapAt: -1
        property real gapW: 0
        function age(it) { return freshT < 1 && fresh[keyOf(it)] ? freshT : 1; }
        onItemsChanged: {
            const now = items.map(keyOf), old = known;
            known = now;
            if (!old || Prefs.reduceMotion || dragIndex >= 0) return;
            const add = now.filter(k => !old.includes(k)), gone = old.filter(k => !now.includes(k));
            if (add.length && add.length < 4) { const f = {}; for (const k of add) f[k] = true; fresh = f; freshT = 0; joinA.restart(); }
            if (gone.length === 1 && !add.length) { gapAt = old.indexOf(gone[0]); gapW = slotW; leaveA.restart(); }
        }
        NumberAnimation { id: joinA; target: dock; property: "freshT"; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        NumberAnimation { id: leaveA; target: dock; property: "gapW"; to: 0; duration: 300; easing.type: Easing.InOutCubic; onFinished: dock.gapAt = -1 }

        function baseW(it) { return it.kind === "sep" ? sepW : size; }
        readonly property real restWidth: {
            let w = 2 * pad + spacing * (items.length - 1);
            for (const it of items) w += baseW(it);
            return w;
        }
        readonly property var layout: {
            const n = items.length;
            const rest = restWidth + gapW - items.reduce((a, it) => a + (1 - age(it)) * (baseW(it) + spacing), 0);
            const restLeft = (screenW - rest) / 2;
            const sizes = [], steps = [];
            let x = restLeft + pad, shift = 0, grow = 0;
            for (let i = 0; i < n; i++) {
                const a = age(items[i]), b = baseW(items[i]) * a;
                if (i === gapAt) x += gapW;
                let s = b;
                if (items[i].kind !== "sep" && mag > 0) {
                    const d = Math.abs(mouseX - (x + b / 2));
                    const f = d < reach ? (Math.cos(Math.PI * d / reach) + 1) / 2 : 0;
                    s = (size + (maxSize - size) * mag * f) * a;
                }
                sizes.push(s);
                // the share of this slot left of the pointer grows leftwards, the rest rightwards
                const frac = Math.max(0, Math.min(1, (mouseX - (x - spacing / 2)) / (b + spacing)));
                shift += (s - b) * frac;
                grow += s - b;
                steps.push(spacing * a);
                x += b + spacing * a;
            }
            const width = rest + grow;
            const left = Math.max(4, Math.min(screenW - width - 4, restLeft - shift));
            const xs = [];
            let xx = left + pad;
            for (let i = 0; i < n; i++) { if (i === gapAt) xx += gapW; xs.push(xx); xx += sizes[i] + steps[i]; }
            return { left: left, width: width, xs: xs, sizes: sizes };
        }
        readonly property int hoverIndex: {
            if (!hovered || dragIndex >= 0) return -1;
            const L = layout;
            for (let i = 0; i < items.length; i++) {
                if (items[i].kind === "sep") continue;
                if (mouseX >= L.xs[i] - spacing / 2 && mouseX < L.xs[i] + L.sizes[i] + spacing / 2) return i;
            }
            return -1;
        }
        // the platter gives up one slot while an app is being dragged off it
        property real removeShrink: removing ? slotW : 0
        Behavior on removeShrink { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // ── autohide ──
        readonly property bool shown: !Prefs.dockAutohide && !Windows.split || hovered || menuOpen || dragIndex >= 0 || Shell.overlay === "launchpad"
        property real hideT: shown ? 0 : 1
        Behavior on hideT { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        readonly property real hideY: Math.max(hideT, Shell.lockT) * (dockH + bottomGap + 6)
        readonly property bool fullscreen: Hyprland.focusedMonitor?.name === modelData.name && Windows.fullscreen

        // where minimised windows sit, for the genie effect
        readonly property bool main: modelData === Quickshell.screens[0]
        Binding { when: dock.main; target: Genie; property: "dockY"; value: dock.modelData.y + dock.modelData.height - dock.bottomGap - dock.pad - dock.size * 0.14 }
        Binding { when: dock.main; target: Genie; property: "trashX"; value: dock.modelData.x + (dock.screenW + dock.restWidth) / 2 - dock.pad - dock.size - dock.spacing }
        Binding { when: dock.main; target: Genie; property: "icons"; value: {
            const out = [], y = Math.round(dock.modelData.y + dock.modelData.height - dock.bottomGap - dock.pad - dock.size / 2);
            let x = dock.modelData.x + (dock.screenW - dock.restWidth) / 2 + dock.pad;
            for (const it of dock.items) { const b = dock.baseW(it); if (it.kind === "app" && it.id !== "launchpad") for (const k of Genie.keys(it.id)) out.push(k + "=" + Math.round(x + b / 2) + "," + y); x += b + dock.spacing; }
            return out.join(";");
        } }
        Binding { when: dock.main; target: Genie; property: "slots"; value: { const o = {}; let x = dock.modelData.x + (dock.screenW - dock.restWidth) / 2 + dock.pad; for (const it of dock.items) { const b = dock.baseW(it); if (it.kind === "min") o[it.win.address] = x + b / 2; x += b + dock.spacing; } return o; } }

        function openContext(i: int): void {
            const it = items[i];
            const running = it.kind === "app" && Windows.isRunning(it.id);
            let m = [];
            if (it.kind === "stack") {
                const mode = Stacks.modeOf(Prefs.dockStacks.find(s => Stacks.pathOf(s) === it.id) ?? "");
                m = [{ header: "View Content as" },
                     { text: "Fan", icon: "network_wifi", checked: mode === "fan", action: () => Stacks.setMode(it.id, "fan") },
                     { text: "Grid", icon: "grid_view", checked: mode === "grid", action: () => Stacks.setMode(it.id, "grid") },
                     { text: "Automatic", icon: "auto_awesome", checked: mode === "auto", action: () => Stacks.setMode(it.id, "auto") },
                     { sep: true },
                     { text: "Remove from Dock", icon: "remove_circle", action: () => Stacks.remove(it.id) },
                     { text: "Open “" + Stacks.name(it.id) + "”", icon: "folder_open", action: () => Menus.open(Stacks.full(it.id)) }];
            } else if (it.kind === "trash") {
                m = [{ text: "Open", action: () => Menus.open("trash:///") },
                     { sep: true },
                     { text: "Empty Trash", enabled: Trash.full, action: () => Shell.confirm("trash") }];
            } else if (it.kind === "min") {
                m = [{ text: "Restore", action: () => Windows.restore(it.win) },
                     { text: "Close", action: () => Windows.close(it.win) }];
            } else {
                const wins = Windows.forApp(it.id).filter(t => Windows.wsName(t) !== "special:minimized");
                if (wins.length) {
                    m.push({ header: "Windows" });
                    for (const t of wins.slice(0, 10)) m.push({ text: t.title || Apps.name(it.id), checked: t === Windows.active, action: () => Windows.focus(t) });
                    m.push({ sep: true });
                }
                if (it.id !== "launchpad" && it.id !== "settings") {
                    m.push({ text: "Keep in Dock", checked: Prefs.dockPinned.includes(it.id), action: () => Prefs.dockPinned.includes(it.id) ? Prefs.unpin(it.id) : Prefs.pin(it.id) });
                    m.push({ text: "Rename…", action: () => { Shell.settingsFind = Apps.name(it.id); Shell.openSettings("apps"); } });
                    m.push({ sep: true });
                }
                if (running) {
                    m.push({ text: "Show All Windows", action: () => Shell.toggleOverlay("mission") });
                    m.push({ text: "Hide", action: () => Windows.hideApp(it.id) });
                    m.push({ text: "Quit", action: () => Windows.quitApp(it.id) });
                } else {
                    m.push({ text: "Open", action: () => Apps.launchId(it.id) });
                    if (Stacks.background.includes(it.id)) m.push({ text: "Stop Running in Background", icon: "cancel", action: () => Stacks.stop(it.id) });
                }
            }
            const L = layout;
            Shell.openMenu("dock:" + it.id, Menus.dress(m), modelData.x + L.xs[i] + L.sizes[i] / 2, modelData.height - dockH - bottomGap - 8, true);
        }
        function activate(i: int): void {
            const it = items[i];
            if (it.kind === "stack") { const L = layout, s = L.sizes[i]; Stacks.toggle(it.id, Qt.rect(L.xs[i] + (s - size) / 2, modelData.height - bottomGap - pad - size, size, size)); return; }
            Shell.closeAll();
            if (it.kind === "trash") Menus.open("trash:///");
            else if (it.kind === "min") Windows.restore(it.win);
            else if (it.id === "launchpad" || it.id === "settings") Apps.launchId(it.id);
            else Windows.activateApp(it.id);
        }
        function finishDrag(): void {
            const it = items[dragIndex];
            const target = dragTarget, remove = removing;
            dragIndex = -1;
            if (!it || it.kind !== "app") return;
            if (remove) Prefs.unpin(it.id);
            else {
                if (!it.pinned) Prefs.pin(it.id);
                Prefs.movePinned(it.id, target);
            }
        }
        function notifCount(id: string): int {
            const name = Apps.name(id).toLowerCase();
            let n = 0;
            for (const x of Notifs.all) {
                const a = (x.appName || "").toLowerCase();
                if (a && (a === name || Apps.matches(id, x.appName))) n++;
            }
            return n;
        }

        // ══ visual surface: glass + icons ══
        PanelWindow {
            id: vis
            screen: dock.modelData
            visible: !dock.fullscreen && (dock.hideT < 0.999 || !Prefs.dockAutohide) && !Shell.away
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "macos-glass-dock:in:f34:clear"
            exclusiveZone: Prefs.dockAutohide ? 0 : dock.dockH + dock.bottomGap
            anchors { bottom: true; left: true; right: true }
            implicitHeight: dock.stripH
            color: "transparent"
            // = the lens (input itself lands on ui, above). The narrow rectangle on top tells the plugin where
            // and how far the glass swells up around the magnified icons.
            mask: Region {
                item: platter
                Region {
                    readonly property int sw: Math.round(platter.swellW / 8)
                    x: Math.round(platter.x + platter.swellX - sw / 2)
                    y: platter.y - height
                    width: height > 0 ? sw : 0
                    height: Math.round(platter.swellH)
                }
            }

            readonly property real baseY: height - dock.bottomGap - dock.pad + dock.hideY   // icons stand on this line

            Item {
                id: platter
                x: Math.round(dock.layout.left + dock.removeShrink / 2)
                width: Math.round(dock.layout.width - dock.removeShrink)
                y: Math.round(vis.height - dock.bottomGap - dock.dockH + dock.hideY)
                height: dock.dockH
                readonly property real swellH: Prefs.dockLiquid ? Math.round((dock.maxSize - dock.size) * 0.92 * dock.mag) : 0
                readonly property real swellW: Math.round(dock.reach * 1.28 / 8) * 8
                readonly property real swellX: Math.max(dock.radius, Math.min(width - dock.radius, dock.mouseX - x))
                Glass {
                    anchors.fill: parent
                    swellX: platter.swellX; swellW: platter.swellW; swellH: platter.swellH
                    swellRoom: dock.maxSize - dock.size + 2
                    radius: dock.radius
                    tint: Theme.glassClear
                    rim: 0                         // the compositor draws the specular rim on the real lens
                    bevel: 0
                    sheen: 0.35
                }
            }

            Repeater {
                model: dock.items

                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property real s: dock.layout.sizes[index] ?? dock.size
                    readonly property bool isSep: modelData.kind === "sep"
                    readonly property bool running: modelData.kind === "app" && (Windows.apps.includes(modelData.id) || Windows.isRunning(modelData.id))
                    readonly property bool bouncing: Prefs.dockBounce && modelData.kind === "app" && (modelData.id in Apps.launching)
                    readonly property bool pressed: dock.pressIndex === index && dock.dragIndex < 0
                    readonly property int badge: modelData.kind === "app" ? dock.notifCount(modelData.id) : 0

                    // while dragging, every other icon slides to its place in the final order
                    readonly property real dragShift: {
                        const di = dock.dragIndex;
                        if (di < 0 || index === di) return 0;
                        const k = index - (index > di ? 1 : 0);            // position without the dragged icon
                        const newPos = k + (!dock.removing && k >= dock.dragTarget ? 1 : 0);
                        return (newPos - index) * dock.slotW;
                    }
                    property real shiftA: dragShift
                    Behavior on shiftA { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                    x: (dock.layout.xs[index] ?? 0) + shiftA
                    width: s
                    y: vis.baseY - s
                    height: s
                    opacity: dock.dragIndex === index || modelData.kind === "min" && Genie.flying(modelData.win.address) ? 0 : 1

                    Rectangle {                     // separator
                        visible: cell.isSep
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - dock.size * 0.86
                        width: 1
                        height: dock.size * 0.72
                        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.16)
                    }

                    Item {
                        id: iconBox
                        visible: !cell.isSep
                        width: cell.s
                        height: cell.s
                        property real jump: 0
                        transform: Translate { y: -iconBox.jump }
                        SequentialAnimation on jump {
                            running: cell.bouncing
                            loops: Animation.Infinite
                            alwaysRunToEnd: true
                            NumberAnimation { to: dock.size * 0.42; duration: 260; easing.type: Easing.OutQuad }
                            NumberAnimation { to: 0; duration: 260; easing.type: Easing.InQuad }
                            PauseAnimation { duration: 80 }
                        }
                        // pressed: the icon darkens like macOS
                        layer.enabled: cell.pressed
                        layer.effect: MultiEffect { brightness: -0.32 }

                        // drawn once at full magnification, then only scaled by the GPU. (IconImage would render the SVG
                        // again for every size, which made the Dock drop to 20 fps under the pointer.)
                        Item {                      // a folder: the newest three on a pile, or an arrow while it is open
                            id: pile
                            visible: cell.modelData.kind === "stack"
                            width: dock.maxSize; height: dock.maxSize
                            transformOrigin: Item.TopLeft; scale: cell.s / dock.maxSize
                            readonly property var fs: visible ? (Stacks.files[cell.modelData.id] ?? []).slice(0, 3) : []
                            readonly property bool open: visible && Stacks.open === cell.modelData.id
                            property real o: open ? 1 : 0
                            Behavior on o { NumberAnimation { duration: 180 } }
                            IconImage { visible: pile.visible && !pile.fs.length; opacity: 1 - pile.o; anchors.centerIn: parent; implicitSize: pile.width * 0.94; source: Quickshell.iconPath("folder"); mipmap: true }
                            Repeater {
                                model: pile.fs.slice().reverse()
                                Item {
                                    required property var modelData
                                    required property int index
                                    readonly property int back: pile.fs.length - 1 - index
                                    width: pile.width * (0.86 - back * 0.07); height: pile.height * 0.70
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: pile.height * (0.24 - back * 0.115); opacity: 1 - pile.o
                                    ClippingRectangle {
                                        visible: modelData.pic; anchors.fill: parent; radius: pile.width * 0.06; color: "#888"
                                        Image { anchors.fill: parent; source: modelData.pic ? modelData.url : ""; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
                                    }
                                    IconImage { visible: !modelData.pic; anchors.centerIn: parent; implicitSize: parent.height; source: modelData.pic ? "" : Stacks.icon(modelData); mipmap: true }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent; anchors.margins: pile.width * 0.05; radius: width * 0.235; opacity: pile.o; visible: opacity > 0
                                color: Theme.dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.32)
                                Sym { anchors.centerIn: parent; text: "keyboard_arrow_down"; size: pile.width * 0.6; weight: 600; color: "white" }
                            }
                        }
                        AppIcon {
                            visible: cell.modelData.kind !== "min" && cell.modelData.kind !== "stack"
                            source: cell.modelData.kind === "stack" ? "" : Apps.icon(cell.modelData.id)
                            size: dock.maxSize; res: dock.maxSize
                            keep: true
                            transformOrigin: Item.TopLeft
                            scale: cell.s / dock.maxSize
                        }
                        // minimised window: thumbnail with the app badge
                        ClippingRectangle {
                            visible: cell.modelData.kind === "min"
                            anchors.centerIn: parent
                            width: parent.width * 0.92
                            height: parent.height * 0.72
                            radius: 6
                            color: Theme.tile
                            ScreencopyView {
                                anchors.fill: parent
                                captureSource: cell.modelData.kind === "min" ? cell.modelData.win?.wayland ?? null : null
                                live: false
                            }
                        }
                        IconImage {
                            visible: cell.modelData.kind === "min"
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            implicitSize: Math.round(dock.size * 0.42)
                            source: Apps.icon(cell.modelData.id)
                            mipmap: true
                        }
                        // notification badge
                        Rectangle {
                            visible: cell.badge > 0
                            x: parent.width - width * 0.78
                            y: -height * 0.18
                            height: Math.round(dock.size * 0.36)
                            width: Math.max(height, badgeText.implicitWidth + 10)
                            radius: height / 2
                            color: "#ff3b30"
                            Txt {
                                id: badgeText
                                anchors.centerIn: parent
                                text: cell.badge > 99 ? "99+" : String(cell.badge)
                                color: "white"
                                font.pixelSize: Math.round(dock.size * 0.22)
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    Rectangle {                     // running indicator
                        readonly property bool quiet: !cell.running && cell.modelData.kind === "app" && Stacks.background.includes(cell.modelData.id)     // no window, but not gone
                        visible: (cell.running || quiet) && Prefs.dockIndicators
                        width: 4; height: 4; radius: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: cell.height + dock.pad - 7.5
                        color: quiet ? Qt.rgba(0.55, 0.55, 0.57, 0.85) : Theme.dark ? Qt.rgba(1, 1, 1, 0.78) : Qt.rgba(0, 0, 0, 0.62)
                    }
                }
            }
        }

        // ══ pointer surface: hover, clicks, drags, tooltip ══
        PanelWindow {
            id: ui
            screen: dock.modelData
            visible: !dock.fullscreen
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "macos-dock-ui"
            // Hyprland only keeps a drag on its surface while something has keyboard focus: on an empty desktop, take it
            WlrLayershell.keyboardFocus: Windows.active ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true; left: true; right: true }
            implicitHeight: dock.uiH
            color: "transparent"
            mask: Region { item: hit }

            readonly property real off: height - dock.stripH        // ui y = vis y + off
            readonly property real baseY: off + vis.baseY

            Item {
                id: hit
                readonly property bool big: dock.hovered || dock.dragIndex >= 0
                x: dock.dragIndex >= 0 ? 0 : Math.floor(dock.layout.left) - (big ? 6 : 0)
                width: dock.dragIndex >= 0 ? ui.width : Math.ceil(dock.layout.width) + (big ? 12 : 0)
                y: dock.dragIndex >= 0 ? 0
                   : dock.hideT > 0.5 ? ui.height - 2
                   : big ? Math.floor(ui.baseY - dock.maxSize - 8) : Math.floor(ui.height - dock.bottomGap - dock.dockH)
                height: ui.height - y
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: dock.hoverIndex >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: dock.hovered = true
                onExited: if (dock.dragIndex < 0) dock.hovered = false
                onPositionChanged: m => {
                    dock.mouseX = m.x;
                    if (dock.pressIndex >= 0 && dock.dragIndex < 0 && (m.buttons & Qt.LeftButton)) {
                        const it = dock.items[dock.pressIndex];
                        if (it?.kind === "app" && Math.hypot(m.x - dock.pressX, m.y - dock.pressY) > 7) {
                            Shell.closeAll();
                            dock.dragIndex = dock.pressIndex;
                        }
                    }
                    if (dock.dragIndex >= 0) { dock.dragX = m.x; dock.dragY = m.y; }
                }
                onPressed: m => {
                    dock.mouseX = m.x;
                    dock.pressIndex = dock.hoverIndex;
                    dock.pressX = m.x; dock.pressY = m.y;
                    dock.dragX = m.x; dock.dragY = m.y;
                }
                onReleased: m => {
                    const i = dock.pressIndex;
                    dock.pressIndex = -1;
                    if (dock.dragIndex >= 0) { dock.finishDrag(); dock.hovered = area.containsMouse; return; }
                    if (i < 0 || i !== dock.hoverIndex) return;
                    if (m.button === Qt.RightButton) dock.openContext(i);
                    else if (m.button === Qt.MiddleButton && dock.items[i].kind === "app") Apps.launchId(dock.items[i].id);
                    else if (m.button === Qt.LeftButton) dock.activate(i);
                }
                onPressAndHold: {
                    if (dock.dragIndex >= 0 || dock.pressIndex < 0) return;
                    const i = dock.pressIndex;
                    dock.pressIndex = -1;
                    dock.openContext(i);
                }
                onCanceled: { dock.pressIndex = -1; dock.dragIndex = -1; }
            }

            // files dropped on a folder, the Trash or an app
            DropArea {
                anchors.fill: parent
                keys: ["text/uri-list"]
                onEntered: d => { dock.mouseX = d.x; dock.hovered = true; }
                onPositionChanged: d => dock.mouseX = d.x
                onExited: dock.hovered = false
                onDropped: d => { const it = dock.items[dock.hoverIndex]; dock.hovered = false; if (it && Stacks.drop(it, d.urls)) d.accept(Qt.CopyAction); }
            }

            // name label: one label that glides from icon to icon. Its place is always "where the icon is now" plus a
            // leftover offset that a critically damped spring takes to zero: it keeps its speed when the next icon comes
            // before it has arrived (fast sweeps), and it never trails behind the magnified icon once it is there.
            Rectangle {
                id: tip
                readonly property int idx: dock.hoverIndex
                // stays up between icons (divider, edges) as long as the pointer is on the Dock
                readonly property bool show: (idx >= 0 || shownIdx >= 0) && dock.hovered && !dock.menuOpen && dock.dragIndex < 0 && dock.pressIndex < 0 && Stacks.open === ""
                property int shownIdx: -1
                property string oldText: ""
                property bool gliding: false
                property real mix: 0                      // 1 = still the old name … 0 = the new one
                property real offX: 0
                property real offY: 0
                property real offW: 0
                property var vel: [0, 0, 0]
                function settle(): void { gliding = false; offX = offY = offW = mix = 0; vel = [0, 0, 0]; }
                FrameAnimation {
                    running: tip.gliding
                    onTriggered: {
                        const dt = Math.min(frameTime, 0.034), w = 32, e = Math.exp(-w * dt);
                        const o = [tip.offX, tip.offY, tip.offW], v = tip.vel, no = [], nv = [];
                        for (let i = 0; i < 3; i++) {
                            const c = v[i] + w * o[i];
                            no.push((o[i] + c * dt) * e);
                            nv.push((v[i] - w * c * dt) * e);
                        }
                        tip.vel = nv; tip.offX = no[0]; tip.offY = no[1]; tip.offW = no[2];
                        tip.mix *= Math.exp(-dt / 0.05);
                        if (Math.abs(no[0]) + Math.abs(no[1]) + Math.abs(no[2]) < 0.4 && tip.mix < 0.02) tip.settle();
                    }
                }
                readonly property real s: dock.layout.sizes[shownIdx] ?? dock.size
                readonly property real cx: (dock.layout.xs[shownIdx] ?? 0) + s / 2
                readonly property real ty: ui.baseY - s - height - 10
                readonly property real tw: Math.min(tipText.implicitWidth, 320) + 24

                function nameOf(i: int): string {
                    const it = dock.items[i];
                    return !it ? "" : it.kind === "min" ? (it.win?.title ?? "") : it.kind === "stack" ? Stacks.name(it.id) : Apps.name(it.id);
                }
                onIdxChanged: {
                    if (idx < 0 || idx === shownIdx) return;
                    const moving = opacity > 0.05 && shownIdx >= 0;
                    const x0 = x + width / 2, y0 = y, w0 = width, t0 = nameOf(shownIdx);
                    shownIdx = idx;
                    if (!moving) { settle(); return; }    // first icon: just appear there
                    oldText = t0; mix = 1;
                    offX = x0 - cx; offY = y0 - ty; offW = w0 - tw;
                    gliding = true;
                }

                visible: opacity > 0.01 && shownIdx >= 0
                opacity: show ? 1 : 0
                onVisibleChanged: if (!visible) { settle(); shownIdx = dock.hoverIndex; }
                Behavior on opacity { NumberAnimation { duration: tip.show ? 110 : 140 } }
                width: tw + offW
                x: gliding ? cx + offX - width / 2 : Math.round(cx - width / 2)
                y: gliding ? ty + offY : Math.round(ty)
                height: 28
                radius: 9
                clip: gliding
                color: Theme.dark ? Qt.rgba(0.11, 0.11, 0.12, 0.88) : Qt.rgba(0.97, 0.97, 0.98, 0.92)
                border.width: 1
                border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
                Txt {
                    id: tipText
                    anchors.centerIn: parent
                    text: tip.nameOf(tip.shownIdx)
                    font.weight: Font.Medium
                    width: Math.min(implicitWidth, 320)
                    elide: Text.ElideRight
                    opacity: 1 - tip.mix
                }
                Txt {
                    anchors.centerIn: parent
                    visible: tip.mix > 0
                    text: tip.oldText
                    font.weight: Font.Medium
                    width: Math.min(implicitWidth, 320)
                    elide: Text.ElideRight
                    opacity: Math.max(0, tip.mix * 2 - 1)
                }
            }

            // drag ghost + "Remove" label
            Item {
                visible: dock.dragIndex >= 0
                x: dock.dragX - dock.size / 2
                y: dock.dragY - dock.size / 2
                width: dock.size; height: dock.size
                AppIcon {
                    readonly property var it: dock.items[dock.dragIndex]
                    source: !it ? "" : Apps.icon(it.id)
                    size: dock.size; res: dock.maxSize; keep: true
                    opacity: dock.removing ? 0.7 : 1
                    scale: dock.removing ? 0.9 : 1
                    Behavior on scale { NumberAnimation { duration: 140 } }
                }
                Rectangle {
                    visible: dock.removing
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -height - 8
                    width: rmText.implicitWidth + 22; height: 26; radius: 9
                    color: Theme.dark ? Qt.rgba(0.11, 0.11, 0.12, 0.88) : Qt.rgba(0.97, 0.97, 0.98, 0.92)
                    Txt { id: rmText; anchors.centerIn: parent; text: "Remove"; font.weight: Font.Medium }
                }
            }
        }
    }
}
