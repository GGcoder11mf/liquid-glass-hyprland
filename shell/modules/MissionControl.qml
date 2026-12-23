import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import qs.services
import qs.widgets

// Mission Control: the Spaces bar (every desktop as a miniature, + to add one) and this desktop's
// windows spread out as live thumbnails. Click a window to go to it, a desktop to switch, drag a window
// onto a desktop to move it there, hover a window for its title and close button. ⎋ / click empty space.
PanelWindow {
    id: mc
    readonly property bool open: Shell.overlay === "mission"
    screen: Shell.screen
    visible: open || progress > 0.01          // stay mapped while the close animation plays
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-over"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: open ? null : noInput          // while it fades out, clicks already go to the desktop
    Region { id: noInput }
    anchors { top: true; bottom: true; left: true; right: true }
    readonly property int bleed: 48              // overhang: the backdrop lens edge sits off-screen
    margins { top: -bleed; bottom: -bleed; left: -bleed; right: -bleed }
    color: "transparent"

    readonly property var mon: Hyprland.monitors.values.find(m => m.name === screen?.name) ?? null
    readonly property int curWs: Hyprland.focusedWorkspace?.id ?? 1
    readonly property var desktops: {
        const ids = Hyprland.workspaces.values.filter(w => w.id > 0 && w.id < 101 && (!w.monitor || w.monitor.name === screen?.name)).map(w => w.id);
        if (!ids.includes(curWs) && curWs < 101) ids.push(curWs);
        return ids.sort((a, b) => a - b);
    }
    // full-screen Split View spaces come after the desktops, named after what is in them
    readonly property var splits: Hyprland.workspaces.values.filter(w => w.id > 100 && w.id < 200 && (!w.monitor || w.monitor.name === screen?.name)).map(w => w.id).sort((a, b) => a - b)
    function spaceName(id) {
        if (id < 101) return "Desktop " + id;
        const l = Windows.all.filter(t => t.workspace?.id === id).sort((a, b) => geo(a).x - geo(b).x).map(t => Apps.name(Apps.idOf(Windows.cls(t))));
        return l.join(" & ") || "Split View";
    }
    readonly property var wins: Windows.all.filter(t => t.workspace?.id === curWs && !Windows.isSpecial(t))
    property var dragging: null
    property int dropWs: -1
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 300; easing.type: Easing.OutCubic } }
    onOpenChanged: if (open) { Hyprland.refreshToplevels(); keys.forceActiveFocus(); }

    function geo(t) {
        const o = t?.lastIpcObject;
        const ox = mon?.x ?? 0, oy = mon?.y ?? 0;
        return o?.at ? { x: o.at[0] - ox, y: o.at[1] - oy, w: o.size[0], h: o.size[1] } : { x: 0, y: 0, w: 800, h: 500 };
    }

    // grid layout that keeps each window's aspect ratio and the reading order of their positions
    readonly property var layout: {
        const n = wins.length;
        if (!n) return [];
        const W = area.width, H = area.height, gap = 28;
        const sorted = wins.slice().sort((a, b) => { const A = geo(a), B = geo(b); return (A.y + A.h / 2) - (B.y + B.h / 2) || A.x - B.x; });
        let best = null;
        for (let rows = 1; rows <= n; rows++) {
            const cols = Math.ceil(n / rows);
            const cw = (W - gap * (cols - 1)) / cols, ch = (H - gap * (rows - 1)) / rows;
            let s = 0;
            for (const t of sorted) { const g = geo(t); s += Math.min(cw / g.w, ch / g.h, 1); }
            if (!best || s > best.s) best = { rows, cols, cw, ch, s };
        }
        const out = [];
        for (let r = 0; r < best.rows; r++) {
            const row = sorted.slice(r * best.cols, (r + 1) * best.cols);
            const items = row.map(t => { const g = geo(t); const k = Math.min(best.cw / g.w, best.ch / g.h, 1); return { t, w: g.w * k, h: g.h * k }; });
            const rowW = items.reduce((a, i) => a + i.w, 0) + gap * (items.length - 1);
            let x = (W - rowW) / 2;
            const y0 = r * (best.ch + gap) + (H - best.rows * best.ch - gap * (best.rows - 1)) / 2;
            for (const i of items) { out.push({ t: i.t, x, y: y0 + (best.ch - i.h) / 2, w: i.w, h: i.h }); x += i.w + gap; }
        }
        return out;
    }

    property var backdrop: Backdrop { shown: mc.open || mc.progress > 0.06; wash: Theme.dark ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.10) }
    MouseArea { anchors.fill: parent; onClicked: Shell.closeAll() }

    Item {
        id: keys
        focus: true
        Keys.onEscapePressed: Shell.closeAll()
        Keys.onPressed: e => {
            if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { Windows.goWorkspace(e.key - Qt.Key_0); }
            else if (e.key === Qt.Key_Left) Shell.hypr("MAC.space(-1)");
            else if (e.key === Qt.Key_Right) Shell.hypr("MAC.space(1)");
        }
    }

    Item {
        id: screenArea
        anchors.fill: parent
        anchors.margins: mc.bleed
        opacity: Math.min(1, mc.progress * 9)        // solid until they are back on their windows

        // ── Spaces bar ── (comes down from the top edge)
        Row {
            id: spaces
            anchors.horizontalCenter: parent.horizontalCenter
            y: 18 - 170 * (1 - mc.progress)
            spacing: 16
            readonly property real thumbW: 176
            readonly property real thumbH: thumbW * (screenArea.height / Math.max(1, screenArea.width))

            Repeater {
                model: [...mc.desktops, ...mc.splits]
                Column {
                    id: sp
                    required property int modelData
                    readonly property bool current: modelData === mc.curWs
                    readonly property bool target: mc.dropWs === modelData
                    spacing: 6
                    Item {
                        width: spaces.thumbW; height: spaces.thumbH
                        scale: spMa.containsMouse || sp.target ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 140 } }
                        ClippingRectangle {
                            anchors.fill: parent
                            radius: 8
                            color: "black"
                            Image {
                                anchors.fill: parent
                                source: "file://" + Wall.current
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(spaces.thumbW * 2, spaces.thumbH * 2)
                                asynchronous: true
                            }
                            // miniature windows
                            Repeater {
                                model: Windows.all.filter(t => t.workspace?.id === sp.modelData)
                                Rectangle {
                                    required property var modelData
                                    readonly property var g: mc.geo(modelData)
                                    readonly property real k: spaces.thumbW / Math.max(1, screenArea.width)
                                    x: g.x * k; y: g.y * k; width: g.w * k; height: g.h * k
                                    radius: 2
                                    color: Theme.dark ? Qt.rgba(0.16, 0.16, 0.18, 0.92) : Qt.rgba(0.96, 0.96, 0.97, 0.95)
                                    border.width: 0.5
                                    border.color: Qt.rgba(1, 1, 1, 0.25)
                                    IconImage {
                                        anchors.centerIn: parent
                                        visible: implicitSize >= 8
                                        implicitSize: Math.max(1, Math.min(32, Math.min(parent.width, parent.height) * 0.5))
                                        source: Apps.icon(Apps.idOf(Windows.cls(parent.modelData)))
                                    }
                                }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3
                            radius: 11
                            color: "transparent"
                            border.width: 3
                            border.color: sp.target ? Theme.accent : sp.current ? Qt.rgba(1, 1, 1, 0.9) : "transparent"
                        }
                        MouseArea {
                            id: spMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Windows.goWorkspace(sp.modelData); Shell.closeAll(); }
                        }
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, spaces.thumbW); elide: Text.ElideRight
                        text: mc.spaceName(sp.modelData)
                        font.pixelSize: 12
                        font.weight: sp.current ? Font.DemiBold : Font.Medium
                        color: "white"
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.4)
                    }
                }
            }
            // add a desktop
            Item {
                width: 44; height: spaces.thumbH
                Rectangle {
                    anchors.centerIn: parent
                    width: 40; height: 40; radius: 20
                    color: addMa.containsMouse ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.18)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3)
                    Sym { anchors.centerIn: parent; text: "add"; size: 22; color: "white" }
                }
                MouseArea {
                    id: addMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Windows.goWorkspace(Math.max(...mc.desktops) + 1)
                }
            }
        }

        // ── windows ──
        Item {
            id: area
            x: 60
            y: spaces.y + spaces.height + 44
            width: parent.width - 120
            height: parent.height - y - 60
        }

        Txt {
            visible: mc.wins.length === 0
            anchors.centerIn: area
            text: "No windows on " + mc.spaceName(mc.curWs)
            font.pixelSize: Theme.textLg
            color: Qt.rgba(1, 1, 1, 0.7)
        }

        Repeater {
            model: ScriptModel { values: [...mc.wins] }      // the windows themselves, not the layout: thumbnails survive every change
            Item {
                id: w
                required property var modelData
                readonly property var t: modelData
                readonly property var slot: mc.layout.find(l => l.t === t) ?? { x: 0, y: 0, w: 1, h: 1 }
                readonly property var g: mc.geo(t)
                readonly property bool hovered: wMa.containsMouse
                // fly from the window's real place into the grid
                x: area.x + (mc.progress * slot.x + (1 - mc.progress) * (g.x - area.x))
                y: area.y + (mc.progress * slot.y + (1 - mc.progress) * (g.y - area.y))
                // scaled, not resized: a capture loses its picture for a frame whenever its size changes
                width: slot.w
                height: slot.h
                transform: [
                    Scale {
                        xScale: mc.progress + (1 - mc.progress) * w.g.w / Math.max(1, w.width)
                        yScale: mc.progress + (1 - mc.progress) * w.g.h / Math.max(1, w.height)
                    },
                    Translate { x: wMa.drag.active ? dragProxy.x : 0; y: wMa.drag.active ? dragProxy.y : 0 }
                ]
                z: wMa.drag.active ? 10 : 0

                ClippingRectangle {
                    id: thumb
                    anchors.fill: parent
                    radius: 10
                    color: Theme.dark ? "#1c1c1e" : "#f2f2f4"
                    ScreencopyView {
                        anchors.fill: parent
                        captureSource: mc.visible ? w.t?.wayland ?? null : null      // until the last frame: the picture flies back too
                        live: true
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: 14
                    color: "transparent"
                    border.width: 4
                    border.color: Theme.accent
                    visible: w.hovered && !wMa.drag.active
                }
                IconImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.bottom
                    implicitSize: 44
                    source: Apps.icon(Apps.idOf(Windows.cls(w.t)))
                }
                // title
                Rectangle {
                    visible: w.hovered && !wMa.drag.active
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 28
                    width: Math.min(title.implicitWidth + 20, 360); height: 24; radius: 12
                    color: Qt.rgba(0, 0, 0, 0.55)
                    Txt {
                        id: title
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 340)
                        text: w.t?.title ?? ""
                        color: "white"
                        font.weight: Font.Medium
                    }
                }
                MouseArea {
                    id: wMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    drag.target: dragProxy
                    onPressed: { dragProxy.x = 0; dragProxy.y = 0; mc.dragging = w.t; }
                    onPositionChanged: m => {
                        if (!pressed) return;
                        const p = mapToItem(spaces, m.x, m.y);
                        const hit = spaces.childAt(p.x, p.y);
                        mc.dropWs = hit && hit.modelData !== undefined && typeof hit.modelData === "number" ? hit.modelData : -1;
                    }
                    drag.threshold: 6
                    onReleased: {
                        if (mc.dropWs > 100 && mc.dropWs !== mc.curWs) Shell.hypr(`MAC.split_add("${w.t.address}", ${mc.dropWs})`);
                        else if (mc.dropWs > 0 && mc.dropWs !== mc.curWs) Windows.moveTo(w.t, mc.dropWs);
                        else if (!drag.active) { Windows.focus(w.t); Shell.closeAll(); }
                        mc.dropWs = -1; mc.dragging = null;
                    }
                }
                Item { id: dragProxy }
                // close button
                Rectangle {
                    visible: w.hovered && !wMa.drag.active
                    x: -8; y: -8
                    width: 22; height: 22; radius: 11
                    color: closeMa.containsMouse ? "#ff5f57" : Qt.rgba(0.2, 0.2, 0.22, 0.9)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.3)
                    Sym { anchors.centerIn: parent; text: "close"; size: 14; color: "white" }
                    MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; onClicked: Windows.close(w.t) }
                }
            }
        }
    }
}
