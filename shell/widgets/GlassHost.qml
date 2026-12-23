import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A menu's glass on ONE surface as big as the screen. Moving or resizing a layer surface shows its new box a frame
// or two before its new picture (blank strips, stretched text) and a shadow drawn elsewhere runs ahead of it. Here
// lens (written into the picture, see plugins/liquidglass ":px"), glass, text and shadow are always the same frame, so
// the menu can flow out of the title that opened it and glide to the next one.
PanelWindow {
    id: host
    property string name
    property bool shown: false
    property rect want                       // where it belongs, screen-local
    property bool up: false                  // it stands on its bottom edge (Dock menus)
    property bool centered: false
    property real origin: centered ? 0.5 : 0 // from which part of its width it grows (0 left … 1 right)
    property color tint: Theme.glassThick
    property bool through: false             // clicks go through it
    property rect start                      // where it grows out of; empty: the corner given by origin and up
    property bool scales: false              // the content grows with the glass (alerts) instead of being uncovered (menus)
    property int inMs: 180
    property int outMs: 130                  // over 200: it flows back where it came from, and is gone only at the very end
    property var pieces: []                  // GlassPiece items: then there is no pane, only these, each a lens of its own
    readonly property bool loose: pieces.length > 0
    property real radius: Theme.radiusMenu
    property int uid: 1                      // the lens is matched by surface size (±2 px): every host needs its own
    property int keys: WlrKeyboardFocus.Exclusive       // while it is open
    default property alias content: body.data
    property rect at                         // where the glass is right now
    property rect from
    property rect to
    property real p: 1
    onPChanged: {
        const f = from, t = to, k = p;
        at = Qt.rect(f.x + (t.x - f.x) * k, f.y + (t.y - f.y) * k, f.width + (t.width - f.width) * k, f.height + (t.height - f.height) * k);
    }
    property real show: 0                    // 0 … 1: how much there is of it
    property bool up1: false                 // open, or on its way

    screen: Shell.screen
    visible: up1 || show > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "macos-glass-" + name + ":in:px:r" + Math.round(radius) + ":panel"
    WlrLayershell.keyboardFocus: shown ? keys : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    margins.bottom: -8 - 3 * uid                 // the code strip below hangs off the screen
    color: "transparent"
    mask: Region { item: host.through ? null : box }               // clicks only; the lens is read from the picture

    function seed(r: rect): rect {           // a drop of glass at the corner it comes out of
        if (start.width > 0) return start;
        if (loose) return Qt.rect(r.x + r.width * 0.45 * origin, r.y, r.width * 0.55, r.height * 0.55);
        const w = Math.max(Math.min(r.width, 48), r.width * 0.42), h = Math.max(Math.min(r.height, 26), r.height * 0.3);
        return Qt.rect(r.x + (r.width - w) * origin, up ? r.y + r.height - h : r.y, w, h);
    }
    function go(target: rect, ms: int, curve: int): void {
        move.stop(); from = at; to = target; move.from = 0; move.duration = Prefs.reduceMotion ? 1 : ms; move.easing.type = curve; move.start();
    }
    function sync(): void {
        if (shown && want.width > 0) {
            if (!up1) {
                const first = show === 0;
                up1 = true;
                if (first) { move.stop(); at = from = to = seed(want); }
                if (!backingWindowVisible) return;           // onBackingWindowVisibleChanged continues
            }
            if (to !== want) go(want, inMs, Easing.OutCubic);
            fade.to = 1; fade.easing.type = Easing.Linear; fade.duration = Prefs.reduceMotion ? 1 : 90; fade.restart();
        } else if (up1) {
            up1 = false;
            go(seed(to), outMs, outMs > 200 ? Easing.InOutCubic : Easing.InCubic);
            fade.to = 0; fade.easing.type = outMs > 200 ? Easing.InQuint : Easing.Linear; fade.duration = Prefs.reduceMotion ? 1 : outMs - 10; fade.restart();
        }
    }
    onShownChanged: Qt.callLater(sync)
    onWantChanged: Qt.callLater(sync)
    onBackingWindowVisibleChanged: if (backingWindowVisible) Qt.callLater(sync)
    NumberAnimation { id: move; target: host; property: "p"; to: 1 }
    NumberAnimation { id: fade; target: host; property: "show" }

    ShaderEffect {
        y: host.height - 8; width: 32; height: 8
        property real amount: host.show
        property vector4d lens: host.loose ? Qt.vector4d(box.x, box.y, body.width * body.scale, body.height * body.scale) : Qt.vector4d(box.x, box.y, box.width, box.height)
        property real b2: host.loose ? host.pieces.length : 102
        property real b3: 102
        fragmentShader: Qt.resolvedUrl("../shaders/lenscode.frag.qsb")
    }
    Repeater {
        model: host.pieces
        ShaderEffect {
            required property int index
            required property var modelData
            readonly property rect r: {
                let i = modelData, x = 0, y = 0;
                for (; i && i !== body; i = i.parent) { x += i.x; y += i.y; }
                if (modelData.view) { const b = Math.min(y + modelData.height, modelData.view.height), t = Math.max(0, y); return Qt.rect(box.x + x * body.scale, box.y + t * body.scale, modelData.width * body.scale, Math.max(0, b - t) * body.scale); }
                const k = body.scale;
                return Qt.rect(box.x + x * k, box.y + y * k, modelData.width * k, modelData.height * k);
            }
            x: 32 * (index + 1); y: host.height - 8; width: 32; height: 8
            property real amount: modelData.visible ? host.show : 0
            property vector4d lens: Qt.vector4d(r.x, r.y, r.width, r.height)
            property real b2: 0
            property real b3: modelData.capsule ? 255 : Math.min(200, modelData.radius * body.scale)
            fragmentShader: Qt.resolvedUrl("../shaders/lenscode.frag.qsb")
        }
    }
    Item {
        id: box
        x: host.at.x; y: host.at.y
        width: host.show > 0 ? host.at.width : 0
        height: host.show > 0 ? host.at.height : 0
        opacity: host.show
        // the compositor draws the glass and its edge
        Shadow { visible: !host.loose; anchors.fill: parent; radius: glass.radius }
        Rectangle {
            id: glass
            anchors.fill: parent
            radius: Math.min(host.radius, height / 2)
            color: "transparent"
            Glass { visible: !host.loose; anchors.fill: parent; radius: glass.radius; sheen: 0; tint: host.tint.a > 0.03 ? host.tint : Qt.rgba(0, 0, 0, 0.03) }      // the lens is only drawn where there is something
            Item {                           // laid out for the final size: text never reflows while it grows
                anchors.fill: parent
                clip: !host.loose
                Item {
                    id: body
                    x: host.loose ? 0 : (box.width - width) * host.origin
                    y: host.up ? box.height - height : 0
                    width: host.want.width; height: host.want.height
                    transformOrigin: host.loose ? Item.TopLeft : Item.Top
                    scale: (host.scales || host.loose) && width > 0 ? box.width / width : 1
                }
            }
        }
    }
}
