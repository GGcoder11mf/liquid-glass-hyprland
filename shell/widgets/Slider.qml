import QtQuick
import qs.services

// Control Center slider (Tahoe): symbol, thin track that fills with white. Held, a drop of clear glass rises over the end
// of the filled part and bends it.
Item {
    id: root
    property real value: 0                  // 0..1
    property string icon: ""
    property string iconMax: ""
    property bool compact: false
    readonly property bool dragging: ma.pressed
    signal moved(real value)
    implicitHeight: compact ? 22 : 28
    readonly property real x0: icon !== "" ? 26 : 2
    readonly property real x1: width - (iconMax !== "" ? 26 : 2)
    property real shownValue: Math.max(0, Math.min(1, value))
    Behavior on shownValue { enabled: !ma.pressed; NumberAnimation { duration: Theme.fast } }
    property real held: ma.pressed ? 1 : 0
    Behavior on held { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }

    ControlGlass {
        readonly property real end: root.x0 + (root.x1 - root.x0) * root.shownValue
        pad: 6
        trackR: Qt.rect(root.x0, root.height / 2 - 4, root.x1 - root.x0, 8)
        colorOff: Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
        colorOn: Theme.dark ? "#f4f4f6" : Theme.accent
        fillTo: end
        knobR_: root.held > 0.01 ? Qt.rect(end - 15 * root.held, root.height / 2 - 11 * root.held, 30 * root.held, 22 * root.held) : Qt.rect(0, 0, 0, 0)
        glass: 1; shadow: 0.24 * root.held
    }
    Sym { visible: root.icon !== ""; x: 2; anchors.verticalCenter: parent.verticalCenter; size: 17; text: root.icon; fill: 1 }
    Sym { visible: root.iconMax !== ""; x: parent.width - 19; anchors.verticalCenter: parent.verticalCenter; size: 17; text: root.iconMax; fill: 1 }
    MouseArea {
        id: ma
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function set(mx) { root.moved(Math.max(0, Math.min(1, (mx - root.x0) / (root.x1 - root.x0)))); }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
        onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
