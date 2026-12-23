import QtQuick
import qs.services

// Outer-only soft shadow for a glass rectangle drawn on another (non-blurred) surface.
// Same shader as Glass with an invisible body, so corners match exactly.
Glass {
    tint: "transparent"
    rim: 0
    sheen: 0
    outline: 0
    shadowAlpha: Theme.dark ? 0.18 : 0.12
    shadowBlur: 26
    shadowY: 10
}
