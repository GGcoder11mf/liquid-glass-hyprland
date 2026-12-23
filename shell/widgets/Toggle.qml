import QtQuick
import qs.services

// macOS Tahoe switch: a wide capsule with a pill-shaped knob. Held or on its way, the knob swells and turns into clear glass.
Item {
    id: root
    property bool checked: false
    signal toggled(bool value)
    implicitWidth: 38; implicitHeight: 20
    property real pos: checked ? 1 : 0
    property real held: ma.pressed || slide.running ? 1 : 0
    Behavior on pos { enabled: !ma.pressed; NumberAnimation { id: slide; duration: Prefs.reduceMotion ? 0 : 300; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
    Behavior on held { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 190; easing.type: Easing.OutCubic } }
    opacity: enabled ? 1 : 0.4
    ControlGlass {
        readonly property real kw: 22 + 6 * root.held
        readonly property real kh: 16 + 9 * root.held
        pad: 8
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
        onPositionChanged: m => { if (Math.abs(m.x - from) > 3) moved = true; if (moved) root.pos = Math.max(0, Math.min(1, (m.x - 17) / (root.width - 26))); }
        onReleased: { const v = moved ? root.pos > 0.5 : !root.checked, was = root.checked; root.pos = Qt.binding(() => root.checked ? 1 : 0); if (v !== was) root.toggled(v); }
        onCanceled: root.pos = Qt.binding(() => root.checked ? 1 : 0)
    }
}
