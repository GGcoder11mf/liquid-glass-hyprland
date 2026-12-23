import QtQuick
import qs.services

// Liquid-glass surface. Hyprland's acrylic blur refracts whatever is behind it (layer rule `blur`,
// ignore_alpha 0.2) using the *surface* bounds as the lens — so a Glass that fills its own PanelWindow
// gets the real lens at its edge. The shader adds tint, specular rim and, if asked, an outer-only shadow
// (only for Glass that does NOT fill its surface; a shadow inside the surface would shift the lens).
Item {
    id: root
    property real radius: Theme.radiusPanel
    property color tint: Theme.glass
    property real rim: 0                     // rim, highlight and dark outline come from the compositor's lens (acrylicfinish.frag); a second one here doubles them
    property real sheen: Theme.clear ? 0.5 : 1
    property real bevel: 0
    property real outline: 0
    property real shadowAlpha: 0             // > 0 only when the surface has room around the glass; keep < 0.2
    property real shadowBlur: 22
    property real shadowY: 6
    property real swellX: 0                  // Dock: the top edge rises around this x …
    property real swellW: 1                  // … over this half width …
    property real swellH: 0                  // … by this many px
    property real swellRoom: 0               // px drawn above the item for it
    default property alias content: body.data

    ShaderEffect {
        readonly property real pad: root.shadowAlpha > 0 ? Math.ceil(root.shadowBlur + Math.abs(root.shadowY)) : 0
        x: -pad; y: -pad - root.swellRoom
        width: root.width + 2 * pad
        height: root.height + 2 * pad + root.swellRoom
        property vector4d swell: Qt.vector4d(root.swellX, root.swellW, root.swellH, root.swellRoom)
        visible: root.width > 0 && root.height > 0
        property vector2d size: Qt.vector2d(root.width, root.height)
        property real radius: root.radius
        property real smoothing: root.radius >= Math.min(root.width, root.height) / 2 - 0.5 ? 2 : Theme.corner      // a capsule has true semicircles, like the compositor's lens
        property vector4d tint: Qt.vector4d(root.tint.r, root.tint.g, root.tint.b, root.tint.a)
        property real rim: root.rim
        property real sheen: root.sheen
        property real bevel: root.bevel
        property real outline: root.outline
        property real shadowAlpha: root.shadowAlpha
        property real shadowBlur: root.shadowBlur
        property real shadowY: root.shadowY
        fragmentShader: Qt.resolvedUrl("../shaders/glass.frag.qsb")
    }

    Item { id: body; anchors.fill: parent }
}
