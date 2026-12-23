import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Emoji & Symbols (⌃⌘Space, or the Edit menu). Opens beside the text cursor; what is picked goes right into the field.
// ↑↓←→ and ↩ pick, ⇧ keeps it open for more, hold or right-click an emoji for its skin tones, ⎋ closes.
GlassHost {
    id: win
    name: "emoji"; uid: 46
    radius: 20
    readonly property bool open: Shell.overlay === "emoji"
    readonly property int cols: 9
    readonly property int cell: 38
    property string query: ""
    property int row: -1
    property int col: 0
    property var picking: null                       // the emoji whose skin tones are offered
    shown: open && placed
    property bool placed: false
    property bool used: false                        // the list is built the first time, then kept
    onOpenChanged: {
        if (open) { used = true; Emoji.need(); search.text = ""; row = -1; col = 0; picking = null; list.contentY = 0; Typer.askCaret(); }
        else placed = false;
    }
    readonly property size box_: Qt.size(cols * cell + 20, 408)
    Connections {
        target: Typer
        function onCaretKnown(): void {
            if (!win.open || win.placed) return;
            const c = Typer.caret, W = win.screen?.width ?? 1920, H = win.screen?.height ?? 1080, w = win.box_.width, h = win.box_.height;
            if (c.height > 0) {
                const x = Math.max(10, Math.min(W - w - 10, c.x - 24)), below = c.y + c.height + 8 + h < H - 10;
                win.up = !below; win.origin = Math.max(0, Math.min(1, (c.x - x) / w));
                win.want = Qt.rect(Math.round(x), Math.round(below ? c.y + c.height + 8 : Math.max(Theme.barHeight + 6, c.y - 8 - h)), w, h);
            } else { win.up = false; win.origin = 0.5; win.want = Qt.rect(Math.round((W - w) / 2), Math.round(H * 0.24), w, h); }
            win.placed = true;
        }
    }

    // rows: { head } or { items: [[text, name, …]], group }
    readonly property var rows: {
        if (!used || !Emoji.data) return [];
        const out = [], add = (head, group, l) => { if (!l.length) return; out.push({ head: head, group: group }); for (let i = 0; i < l.length; i += cols) out.push({ items: l.slice(i, i + cols), group: group }); };
        if (query.trim()) { add("Results", 0, Emoji.search(query, 270)); return out; }
        add("Recently Used", 0, Prefs.emojiRecent.slice(0, cols).map(s => [s, "", -1, "", 0]));
        for (let g = 0; g < Emoji.names.length; g++) add(Emoji.names[g], g + 1, Emoji.data.emoji.filter(e => e[2] === g));
        for (const s of Emoji.data.symbols) add(s.group, 10, s.list.map(x => [x[0], x[1], -1, "", 0]));
        return out;
    }
    readonly property var chosen: rows[row]?.items?.[col] ?? null
    function pick(e: var, tone: var, stay: bool): void {
        if (!e) return;
        if (tone !== undefined) Prefs.emojiTone = tone;
        const s = Emoji.toned(e, Prefs.emojiTone);
        picking = null;
        Emoji.use(s);
        if (stay) more += s;
        else { const t = more + s; more = ""; Shell.closeAll(); Typer.insert(t); }
    }
    property string more: ""                         // picked with ⇧, typed when it closes
    function move(dx: int, dy: int): void {
        let r = row, c = col;
        const real = i => rows[i]?.items;
        if (r < 0) { r = rows.findIndex(x => x.items); c = 0; }
        else if (dx) { c += dx; if (c < 0 || c >= real(r).length) { const s = r; r += dx; while (rows[r] && !real(r)) r += dx; if (!rows[r]) { r = s; c = Math.max(0, Math.min(real(s).length - 1, c)); } else c = dx > 0 ? 0 : real(r).length - 1; } }
        else { const s = r; r += dy; while (rows[r] && !real(r)) r += dy; if (!rows[r]) r = s; c = Math.min(c, real(r).length - 1); }
        if (r < 0) return;
        row = r; col = c;
        list.positionViewAtIndex(r, ListView.Contain);
    }
    onQueryChanged: { row = rows.length > 1 && query.trim() ? 1 : -1; col = 0; list.contentY = 0; picking = null; }

    // search
    Rectangle {
        id: field
        x: 12; y: 12; width: parent.width - 24; height: 30; radius: 15
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
        Sym { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 17; color: Theme.text2 }
        TextInput {
            id: search
            x: 34; width: parent.width - 46; anchors.verticalCenter: parent.verticalCenter
            focus: true; clip: true
            font.family: Theme.font; font.pixelSize: Theme.textMd; color: Theme.text
            selectionColor: Qt.alpha(Theme.accent, 0.5); selectedTextColor: Theme.text
            onTextChanged: win.query = text
            Txt { anchors.fill: parent; visible: search.text === ""; text: win.more ? win.more : "Search emoji and symbols"; color: win.more ? Theme.text : Theme.text3 }
            Keys.onPressed: e => {
                const m = { [Qt.Key_Down]: [0, 1], [Qt.Key_Up]: [0, -1], [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Tab]: [1, 0], [Qt.Key_Backtab]: [-1, 0] }[e.key];
                if (e.key === Qt.Key_Escape) { if (win.picking) win.picking = null; else if (search.text) search.text = ""; else { const t = win.more; win.more = ""; Shell.closeAll(); Typer.insert(t); } }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.pick(win.chosen, undefined, (e.modifiers & Qt.ShiftModifier) !== 0);
                else if (m && !((e.key === Qt.Key_Left || e.key === Qt.Key_Right) && search.text && win.row < 0)) win.move(m[0], m[1]);
                else return;
                e.accepted = true;
            }
        }
    }

    ListView {
        id: list
        x: 10; y: 50; width: win.cols * win.cell; height: parent.height - 50 - 46
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: win.rows
        cacheBuffer: 200
        reuseItems: true
        readonly property int group: { const i = indexAt(4, contentY + 40); return win.rows[i]?.group ?? 0; }
        onContentYChanged: win.picking = null
        delegate: Item {
            id: line
            required property var modelData
            required property int index
            width: list.width; height: modelData.head ? 26 : win.cell
            Txt { visible: !!line.modelData.head; x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; text: line.modelData.head ?? ""; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold; color: Theme.text2 }
            Repeater {
                model: line.modelData.items ?? []
                Item {
                    id: one
                    required property var modelData
                    required property int index
                    readonly property bool on: win.row === line.index && win.col === index
                    x: index * win.cell; width: win.cell; height: win.cell
                    Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 9; color: one.on ? Theme.accent : "transparent"; opacity: one.on ? 0.9 : 0 }
                    Text {
                        anchors.centerIn: parent
                        readonly property bool pic: one.modelData[2] >= 0 || /\p{Extended_Pictographic}/u.test(one.modelData[0]) && one.modelData[1] === ""
                        text: Emoji.toned(one.modelData, Prefs.emojiTone)
                        font.family: pic ? "Noto Color Emoji" : Theme.font; font.pixelSize: pic ? 24 : 21
                        color: one.on ? Theme.accentInk : Theme.text
                        scale: em.pressed ? 0.86 : one.on ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 140; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: em
                        anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPositionChanged: { win.row = line.index; win.col = one.index; }
                        function tones() { const p = one.mapToItem(list, 0, 0); win.toneAt = Qt.point(list.x + p.x, list.y + p.y); win.picking = one.modelData; }
                        onPressAndHold: if (one.modelData[4]) tones()
                        onClicked: m => { if (m.button === Qt.RightButton) { if (one.modelData[4]) tones(); } else if (!win.picking) win.pick(one.modelData, undefined, (m.modifiers & Qt.ShiftModifier) !== 0); }
                    }
                }
            }
        }
        Txt { anchors.centerIn: parent; visible: win.query.trim() !== "" && win.rows.length === 0; text: "Nothing found"; color: Theme.text2 }
    }
    property point toneAt

    // skin tones
    Rectangle {
        id: tones
        readonly property bool on: win.picking !== null
        property var e: null
        Connections { target: win; function onPickingChanged(): void { if (win.picking) tones.e = win.picking; } }
        width: 6 * 36 + 8; height: 42; radius: 21
        x: Math.max(8, Math.min(parent.width - width - 8, win.toneAt.x + win.cell / 2 - width / 2)); y: win.toneAt.y - (win.toneAt.y > 100 ? 44 : -40)
        color: Theme.dark ? Qt.rgba(0.2, 0.2, 0.22, 0.97) : Qt.rgba(1, 1, 1, 0.97); border.width: 1; border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.1)
        transformOrigin: win.toneAt.y > 100 ? Item.Bottom : Item.Top
        visible: scale > 0.02; scale: on ? 1 : 0
        Behavior on scale { NumberAnimation { duration: Prefs.reduceMotion ? 0 : tones.on ? 220 : 120; easing.type: tones.on ? Easing.OutBack : Easing.InCubic } }
        Row {
            x: 4; y: 3
            Repeater {
                model: Emoji.tones
                Item {
                    required property string modelData
                    width: 36; height: 36
                    Rectangle { anchors.fill: parent; radius: 18; color: Theme.fill; visible: tm.containsMouse }
                    Text { anchors.centerIn: parent; text: tones.e ? Emoji.toned(tones.e, parent.modelData) : ""; font.family: "Noto Color Emoji"; font.pixelSize: 23 }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: win.pick(tones.e, parent.modelData, false) }
                }
            }
        }
    }

    // groups
    Item {
        id: bar
        x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; width: parent.width - 20; height: 32
        readonly property var tabs: (Prefs.emojiRecent.length ? [{ i: "schedule", g: 0 }] : []).concat(Emoji.icons.map((n, i) => ({ i: n, g: i + 1 })), [{ i: "omega", g: 10 }])
        readonly property real w: width / Math.max(1, tabs.length)
        readonly property int at: win.query.trim() ? -1 : Math.max(0, tabs.findIndex(t => t.g === list.group))
        property real lx: Math.max(0, at) * w
        Behavior on lx { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 280; easing.type: Easing.OutCubic } }
        ControlGlass { visible: bar.at >= 0; knobR_: Qt.rect(bar.lx + (bar.w - 32) / 2, 2, 32, 28); radius: 14; color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.8); shadow: 0.1 }
        Repeater {
            model: bar.tabs
            Item {
                required property var modelData
                required property int index
                x: index * bar.w; width: bar.w; height: bar.height
                Sym { anchors.centerIn: parent; visible: parent.modelData.g !== 10; text: parent.modelData.i; size: 19; fill: bar.at === parent.index ? 1 : 0; color: bar.at === parent.index ? Theme.accent : Theme.text2 }
                Txt { anchors.centerIn: parent; visible: parent.modelData.g === 10; text: "Ω"; font.pixelSize: 17; font.weight: Font.Medium; color: bar.at === parent.index ? Theme.accent : Theme.text2 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { search.text = ""; const g = parent.modelData.g; list.positionViewAtIndex(win.rows.findIndex(r => r.group === g), ListView.Beginning); } }
            }
        }
    }
}
