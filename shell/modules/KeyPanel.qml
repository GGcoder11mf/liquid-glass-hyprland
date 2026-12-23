import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets

// The on-screen keyboard. Its keys are real ones (rice-keys is a keyboard for the desktop, with the layout of the one on the table),
// so they work in every window and in every shortcut. Shift, Ctrl, Alt and Win stay down for the next key; twice: until pressed again.
Scope {
    id: root
    readonly property bool on: Prefs.keyPanel && !Shell.locked
    property bool again: false                                      // stepping in front of a panel that has just opened
    property bool used: false
    onOnChanged: if (on) used = true
    Component.onCompleted: used = on
    Connections {
        target: Shell
        function onOverlayChanged(): void { if (root.on && Shell.overlay !== "" && Shell.overlay !== "mission") { root.again = true; back.restart(); } }
    }
    Timer { id: back; interval: 240; onTriggered: root.again = false }
    LazyLoader {
        active: root.used
        GlassHost {
            id: host
            name: "keys"; uid: 50; keys: WlrKeyboardFocus.None; radius: 24; origin: 0.5; up: true; scales: true
            inMs: grip.active || size.pressed ? 1 : 280; outMs: 180
            readonly property real u: size.pressed ? size.live : Math.max(34, Math.min(76, Prefs.keyPanelSize))             // one key
            readonly property int gap: Math.round(u * 0.1)
            readonly property real wantW: 15 * u + 2 * 12
            readonly property real wantH: 5 * u + 34 + 10
            property point pos: Qt.point(-1, -1)                    // while it is dragged
            readonly property real px: pos.x >= 0 ? pos.x : Prefs.keyPanelX >= 0 ? Prefs.keyPanelX * (scrW - wantW) : (scrW - wantW) / 2
            readonly property real py: pos.x >= 0 ? pos.y : Prefs.keyPanelY >= 0 ? Prefs.keyPanelY * (scr - wantH) : scr - wantH - 110
            readonly property real scr: screen ? screen.height : 1080
            readonly property real scrW: screen ? screen.width : 1920         // its own width comes only once it is shown
            want: Qt.rect(Math.round(Math.max(8, Math.min(px, scrW - wantW - 8))), Math.round(Math.max(34, Math.min(py, scr - wantH - 8))), Math.round(wantW), Math.round(wantH))
            Binding { target: Shell; property: "keysTop"; value: root.on && host.want.y > host.scr * 0.35 ? host.want.y : 99999 }
            shown: root.on && !root.again && Shell.overlay !== "mission"
            onShownChanged: if (!shown) { mods = ({}); proc.write("r\n"); }

            property var chars: ({})
            property var layouts: []
            property int layout: 0
            property var mods: ({})                                 // code: 1 for the next key, 2 until pressed again
            property bool caps: false
            readonly property bool shift: (mods[42] ?? 0) > 0
            readonly property bool altgr: (mods[100] ?? 0) > 0
            readonly property bool plain: !mods[29] && !mods[56] && !mods[125]
            readonly property bool third: Object.keys(chars).some(c => c < 54 && chars[c][2] && chars[c][2] !== chars[c][0])
            function face(c: int): string {
                const k = chars[c]; if (!k) return "";
                const letter = k[0].toLowerCase() !== k[0].toUpperCase(), up = letter ? shift !== caps : shift;
                return k[(altgr ? 2 : 0) + (up ? 1 : 0)] || (altgr ? "" : k[0]);
            }
            function modify(c: int): void { const m = Object.assign({}, mods), v = m[c] ?? 0; if (v === 2) delete m[c]; else m[c] = v + 1; mods = m; }
            function held(): var { return Object.keys(mods).map(Number); }
            property var down: []                                   // what is held now
            function press(c: int): void {
                const h = held(), l = h.map(m => "d " + m);
                l.push("d " + c);
                if (c === 58) caps = !caps;
                // a shortcut is over at once: the mouse button that is still down must not become a shortcut with it
                if (!plain) { l.push("u " + c, ...h.reverse().map(m => "u " + m)); down = []; } else down = [c, ...h.reverse()];
                proc.write(l.join("\n") + "\n");
                const keep = {}; for (const m in mods) if (mods[m] === 2) keep[m] = 2;
                if (c !== 58) mods = keep;
            }
            function release(): void { if (down.length) proc.write(down.map(c => "u " + c).join("\n") + "\n"); down = []; }

            Process {
                id: proc
                property int tries: 0
                command: [Quickshell.env("RICE_KEYS") || Quickshell.env("HOME") + "/.local/bin/rice-keys"]
                running: root.on; stdinEnabled: true
                stdout: SplitParser { onRead: l => { try { const j = JSON.parse(l); host.chars = j.keys; host.layouts = j.layouts; proc.tries = 0; } catch (e) { console.warn("rice-keys: " + e); } } }
                onExited: { host.chars = {}; host.layout = 0; host.caps = false; if (root.on && tries++ < 3) retry.start(); }
            }
            Timer { id: retry; interval: 800; onTriggered: proc.running = root.on }

            // ── the strip above the keys: close, move, size ──
            component Knob: Item {
                id: kn
                property string icon; property string tip; signal hit
                width: 28; height: 28
                Rectangle { anchors.fill: parent; radius: 14; color: Theme.text; opacity: km.pressed ? 0.2 : km.containsMouse ? 0.1 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                Sym { anchors.centerIn: parent; text: kn.icon; size: 17; color: Theme.text2 }
                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onClicked: kn.hit() }
            }
            Item {
                id: bar
                x: 12; y: 3; width: parent.width - 24; height: 30
                Rectangle { anchors.centerIn: parent; width: 44; height: 5; radius: 2.5; color: Theme.text; opacity: grip.active ? 0.5 : gh.hovered ? 0.36 : 0.22; Behavior on opacity { NumberAnimation { duration: 140 } } }
                HoverHandler { id: gh; cursorShape: grip.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
                DragHandler {
                    id: grip
                    target: null; dragThreshold: 2
                    property point from
                    onActiveChanged: {
                        if (active) { from = Qt.point(host.want.x, host.want.y); host.pos = from; return; }
                        const r = host.want; Prefs.keyPanelX = r.x / Math.max(1, host.scrW - r.width); Prefs.keyPanelY = r.y / Math.max(1, host.scr - r.height); host.pos = Qt.point(-1, -1);
                    }
                    // the strip moves along with it: only the way on the screen counts
                    onCentroidChanged: if (active) host.pos = Qt.point(Math.max(8, from.x + centroid.scenePosition.x - centroid.scenePressPosition.x), Math.max(34, from.y + centroid.scenePosition.y - centroid.scenePressPosition.y))
                }
                Knob { icon: "close"; anchors.verticalCenter: parent.verticalCenter; onHit: Prefs.keyPanel = false }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Knob { visible: host.layouts.length > 1; icon: "language"; onHit: { host.layout = (host.layout + 1) % host.layouts.length; proc.write("g " + host.layout + "\n"); } }
                    Knob { icon: "mood"; onHit: Shell.toggleOverlay("emoji") }
                    Knob { icon: "remove"; onHit: Prefs.keyPanelSize = Math.max(34, host.u - 6) }
                    Knob { icon: "add"; onHit: Prefs.keyPanelSize = Math.min(76, host.u + 6) }
                }
            }

            // ── the keys: [code, width, word, symbol] ──
            component Key: Item {
                id: k
                property int code
                property real span: 1
                property string word: ""
                property string sym: ""
                property bool half: false
                readonly property bool mod: [42, 29, 56, 125, 100].includes(code)
                readonly property int state_: mod ? host.mods[code] ?? 0 : code === 58 && host.caps ? 2 : 0
                readonly property var c: host.chars[code] ?? null
                readonly property bool two: !word && !sym && c !== null && c[1] !== "" && c[0].toLowerCase() === c[0].toUpperCase()          // both signs are on it
                width: span * host.u; height: half ? host.u / 2 : host.u
                Rectangle {
                    id: cap
                    anchors { fill: parent; leftMargin: host.gap / 2; rightMargin: host.gap / 2; topMargin: k.half ? 1 : host.gap / 2; bottomMargin: k.half ? 1 : host.gap / 2 }
                    radius: Math.min(height / 2, host.u * 0.2)
                    readonly property bool hot: ma.pressed || k.state_ > 0
                    color: hot ? Theme.dark ? "#f2f2f7" : "#ffffff" : Theme.dark ? Qt.rgba(1, 1, 1, ma.containsMouse ? 0.24 : k.word || k.sym ? 0.10 : 0.16) : Qt.rgba(1, 1, 1, ma.containsMouse ? 0.85 : k.word || k.sym ? 0.36 : 0.58)
                    Behavior on color { ColorAnimation { duration: ma.pressed ? 0 : 160 } }
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, Theme.dark ? 0.12 : 0.5)
                    scale: ma.pressed ? 0.93 : 1
                    Behavior on scale { NumberAnimation { duration: ma.pressed ? 50 : 260; easing.type: Easing.OutBack } }
                    readonly property color ink: hot ? "#1d1d1f" : Theme.text
                    Txt { visible: !k.word && !k.sym && !k.two; anchors.centerIn: parent; text: host.face(k.code); color: cap.ink; font.pixelSize: host.u * 0.38 }
                    Column {
                        visible: k.two; anchors.centerIn: parent; spacing: -host.u * 0.04
                        Repeater { model: 2; Txt { required property int index; anchors.horizontalCenter: parent.horizontalCenter; text: k.c ? k.c[(host.altgr ? 2 : 0) + 1 - index] || k.c[1 - index] : ""; color: cap.ink; opacity: (index === 0) === host.shift ? 1 : 0.5; font.pixelSize: host.u * 0.28 } }
                    }
                    Txt { visible: k.word !== ""; anchors { left: parent.left; bottom: parent.bottom; leftMargin: host.u * 0.14; bottomMargin: host.u * 0.08 } text: k.word; color: cap.ink; font.pixelSize: Math.max(10, host.u * 0.22) }
                    Sym { visible: k.sym !== ""; anchors.centerIn: parent; text: k.sym; size: Math.min(host.u * 0.42, cap.height * 0.95); color: cap.ink }
                    Rectangle { visible: k.state_ > 0; width: host.u * 0.1; height: width; radius: width / 2; anchors { right: parent.right; top: parent.top; margins: host.u * 0.12 } color: k.state_ === 2 ? Theme.accent : "transparent"; border.width: 1.5; border.color: Theme.accent }
                }
                MouseArea {
                    id: ma
                    anchors.fill: parent; hoverEnabled: true
                    onPressed: if (k.mod) host.modify(k.code); else host.press(k.code)
                    onReleased: if (!k.mod) host.release()
                    onCanceled: if (!k.mod) host.release()
                }
            }
            Column {
                x: 12; y: 34
                Repeater {
                    model: [
                        [[1, 1, "esc"], [41], [2], [3], [4], [5], [6], [7], [8], [9], [10], [11], [12], [13], [14, 1, "", "backspace"]],
                        [[15, 1.5, "tab"], [16], [17], [18], [19], [20], [21], [22], [23], [24], [25], [26], [27], [43, 1.5]],
                        [[58, 1.75, "caps lock"], [30], [31], [32], [33], [34], [35], [36], [37], [38], [39], [40], [28, 2.25, "return"]],
                        [[42, 2.25, "shift"], [44], [45], [46], [47], [48], [49], [50], [51], [52], [53], [42, 1.75, "shift"], [111, 1, "del"]],
                        host.third ? [[29, 1.25, "ctrl"], [56, 1.25, "alt"], [125, 1.25, "win"], [57, 5.75], [100, 1.25, "alt gr"], [29, 1.25, "ctrl"]] : [[29, 1.25, "ctrl"], [56, 1.25, "alt"], [125, 1.5, "win"], [57, 5.5], [125, 1.25, "win"], [56, 1.25, "alt"]]
                    ]
                    Row {
                        id: r
                        required property var modelData
                        required property int index
                        Repeater { model: r.modelData; Key { required property var modelData; code: modelData[0]; span: modelData[1] ?? 1; word: modelData[2] ?? ""; sym: modelData[3] ?? "" } }
                        Key { visible: r.index === 4; code: 105; sym: "chevron_left" }
                        Column { visible: r.index === 4; Key { half: true; code: 103; sym: "expand_less" } Key { half: true; code: 108; sym: "expand_more" } }
                        Key { visible: r.index === 4; code: 106; sym: "chevron_right" }
                    }
                }
            }
            // the corner changes its size
            MouseArea {
                id: size
                property real live: 50
                property real u0; property real x0
                anchors { right: parent.right; bottom: parent.bottom } width: 18; height: 18; cursorShape: Qt.SizeFDiagCursor; preventStealing: true
                onPressed: m => { u0 = Prefs.keyPanelSize; live = u0; x0 = mapToItem(null, m.x, m.y).x; host.pos = Qt.point(host.want.x, host.want.y); }
                onPositionChanged: m => { if (pressed) live = Math.max(34, Math.min(76, u0 + (mapToItem(null, m.x, m.y).x - x0) / 15)); }
                onReleased: { const r = host.want; Prefs.keyPanelSize = Math.round(live); Prefs.keyPanelX = r.x / Math.max(1, host.scrW - r.width); Prefs.keyPanelY = r.y / Math.max(1, host.scr - r.height); host.pos = Qt.point(-1, -1); }
            }
        }
    }
}
