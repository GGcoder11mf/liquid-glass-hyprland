import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// Control Center (macOS Tahoe): no pane behind it, every control is a piece of glass of its own floating over the desktop.
// 4 columns, 66 px controls, 12 px apart. What is on is solid white with a coloured symbol. What it holds: services/Controls.qml.
// "Edit Controls": drag to rearrange, − removes, the corner handle resizes, and the gallery beside it adds more.
Scope {
    id: top
    Popover {
        id: cc
        name: "control"
        anchorX: -1
        implicitWidth: 4 * cell + 3 * gapG
        readonly property int gapG: 12
        readonly property int cell: 66
        readonly property int step: cell + gapG
        readonly property bool editing: Shell.ccEdit
        function span(n: int): int { return n * cell + (n - 1) * gapG; }
        property bool outputs: false
        property string hint: ""                 // what the round control under the pointer is
        onShownChanged: if (!shown) { outputs = false; hint = ""; cancel(); Shell.ccEdit = false; }
        onEditingChanged: { outputs = false; hint = ""; if (!editing) cancel(); }

        // ── dragging: one control follows the pointer, the others make room where it would land ──
        property string held: ""
        property var heldItem: null
        property var others: []
        property var draft: null
        property real heldX: 0
        property real heldY: 0
        property real grabX: 0
        property real grabY: 0
        property bool away: false                // let go here and it is gone
        readonly property var layout: Controls.pack(draft ?? Controls.list)
        function begin(id: string, x: real, y: real, gx: real, gy: real): void {
            heldItem = Controls.list.find(i => i.id === id) ?? Controls.make(id, "");
            others = Controls.list.filter(i => i.id !== id);
            grabX = gx; grabY = gy; heldX = x - gx; heldY = y - gy;
            held = id; drag(x, y);
        }
        function drag(x: real, y: real): void {
            if (!held) return;
            heldX = x - grabX; heldY = y - grabY;
            const w = span(heldItem.w), h = span(heldItem.h), H = layout.rows * step;
            away = heldX + w < -10 || heldX > implicitWidth + 10 || heldY + h < -10 || heldY > H + 60;
            if (away) { draft = others; return; }
            let best = null, near = 1e9;
            for (let i = 0; i <= others.length; i++) {
                const l = others.slice(); l.splice(i, 0, heldItem);
                const p = Controls.pack(l), a = p.at[held];
                if (p.rows > Controls.maxRows) continue;
                // where it already is wins a tie, so nothing flickers between two equal places
                const d = Math.hypot(a.c * step - heldX, a.r * step - heldY) - (draft && l.map(k => k.id).join() === draft.map(k => k.id).join() ? 8 : 0);
                if (d < near) { near = d; best = l; }
            }
            draft = best ?? others;
        }
        function drop(): void {
            if (!held) return;
            const l = draft;
            held = ""; away = false;
            if (l && l.length) Controls.save(l);
            draft = null;
        }
        function cancel(): void { held = ""; draft = null; away = false; }

        component Badge: Rectangle {
            property bool on: false
            width: 22; height: 22; radius: 11
            color: Theme.dark ? "#e6e6eb" : "#ffffff"
            border.width: 0.5; border.color: Qt.rgba(0, 0, 0, 0.18)
            scale: on ? 1 : 0; visible: scale > 0
            Behavior on scale { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 240; easing.type: Easing.OutBack } }
        }
        component Disc: Hover { property string icon; property int sz: 24; width: 34; height: 34; radius: 17; Sym { anchors.centerIn: parent; text: parent.icon; size: parent.sz; fill: 1 } }
        component Art: ClippingRectangle {
            radius: 9; color: Theme.fill
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(128, 128); asynchronous: true; visible: status === Image.Ready }
            Sym { anchors.centerIn: parent; visible: Media.art === ""; text: "music_note"; size: 21; fill: 1; color: Theme.text2 }
        }

        component Tile: GlassPiece {
            id: tl
            required property string cid
            readonly property bool held: cc.held === cid
            readonly property var place: cc.layout.at[cid] ?? ({ c: 0, r: 0, w: cc.heldItem?.w ?? 1, h: cc.heldItem?.h ?? 1 })
            readonly property bool plain: cid !== "media" && cid !== "sound"
            readonly property bool wide: place.w > 1
            readonly property bool isOn: plain && Controls.lit(cid)
            property bool ready: false
            Component.onCompleted: Qt.callLater(() => ready = true)
            readonly property bool moves: ready && cc.editing && !held && !Prefs.reduceMotion
            host: cc
            capsule: plain; radius: 28
            lit: isOn && !wide
            pressed: held || (plain && !cc.editing && ma.pressed)
            opacity: held && cc.away ? 0.45 : 1
            Behavior on opacity { NumberAnimation { duration: 140 } }
            x: held ? cc.heldX : place.c * cc.step
            y: held ? cc.heldY : place.r * cc.step + (place.r > grid.soundRow ? grid.extra : 0)
            width: cc.span(place.w)
            height: cc.span(place.h) + (cid === "sound" ? grid.extra : 0)
            Behavior on x { enabled: tl.moves; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: tl.moves; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on width { enabled: tl.moves; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: tl.moves; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            // ── an ordinary one: a symbol, and beside it words when there is room ──
            Item {
                visible: tl.plain
                anchors.fill: parent
                clip: tl.wide && tl.width < cc.span(2) - 1
                Rectangle {
                    id: disc
                    x: tl.wide ? 14 : (tl.width - width) / 2
                    Behavior on x { enabled: tl.moves; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: 19
                    color: !tl.wide ? "transparent" : tl.isOn ? "white" : Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.10)
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Sym { anchors.centerIn: parent; text: tl.plain ? Controls.icon(tl.cid) : ""; size: tl.wide ? 21 : 27; fill: 1; color: tl.isOn ? Theme.accent : Theme.text }
                }
                Column {
                    x: 61; width: cc.span(2) - 75; anchors.verticalCenter: parent.verticalCenter
                    opacity: tl.wide ? 1 : 0; visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    Txt {
                        width: parent.width; text: tl.plain ? Controls.title(tl.cid) : ""; font.weight: Font.DemiBold; font.pixelSize: 13
                        wrapMode: tl.plain && Controls.sub(tl.cid) === "" ? Text.WordWrap : Text.NoWrap; maximumLineCount: 2; lineHeight: 0.95
                    }
                    Txt { width: parent.width; visible: text !== ""; text: tl.plain ? Controls.sub(tl.cid) : ""; color: Theme.text2; font.pixelSize: 12 }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    enabled: !cc.editing
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    readonly property string label: tl.plain ? Controls.hint(tl.cid) : ""
                    onEntered: if (!tl.wide) cc.hint = label
                    onExited: cc.hint = ""
                    onLabelChanged: if (containsMouse && !tl.wide) cc.hint = label
                    onClicked: m => m.button === Qt.RightButton || tl.wide && m.x > 58 ? Controls.details(tl.cid) : Controls.act(tl.cid)
                }
            }

            // ── Now Playing: 2×2, or a strip ──
            Loader {
                active: tl.cid === "media"
                anchors.fill: parent; enabled: !cc.editing
                sourceComponent: tl.place.h > 1 ? square : strip
                Component {
                    id: square
                    Item {
                        Art { x: 14; y: 14; width: 44; height: 44 }
                        Txt { x: 14; y: 65; width: parent.width - 28; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: 13 }
                        Txt { x: 14; y: 82; width: parent.width - 28; text: Media.artist; color: Theme.text2; font.pixelSize: 12 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 103; spacing: 7
                            Disc { icon: "fast_rewind"; onClicked: Media.prev() }
                            Disc { icon: Media.playing ? "pause" : "play_arrow"; sz: 31; onClicked: Media.toggle() }
                            Disc { icon: "fast_forward"; onClicked: Media.next() }
                        }
                    }
                }
                Component {
                    id: strip
                    Item {
                        Art { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42 }
                        Column {
                            x: 65; width: parent.width - 65 - 126; anchors.verticalCenter: parent.verticalCenter
                            Txt { width: parent.width; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: 13 }
                            Txt { width: parent.width; visible: text !== ""; text: Media.artist; color: Theme.text2; font.pixelSize: 12 }
                        }
                        Row {
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } spacing: 3
                            Disc { icon: "fast_rewind"; onClicked: Media.prev() }
                            Disc { icon: Media.playing ? "pause" : "play_arrow"; sz: 30; onClicked: Media.toggle() }
                            Disc { icon: "fast_forward"; onClicked: Media.next() }
                        }
                    }
                }
            }

            // ── Sound: 4×1 with the outputs, or only the slider ──
            Loader {
                active: tl.cid === "sound"
                anchors.fill: parent; enabled: !cc.editing
                sourceComponent: Item {
                    readonly property bool full: tl.place.w > 2
                    Txt { x: 17; y: 11; visible: parent.full; text: "Sound"; font.weight: Font.DemiBold; font.pixelSize: 13 }
                    Slider {
                        x: 14; y: parent.full ? 31 : 19; width: parent.width - 28 - (parent.full ? 38 : 0)
                        icon: parent.full ? "volume_mute" : Audio.icon; iconMax: parent.full ? "volume_up" : ""
                        value: Audio.muted ? 0 : Audio.volume
                        onMoved: v => Audio.setVolume(v)
                    }
                    Hover {
                        visible: parent.full
                        x: parent.width - 42; y: 31; width: 28; height: 28; radius: 14
                        color: hovered ? Theme.fillHover : Theme.fill
                        Sym { anchors.centerIn: parent; text: Bt.connected.length ? "headphones" : "speaker"; size: 17; fill: 1 }
                        onClicked: cc.outputs = !cc.outputs
                    }
                    Item {
                        x: 8; y: cc.cell + 4; width: parent.width - 16; height: Math.max(0, parent.height - y - 6)
                        clip: true
                        Column {
                            id: outs
                            width: parent.width
                            onHeightChanged: grid.outsH = height
                            Component.onCompleted: grid.outsH = height
                            opacity: cc.outputs ? 1 : 0; visible: opacity > 0 || cc.outputs
                            Behavior on opacity { NumberAnimation { duration: Theme.med } }
                            Repeater {
                                model: Audio.sinks
                                Row2 {
                                    required property var modelData
                                    icon: (modelData.name ?? "").startsWith("bluez") ? "headphones" : (modelData.description ?? "").includes("HDMI") ? "tv" : "speaker"
                                    active: modelData === Audio.sink
                                    title: Audio.nice(modelData)
                                    onClicked: Audio.setSink(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // ── editing ──
            MouseArea {
                visible: cc.editing || tl.held
                anchors.fill: parent; z: 5
                cursorShape: tl.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                property real px: 0
                property real py: 0
                onPressed: m => { px = m.x; py = m.y; }
                onPositionChanged: m => {
                    if (!pressed) return;
                    const p = mapToItem(grid, m.x, m.y);
                    if (tl.held) cc.drag(p.x, p.y);
                    else if (Math.hypot(m.x - px, m.y - py) > 5) cc.begin(tl.cid, p.x, p.y, px, py);
                }
                onReleased: if (tl.held) cc.drop()
                onCanceled: if (tl.held) cc.cancel()
            }
            Badge {
                x: tl.plain ? -3 : -6; y: tl.plain ? -3 : -6; z: 6
                on: cc.editing && !tl.held && Controls.list.length > 1
                Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: "#1d1d1f" }
                MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: Controls.remove(tl.cid) }
            }
            Item {
                id: grip
                readonly property var sizes: Controls.defs[tl.cid].s
                readonly property real rad: tl.corner
                anchors { right: parent.right; bottom: parent.bottom } width: tl.wide ? 30 : 24; height: width; z: 6
                visible: opacity > 0; opacity: cc.editing && !tl.held && sizes.length > 1 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                // a thick stroke along the corner
                Shape {
                    x: grip.width - grip.rad; y: grip.height - grip.rad; width: grip.rad; height: grip.rad
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 4.5; strokeColor: gm.pressed ? Theme.accent : Theme.dark ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0, 0, 0, 0.42); fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: 0; centerY: 0; radiusX: grip.rad - 2; radiusY: grip.rad - 2; startAngle: 24; sweepAngle: 42 }
                    }
                }
                MouseArea {
                    id: gm
                    anchors.fill: parent; cursorShape: Qt.SizeFDiagCursor; preventStealing: true
                    property bool moved: false
                    onPressed: moved = false
                    onPositionChanged: m => {
                        if (!pressed) return;
                        const p = mapToItem(tl, m.x, m.y), w = (p.x + cc.gapG) / cc.step, h = (p.y + cc.gapG) / cc.step;
                        const s = grip.sizes.slice().sort((a, b) => Math.hypot(a[0] - w, a[2] - h) - Math.hypot(b[0] - w, b[2] - h))[0];
                        if (s !== tl.place.w + "x" + tl.place.h) { moved = true; Controls.resize(tl.cid, s); }
                    }
                    onReleased: if (!moved) Controls.nextSize(tl.cid)
                }
            }
        }

        Item {
            width: cc.implicitWidth
            height: edit.y + edit.height

            Item {
                id: grid
                property real outsH: 0
                readonly property int soundRow: cc.layout.at.sound?.r ?? 99
                property real extra: cc.outputs ? outsH + 14 : 0
                Behavior on extra { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 240; easing.type: Easing.OutCubic } }
                width: parent.width
                height: cc.layout.rows * cc.step - cc.gapG + extra
                Behavior on height { enabled: cc.editing && !Prefs.reduceMotion; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                // where the one in hand will land
                Rectangle {
                    readonly property var a: cc.held && !cc.away ? cc.layout.at[cc.held] : null
                    visible: a !== null && a !== undefined
                    x: (a?.c ?? 0) * cc.step; y: (a?.r ?? 0) * cc.step; width: cc.span(a?.w ?? 1); height: cc.span(a?.h ?? 1)
                    radius: cc.held === "media" || cc.held === "sound" ? 28 : height / 2
                    color: Qt.rgba(1, 1, 1, 0.10); border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.35)
                }
                Repeater {
                    model: Object.keys(Controls.defs)
                    Loader {
                        id: ld
                        required property string modelData
                        active: cc.layout.at[modelData] !== undefined || cc.held === modelData
                        z: cc.held === modelData ? 10 : 0
                        sourceComponent: Tile { cid: ld.modelData }
                    }
                }
            }

            // names the control under the pointer; otherwise the way to change them
            GlassPiece {
                id: edit
                host: cc; capsule: true
                anchors.horizontalCenter: parent.horizontalCenter
                y: grid.height + 16; height: 26
                width: Math.max(90, etx.implicitWidth + 26)
                Behavior on width { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 200; easing.type: Easing.OutCubic } }
                pressed: ema.pressed
                lit: cc.editing
                Txt { id: etx; anchors.centerIn: parent; text: cc.editing ? "Done" : cc.hint || "Edit Controls"; font.pixelSize: 12; font.weight: cc.editing ? Font.DemiBold : Font.Medium; color: edit.ink }
                MouseArea { id: ema; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Shell.ccEdit = !Shell.ccEdit }
            }
        }
    }

    // ── the gallery ──
    GlassHost {
        id: gal
        name: "controls"; uid: 44
        radius: Theme.radiusPanel
        keys: WlrKeyboardFocus.OnDemand
        origin: 1
        shown: cc.shown && Shell.ccEdit
        want: Qt.rect(cc.want.x - 18 - 560, cc.want.y, 560, 566)
        property int group: -1
        property string find: ""
        property string note: ""
        onShownChanged: { note = ""; if (shown) { q.text = ""; group = -1; } }
        readonly property var ids: Object.keys(Controls.defs).filter(k => {
            const d = Controls.defs[k], s = find.trim().toLowerCase();
            return s ? (d.name + " " + Controls.groups[d.g]).toLowerCase().includes(s) : group < 0 || d.g === group;
        })
        Timer { id: noteOff; interval: 2600; onTriggered: gal.note = "" }

        Item {
            anchors.fill: parent
            Keys.onEscapePressed: Shell.ccEdit = false
            Rectangle {
                x: 14; y: 14; width: 144; height: 30; radius: 15; color: Theme.fill
                Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 16; color: Theme.text2 }
                TextInput {
                    id: q
                    anchors { fill: parent; leftMargin: 31; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.font; font.pixelSize: 13; color: Theme.text; clip: true; selectByMouse: true
                    onTextChanged: gal.find = text
                    Keys.onEscapePressed: { if (text) text = ""; else Shell.ccEdit = false; }
                    Txt { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: q.text === ""; text: "Search"; color: Theme.text2 }
                }
            }
            Column {
                x: 14; y: 54; width: 144; spacing: 2
                Repeater {
                    model: ["All Controls"].concat(Controls.groups)
                    Rectangle {
                        id: gr
                        required property string modelData
                        required property int index
                        readonly property bool on: gal.find === "" && gal.group === index - 1
                        width: 144; height: 30; radius: 9
                        color: on ? Theme.accent : gm2.containsMouse ? Theme.fill : "transparent"
                        Sym { x: 9; anchors.verticalCenter: parent.verticalCenter; size: 17; fill: 1; color: gr.on ? Theme.accentInk : Theme.text
                            text: ["tune", "wifi", "volume_up", "contrast", "bedtime", "screenshot_region", "grid_view", "apps"][gr.index] }
                        Txt { x: 33; width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; text: gr.modelData; color: gr.on ? Theme.accentInk : Theme.text }
                        MouseArea { id: gm2; anchors.fill: parent; hoverEnabled: true; onClicked: { q.text = ""; gal.group = gr.index - 1; gv.contentY = 0; } }
                    }
                }
            }
            Rectangle { x: 170; y: 14; width: 1; height: parent.height - 28; color: Theme.separator }
            GridView {
                id: gv
                x: 178; y: 8; width: 376; height: parent.height - 62
                clip: true; boundsBehavior: Flickable.StopAtBounds
                topMargin: 6; bottomMargin: 6
                cellWidth: 94; cellHeight: 102
                interactive: false                       // the mouse drags controls, the wheel scrolls
                model: gal.ids
                Behavior on contentY { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                MouseArea { parent: gv; z: -1; anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: w => gv.scroll(w.angleDelta.y) }
                property real goal: 0
                function scroll(d) { goal = Math.max(-6, Math.min(Math.max(-6, contentHeight + 6 - height), contentY - d * 0.9)); contentY = goal; }
                delegate: Item {
                    id: g
                    required property string modelData
                    readonly property bool has: Controls.has(modelData)
                    width: 94; height: 102
                    Rectangle {
                        id: face
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6; width: 60; height: 60; radius: 30
                        color: gma.containsMouse && !g.has ? Theme.fillHover : Theme.fill
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, Theme.dark ? 0.16 : 0.5)
                        opacity: g.has ? 0.5 : 1
                        scale: gma.pressed ? 0.94 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Sym { anchors.centerIn: parent; text: Controls.defs[g.modelData].icon; size: 26; fill: 1 }
                    }
                    Badge {
                        x: face.x + 42; y: face.y - 3; on: true; color: g.has ? Theme.accent : Theme.green
                        Sym { anchors.centerIn: parent; text: g.has ? "check" : "add"; size: 15; weight: 700; color: "white" }
                    }
                    Txt { y: 71; width: parent.width - 4; x: 2; horizontalAlignment: Text.AlignHCenter; text: Controls.defs[g.modelData].name; font.pixelSize: 11; color: g.has ? Theme.text2 : Theme.text; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                    MouseArea {
                        id: gma
                        anchors.fill: parent; hoverEnabled: true; preventStealing: true
                        cursorShape: cc.held === g.modelData ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        property real px: 0
                        property real py: 0
                        property bool took: false
                        onPressed: m => { px = m.x; py = m.y; took = false; }
                        onPositionChanged: m => {
                            if (!pressed || g.has && !took) return;
                            const p = mapToItem(null, m.x, m.y), x = p.x - cc.want.x, y = p.y - cc.want.y;
                            if (took) cc.drag(x, y);
                            else if (Math.hypot(m.x - px, m.y - py) > 6) {
                                took = true;
                                const i = Controls.make(g.modelData, "");
                                cc.begin(g.modelData, x, y, cc.span(i.w) / 2, cc.span(i.h) / 2);
                            }
                        }
                        onReleased: {
                            if (took) { cc.drop(); return; }
                            if (g.has) Controls.remove(g.modelData);
                            else if (!Controls.add(g.modelData)) { gal.note = "No room left: remove a control first"; noteOff.restart(); }
                        }
                        onCanceled: if (took) cc.cancel()
                        onWheel: w => gv.scroll(w.angleDelta.y)
                    }
                }
            }
            Txt { visible: gal.ids.length === 0; x: 178; width: 376; y: 220; horizontalAlignment: Text.AlignHCenter; text: "No Controls Found"; color: Theme.text2 }
            Rectangle { x: 178; y: parent.height - 50; width: 368; height: 1; color: Theme.separator }
            Txt { x: 184; y: parent.height - 34; width: 218; text: gal.note || "Click or drag to add"; color: gal.note ? Theme.orange : Theme.text2; font.pixelSize: 12 }
            Hover {
                anchors.right: parent.right; anchors.rightMargin: 14; y: parent.height - 39
                width: rt.implicitWidth + 26; height: 27; radius: 13.5
                enabled: Prefs.ccItems.length > 0; opacity: enabled ? 1 : 0.4
                color: hovered ? Theme.fillHover : Theme.fill
                Txt { id: rt; anchors.centerIn: parent; text: "Usual Controls"; font.pixelSize: 12; font.weight: Font.Medium }
                onClicked: Prefs.ccItems = []
            }
        }
    }
}
