import QtQuick
import Quickshell.Widgets
import qs.services
import qs.widgets
import qs.clock

Column {
    id: pane
    spacing: 22

    // ── the real thing, small: drag the clock to move it ──
    Item {
        id: mini
        readonly property real sw: Shell.screen?.width ?? 1920
        readonly property real sh: Shell.screen?.height ?? 1080
        readonly property real k: width / sw
        width: parent.width; height: Math.round(sh * k)
        Rectangle { anchors.fill: parent; anchors.margins: -1; radius: 13; color: Theme.separator }
        ClippingRectangle {
            anchors.fill: parent; radius: 12; color: "black"
            WallView {
                id: view
                width: mini.sw; height: mini.sh
                scale: mini.k; transformOrigin: Item.TopLeft
                small: true
            }
        }
        Rectangle { visible: drag.active && drag.snapped; x: parent.width / 2; width: 1; height: parent.height; color: Theme.accent }
        Rectangle {
            readonly property Item b: view.clockItem.box
            visible: ma.containsMouse || drag.active
            x: b.x * mini.k; y: b.y * mini.k; width: b.width * mini.k; height: b.height * mini.k
            radius: 8; color: "transparent"; border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.75)
        }
        QtObject { id: drag; property bool active: false; property bool snapped: false; property real x0; property real y0; property real dx; property real dy; property real c0 }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            preventStealing: true
            onPressed: m => { const b = view.clockItem.box; drag.x0 = m.x; drag.y0 = m.y; drag.dx = Prefs.clockDX; drag.dy = Prefs.clockDY; drag.c0 = (b.x + b.width / 2) / mini.sw - 0.5; drag.active = true; }
            onPositionChanged: m => {
                if (!drag.active) return;
                let mx = (m.x - drag.x0) / mini.width;
                drag.snapped = Math.abs(drag.c0 + mx) < 0.012;             // centre of the screen
                if (drag.snapped) mx = -drag.c0;
                Prefs.clockDX = Math.max(-1, Math.min(1, drag.dx + mx));
                Prefs.clockDY = Math.max(-1, Math.min(1, drag.dy + (m.y - drag.y0) / mini.height));
            }
            onReleased: { drag.active = false; drag.snapped = false; }
            onCanceled: drag.active = false
        }
    }
    Txt { width: parent.width; topPadding: -10; horizontalAlignment: Text.AlignHCenter; text: "Drag the clock to move it. The desktop and the lock screen share it."; color: Theme.text2; font.pixelSize: Theme.textSm }

    Group {
        SToggle { label: "Show on the desktop"; key: "desktopClock" }
        SChoice { label: "Style"; key: "clockStyle"; segmented: true; options: [{ value: "glass", label: "Glass" }, { value: "solid", label: "Solid" }, { value: "tinted", label: "Tinted" }] }
        SRow {
            label: "Colour"
            visible: Prefs.clockStyle !== "glass"
            Row {
                spacing: 7
                Repeater {
                    model: ["auto", "white", "black", "blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                    Rectangle {
                        required property string modelData
                        readonly property bool on: Prefs.clockColor === modelData
                        width: 20; height: 20; radius: 10
                        color: ({ auto: Theme.fill, white: "#f7f7fa", black: "#0d1220" })[modelData] ?? Theme.accents[modelData]
                        border.width: 1; border.color: Qt.rgba(0.5, 0.5, 0.5, 0.4)
                        Rectangle { visible: parent.on; anchors.fill: parent; anchors.margins: -3; radius: 13; color: "transparent"; border.width: 2; border.color: Theme.accent }
                        Txt { visible: parent.modelData === "auto"; anchors.centerIn: parent; text: "A"; font.pixelSize: 11; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.clockColor = parent.modelData }
                    }
                }
            }
        }
    }

    Repeater {
        model: Clocks.groups
        Group {
            id: grp
            required property string modelData
            title: modelData
            Flow {
                width: parent.width; padding: 12; spacing: 10
                Repeater {
                    model: Clocks.faces.filter(f => f.group === grp.modelData)
                    Column {
                        id: card
                        required property var modelData
                        readonly property bool on: Prefs.clockFace === modelData.id
                        readonly property bool tallOne: modelData.group === "Tall"
                        readonly property bool wideOne: modelData.group === "Wide" && modelData.id !== "corners"
                        spacing: 4
                        width: Math.floor((grp.width - 24 - (tallOne ? 50 : wideOne ? 10 : 30)) / (tallOne ? 6 : wideOne ? 2 : 4) - 0.01)
                        Rectangle {
                            width: parent.width; height: card.tallOne ? 126 : 78; radius: 10
                            gradient: Gradient { GradientStop { position: 0; color: Wall.palette.top } GradientStop { position: 1; color: Wall.palette.mid } }
                            scale: cm.pressed ? 0.97 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            Fit { anchors.fill: parent; face: card.modelData.id; margin: 11; family: Prefs.clockFont; weight: Prefs.clockWeight; ink: Wall.lightTop ? Qt.rgba(0.05, 0.07, 0.14, 0.82) : "white" }
                            Rectangle { anchors.fill: parent; anchors.margins: card.on ? -3 : 0; radius: card.on ? 13 : 10; color: "transparent"; border.width: card.on ? 3 : 1; border.color: card.on ? Theme.accent : cm.containsMouse ? Qt.rgba(1, 1, 1, 0.5) : Qt.rgba(1, 1, 1, 0.12) }
                            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Prefs.clockFace = card.modelData.id }
                        }
                        Txt { width: parent.width; text: card.modelData.name; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.textSm; color: card.on ? Theme.text : Theme.text2; font.weight: card.on ? Font.DemiBold : Font.Normal }
                    }
                }
            }
        }
    }

    Group {
        title: "Shape"
        SChoice { label: "Font"; enabled: Clocks.current.font === true; sub: enabled ? "" : Clocks.current.name + " draws its own digits"; key: "clockFont"; options: [{ value: "Inter Display", label: "Inter" }, { value: "Rubik", label: "Rubik" }, { value: "Fira Sans Condensed", label: "Fira Condensed" }, { value: "Noto Serif Display", label: "Noto Serif Display" }, { value: "JetBrainsMono Nerd Font", label: "JetBrains Mono" }, { value: "Fantasque Sans Mono", label: "Fantasque" }] }
        SSlider { label: "Weight"; key: "clockWeight"; from: 200; to: 900; step: 50; fmt: v => Math.round(v) }
        SSlider { label: "Size"; key: "clockSize"; from: 0.4; to: 1.8; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Height"; key: "clockStretch"; from: 0.6; to: 2.4; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Width"; key: "clockWide"; from: 0.6; to: 1.8; step: 0.05; fmt: v => Math.round(v * 100) + "%" }
    }
    Group {
        title: "Details"
        SToggle { label: "Seconds"; sub: Clocks.current.secs ? "Redraws the clock every second" : Clocks.current.name + " doesn’t show seconds"; enabled: Clocks.current.secs === true; key: "clockShowSecs" }
        SToggle { label: "Date"; key: "clockShowDate" }
        SToggle { label: "24-hour time"; sub: "Also in the menu bar"; key: "clock24h" }
        SToggle { label: "Depth effect"; sub: "The hills, or the subject of your picture, stand in front of the clock"; key: "depthEffect" }
    }
    Group {
        title: "Position"
        SRow {
            label: "Place"
            sub: Clocks.current.full ? Clocks.current.name + " spans the screen" : Prefs.clockPos === "auto" ? "Automatic: where this face looks best" : ""
            enabled: !Clocks.current.full
            Row {
                spacing: 12
                SButton { anchors.verticalCenter: parent.verticalCenter; text: "Automatic"; primary: Prefs.clockPos === "auto"; onClicked: { Prefs.clockPos = "auto"; Prefs.clockDX = 0; Prefs.clockDY = 0; } }
                Grid {
                    columns: 3; spacing: 4
                    Repeater {
                        model: ["tl", "t", "tr", "l", "c", "r", "bl", "b", "br"]
                        Rectangle {
                            required property string modelData
                            readonly property bool on: Prefs.clockPos === modelData
                            width: 24; height: 15; radius: 4
                            color: on ? Theme.accent : pm.containsMouse ? Theme.fillHover : Theme.fill
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Prefs.clockPos = parent.modelData; Prefs.clockDX = 0; Prefs.clockDY = 0; } }
                        }
                    }
                }
            }
        }
        SSlider { label: "Move sideways"; key: "clockDX"; from: -0.5; to: 0.5; step: 0.005; fmt: v => Math.round(v * 100) + "%" }
        SSlider { label: "Move up or down"; key: "clockDY"; from: -0.5; to: 0.5; step: 0.005; fmt: v => Math.round(v * 100) + "%" }
        SRow { label: "Reset clock"; SButton { text: "Defaults"; onClicked: Prefs.reset(["desktopClock", "depthEffect", "clockStyle", "clockFace", "clockColor", "clockFont", "clockWeight", "clockSize", "clockStretch", "clockWide", "clockShowSecs", "clockShowDate", "clockPos", "clockDX", "clockDY"]) } }
    }
}
