import QtQuick
import qs.services

// One of the separate pieces of glass a panel is made of (macOS Tahoe's Control Center has no pane behind its controls).
// `host` is the GlassHost; it tells the compositor where this piece is.
Item {
    id: piece
    required property var host
    property Item view: null                 // the scrolling area it is in: its lens ends where that ends
    property bool capsule: false
    property real radius: 26
    property bool lit: false                 // on: solid white
    property color ink: lit ? "#1d1d1f" : Theme.text
    property color ink2: lit ? Qt.rgba(0, 0, 0, 0.55) : Theme.text2
    property color inkOn: lit ? Theme.accent : Theme.text
    property bool pressed: false
    default property alias content: inner.data
    readonly property real corner: capsule ? Math.min(width, height) / 2 : radius
    property real sq: pressed ? 1 : 0
    Behavior on sq { NumberAnimation { duration: Prefs.reduceMotion ? 0 : piece.pressed ? 90 : 320; easing.type: Easing.OutBack } }
    Component.onCompleted: host.pieces = host.pieces.concat([piece])
    Component.onDestruction: { if (host) host.pieces = host.pieces.filter(x => x !== piece); }
    Shadow {
        anchors.fill: parent; radius: piece.corner
        tint: piece.lit ? "white" : host.tint.a > 0.03 ? host.tint : Qt.rgba(0, 0, 0, 0.03)
        Behavior on tint { ColorAnimation { duration: Theme.fast } }
    }
    Rectangle { anchors.fill: parent; radius: piece.corner; color: piece.lit ? "black" : "white"; opacity: 0.12 * Math.max(0, piece.sq) }
    Item { id: inner; anchors.fill: parent; scale: 1 + 0.05 * piece.sq }
}
