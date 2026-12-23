import QtQuick
import Quickshell
import qs.services
import qs.widgets

Column {
    spacing: 22

    // Light / Dark / Auto with previews
    Group {
        title: "Appearance"
        Item {
            width: parent.width; height: 132
            Row {
                anchors.centerIn: parent
                spacing: 26
                Repeater {
                    model: [{ v: "light", l: "Light" }, { v: "dark", l: "Dark" }, { v: "auto", l: "Auto" }]
                    Column {
                        id: m
                        required property var modelData
                        readonly property bool on: modelData.v === "auto" ? Prefs.autoDark : (!Prefs.autoDark && (modelData.v === "dark") === Prefs.dark)
                        spacing: 6
                        Rectangle {
                            width: 96; height: 64; radius: 8
                            border.width: m.on ? 3 : 1
                            border.color: m.on ? Theme.accent : Theme.separator
                            clip: true
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: m.modelData.v === "dark" ? "#1e1e22" : "#f2f2f5" }
                                GradientStop { position: m.modelData.v === "auto" ? 0.5 : 1; color: m.modelData.v === "dark" ? "#1e1e22" : "#f2f2f5" }
                                GradientStop { position: m.modelData.v === "auto" ? 0.501 : 1; color: m.modelData.v === "light" ? "#f2f2f5" : "#1e1e22" }
                            }
                            Rectangle { x: 10; y: 10; width: 50; height: 30; radius: 4; color: m.modelData.v === "dark" ? "#3a3a3e" : "white"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.08)
                                Row { x: 4; y: 4; spacing: 3; Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]; Rectangle { required property string modelData; width: 5; height: 5; radius: 2.5; color: modelData } } }
                            }
                            Rectangle { x: 40; y: 46; width: 46; height: 8; radius: 4; color: Theme.accent }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (m.modelData.v === "auto") Prefs.autoDark = true;
                                    else { Prefs.autoDark = false; Prefs.dark = m.modelData.v === "dark"; }
                                }
                            }
                        }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: m.modelData.l; font.weight: m.on ? Font.DemiBold : Font.Normal }
                    }
                }
            }
        }
        SRow {
            label: "Accent colour"
            Row {
                spacing: 8
                Repeater {
                    model: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                    Rectangle {
                        required property string modelData
                        width: 18; height: 18; radius: 9
                        color: Theme.accents[modelData]
                        border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.15)
                        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "white"; visible: Prefs.accent === parent.modelData }
                        MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.accent = parent.modelData }
                    }
                }
            }
        }
    }

    Group {
        title: "Liquid Glass"
        footer: "Glass is rendered by the compositor: what is behind it is really refracted through a rounded lens at the edge. Clear keeps it see-through; Tinted makes it more opaque. Text-heavy panels (menus, Control Center, notifications) use the panel clarity so their text stays readable."
        SChoice {
            label: "Style"
            key: "glassStyle"
            segmented: true
            options: [{ value: "clear", label: "Clear" }, { value: "tinted", label: "Tinted" }]
        }
        SSlider { label: "Clarity"; sub: "Menu bar, Dock, widgets, Spotlight field and HUD: how sharp the backdrop looks through them"; key: "glassClarity"; from: 0; to: 1; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Panel clarity"; sub: "Menus, Control Centre, notifications, Spotlight results"; key: "glassPanelClarity"; from: 0; to: 1; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Window clarity"; sub: "Translucent windows such as terminals and System Settings"; key: "glassWindowClarity"; from: 0; to: 1; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Refraction"; sub: "How far light bends at the edge"; key: "glassRefraction"; from: 0; to: 60; step: 1; fmt: v => Math.round(v) + " px" }
        SSlider { label: "Lens edge"; sub: "Width of the curved rim"; key: "glassBulb"; from: 4; to: 48; step: 1; fmt: v => Math.round(v) + " px" }
        SSlider { label: "Dispersion"; sub: "Rainbow fringe where the lens bends light"; key: "glassAberration"; from: 0; to: 0.2; step: 0.005; fmt: v => Math.round(v * 500) + "%" }
        SSlider { label: "Frost"; sub: "Blur strength where glass isn't clear"; key: "glassBlur"; from: 1; to: 16; step: 1; fmt: v => Math.round(v) }
        SRow {
            label: "Reset Liquid Glass"
            SButton { text: "Defaults"; onClicked: Prefs.reset(["glassStyle", "glassClarity", "glassPanelClarity", "glassWindowClarity", "glassRefraction", "glassBulb", "glassAberration", "glassBlur"]) }
        }
    }

    Group {
        title: "Accessibility"
        SToggle { label: "Reduce transparency"; sub: "Make glass opaque"; key: "reduceTransparency" }
        SToggle { label: "Reduce motion"; sub: "Fade between desktops instead of sliding"; key: "reduceMotion" }
    }
}
