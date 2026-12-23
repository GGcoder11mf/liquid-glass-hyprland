import QtQuick
import qs.services

// macOS Tahoe switch: a wide capsule with a pill-shaped knob. Held or on its way, the knob swells and turns into clear glass.
Item {
    id: root
    property bool checked: false
    signal toggled(bool value)
    implicitWidth: 38; implicitHeight: 20
    property real pos: checked ? 1 : 0
    // it lifts off as a drop of glass, travels, and only then settles: slow enough to see the glass
    readonly property bool up: ma.pressed || slide.running
    property real held: 0
    onUpChanged: { lift.stop(); lift.to = up ? 1 : 0; lift.duration = Prefs.reduceMotion ? 0 : up ? 160 : 400; lift.easing.type = up ? Easing.OutCubic : Easing.InOutCubic; lift.start(); }
    NumberAnimation { id: lift; target: root; property: "held" }
    property bool grabbed: false            // the knob follows the finger (ma.pressed is still true while it is being released)
    Behavior on pos { enabled: !root.grabbed; SequentialAnimation { id: slide; PauseAnimation { duration: Prefs.reduceMotion ? 0 : 90 } NumberAnimation { duration: Prefs.reduceMotion ? 0 : 480; easing.type: Easing.InOutCubic } PauseAnimation { duration: Prefs.reduceMotion ? 0 : 60 } } }
    opacity: enabled ? 1 : 0.4
    ControlGlass {
        readonly property real kw: 22 + 15 * root.held
        readonly property real kh: 16 + 11 * root.held
        pad: 12
        trackR: Qt.rect(0, 0, root.width, root.height)
        knobR_: Qt.rect(13 + (root.width - 26) * root.pos - kw / 2, (root.height - kh) / 2, kw, kh)
        colorOff: root.blend(Theme.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14), Theme.accent, Math.max(0, Math.min(1, root.pos)))
        fillTo: -100
        glass: root.held; rim: 0; shadow: 0.22
    }
    function blend(a: color, b: color, k: real): color { return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, a.a + (b.a - a.a) * k); }
    MouseArea {
        id: ma
        property real from
        property bool moved
        anchors.fill: parent; anchors.margins: -4; preventStealing: true; cursorShape: Qt.PointingHandCursor
        onPressed: m => { from = m.x; moved = false; }
        onPositionChanged: m => { if (Math.abs(m.x - from) > 3) moved = true; if (moved) root.grabbed = true; if (moved) root.pos = Math.max(0, Math.min(1, (m.x - 17) / (root.width - 26))); }
        onReleased: { root.grabbed = false; const v = moved ? root.pos > 0.5 : !root.checked, was = root.checked; root.pos = Qt.binding(() => root.checked ? 1 : 0); if (v !== was) root.toggled(v); }
        onCanceled: { root.grabbed = false; root.pos = Qt.binding(() => root.checked ? 1 : 0); }
    }
}
