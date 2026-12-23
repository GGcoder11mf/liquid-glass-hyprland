import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.widgets

Column {
    spacing: 22
    Repeater {
        model: Hyprland.monitors.values
        Group {
            required property var modelData
            readonly property var o: modelData.lastIpcObject ?? {}
            title: modelData.name
            SInfo { label: "Display"; value: (o.make ?? "") + " " + (o.model ?? "") }
            SInfo { label: "Resolution"; value: modelData.width + " × " + modelData.height + (o.refreshRate ? " @ " + Math.round(o.refreshRate) + " Hz" : "") }
            SInfo { label: "Scale"; value: modelData.scale + "×" }
        }
    }
    Group {
        title: "Night Shift"
        footer: "Shifts the colours of the display to the warmer end of the spectrum after dark."
        SToggle { label: "Night Shift"; icon: "wb_twilight"; iconColor: Theme.orange; key: "nightShift" }
        SToggle { label: "Schedule: sunset to sunrise"; sub: "19:00 – 07:00"; key: "nightShiftAuto" }
        SSlider { label: "Colour temperature"; key: "nightShiftWarmth"; from: 0.1; to: 1; step: 0.05; fmt: v => v < 0.4 ? "Less warm" : v > 0.75 ? "More warm" : "Warm" }
    }
}
