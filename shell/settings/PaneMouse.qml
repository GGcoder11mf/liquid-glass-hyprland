import QtQuick
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Mouse"
        SSlider { label: "Tracking speed"; key: "mouseSensitivity"; from: -1; to: 1; step: 0.05; ticks: 9; fmt: v => (v > 0 ? "+" : "") + v.toFixed(2) }
        SToggle { label: "Pointer acceleration"; sub: "Off: the pointer moves exactly as far as the mouse"; key: "mouseAccel" }
        SToggle { label: "Natural scrolling"; sub: "Content follows your finger"; key: "mouseNatural" }
        SSlider { label: "Scrolling speed"; key: "mouseScroll"; from: 0.2; to: 3; step: 0.1; fmt: v => v.toFixed(1) + "×" }
    }
    Group {
        title: "Trackpad"
        SToggle { label: "Tap to click"; key: "tapToClick" }
        SToggle { label: "Natural scrolling"; key: "tpNatural" }
        SSlider { label: "Scrolling speed"; key: "tpScroll"; from: 0.1; to: 2; step: 0.05; fmt: v => v.toFixed(2) + "×" }
        SInfo { label: "Gestures"; value: "3 fingers ↔ desktops · 3 up Mission Control · 4 down Launchpad" }
    }
}
