import QtQuick
import Quickshell
import qs.services
import qs.widgets

// Control Center (Tahoe layout). 4-column grid: 12 px padding, 10 px gaps, 69 px cells.
Popover {
    id: cc
    name: "control"
    anchorX: -1
    implicitWidth: 2 * pad + 4 * cell + 3 * gapG
    readonly property int pad: 12
    readonly property int gapG: 10
    readonly property int cell: 69
    function col(i) { return pad + i * (cell + gapG); }
    function span(n) { return n * cell + (n - 1) * gapG; }
    property bool outputs: false
    onShownChanged: if (!shown) outputs = false

    component Tile: Rectangle {
        radius: Theme.radiusTile
        color: Theme.tile
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.5)
    }
    component Circle: Rectangle {
        id: c
        property string icon
        property bool on: false
        property int size: 32
        signal clicked()
        width: size; height: size; radius: size / 2
        color: on ? Theme.accent : Theme.tileOff
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Sym { anchors.centerIn: parent; text: c.icon; size: 18; fill: 1; color: c.on ? Theme.accentInk : Theme.text }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: c.clicked() }
    }
    component ToggleRow: Item {
        id: tr
        property string icon
        property bool on
        property string title
        property string sub
        signal clicked()
        signal labelClicked()
        width: parent.width; height: 40
        Circle { id: circ; x: 12; anchors.verticalCenter: parent.verticalCenter; icon: tr.icon; on: tr.on; onClicked: tr.clicked() }
        Column {
            anchors.left: circ.right; anchors.leftMargin: 9
            anchors.right: parent.right; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            Txt { width: parent.width; text: tr.title; font.weight: Font.DemiBold; font.pixelSize: 12 }
            Txt { width: parent.width; text: tr.sub; color: Theme.text2; font.pixelSize: 11 }
        }
        MouseArea { anchors.fill: parent; anchors.leftMargin: 48; cursorShape: Qt.PointingHandCursor; onClicked: tr.labelClicked() }
    }
    component Square: Tile {
        id: sq
        property string icon
        property string label
        property bool on: false
        signal clicked()
        width: cc.cell; height: cc.cell
        color: on ? Theme.accent : Theme.tile
        Sym { anchors.horizontalCenter: parent.horizontalCenter; y: 14; text: sq.icon; size: 22; fill: 1; color: sq.on ? Theme.accentInk : Theme.text }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            text: sq.label
            font.pixelSize: 10
            font.weight: Font.Medium
            color: sq.on ? Theme.accentInk : Theme.text
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sq.clicked() }
    }

    Item {
        width: cc.implicitWidth
        height: grid.y + grid.height + cc.pad

        Item {
            id: grid
            y: cc.pad
            width: parent.width
            height: bottomRow.y + bottomRow.height

            // ── connectivity (2×2) ──
            Tile {
                id: conn
                x: cc.col(0); width: cc.span(2); height: cc.span(2)
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 4
                    ToggleRow {
                        icon: Net.wired ? "lan" : Net.icon
                        on: Net.online
                        title: Net.wired ? "Ethernet" : "Wi-Fi"
                        sub: Net.wired ? "Connected" : Net.label
                        onClicked: if (!Net.wired) Net.setWifi(!Net.wifiOn)
                        onLabelClicked: Shell.togglePopup("network", -1)
                    }
                    ToggleRow {
                        icon: "bluetooth"
                        on: Bt.on
                        title: "Bluetooth"
                        sub: !Bt.on ? "Off" : Bt.connected.length ? Bt.connected[0].name : "On"
                        onClicked: Bt.toggle()
                        onLabelClicked: Shell.openSettings("bluetooth")
                    }
                    ToggleRow {
                        icon: "wifi"
                        visible: Net.wired && Net.hasWifi
                        on: Net.wifiOn
                        title: "Wi-Fi"
                        sub: Net.wifiLabel
                        onClicked: Net.setWifi(!Net.wifiOn)
                        onLabelClicked: Shell.togglePopup("network", -1)
                    }
                }
            }

            // ── Focus (2×1) ──
            Tile {
                x: cc.col(2); width: cc.span(2); height: cc.cell
                ToggleRow {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "dark_mode"
                    on: Prefs.dnd
                    title: "Focus"
                    sub: Prefs.dnd ? "Do Not Disturb" : "Off"
                    onClicked: Prefs.dnd = !Prefs.dnd
                    onLabelClicked: Prefs.dnd = !Prefs.dnd
                }
            }
            // ── Appearance / Night Shift (1×1) ──
            Square {
                x: cc.col(2); y: cc.cell + cc.gapG
                icon: "contrast"
                label: Prefs.dark ? "Dark" : "Light"
                on: Prefs.dark
                onClicked: Prefs.dark = !Prefs.dark
            }
            Square {
                x: cc.col(3); y: cc.cell + cc.gapG
                icon: "wb_twilight"
                label: "Night Shift"
                on: Prefs.nightShift
                onClicked: Shell.setNightShift(!Prefs.nightShift)
            }

            // ── Sound (4×1) ──
            Tile {
                id: sound
                y: cc.span(2) + cc.gapG
                x: cc.col(0); width: cc.span(4)
                height: cc.outputs ? 62 + outs.height + 6 : 62
                Txt { x: 14; y: 10; text: "Sound"; font.weight: Font.DemiBold; font.pixelSize: 12 }
                Slider {
                    x: 12; y: 28
                    width: parent.width - 24 - 30
                    icon: Audio.icon
                    value: Audio.muted ? 0 : Audio.volume
                    onMoved: v => Audio.setVolume(v)
                }
                Hover {
                    x: parent.width - 38; y: 28
                    width: 28; height: 28; radius: 14
                    Sym { anchors.centerIn: parent; text: cc.outputs ? "expand_less" : "expand_more"; size: 20 }
                    onClicked: cc.outputs = !cc.outputs
                }
                Column {
                    id: outs
                    visible: cc.outputs
                    x: 6; y: 62
                    width: parent.width - 12
                    Repeater {
                        model: Audio.sinks
                        Row2 {
                            required property var modelData
                            icon: (modelData.name ?? "").startsWith("bluez") ? "headphones" : (modelData.description ?? "").includes("HDMI") ? "tv" : "speaker"
                            active: modelData === Audio.sink
                            title: modelData.description || modelData.name
                            onClicked: Audio.setSink(modelData)
                        }
                    }
                }
            }

            // ── Now Playing (4×1) ──
            Tile {
                id: media
                x: cc.col(0); width: cc.span(4)
                y: sound.y + sound.height + cc.gapG
                height: 68
                NowPlaying {
                    anchors.fill: parent
                    anchors.margins: 12
                    compact: true
                }
            }

            // ── shortcuts (1×1 each) ──
            Item {
                id: bottomRow
                y: media.y + media.height + cc.gapG
                width: parent.width
                height: cc.cell
                Square { x: cc.col(0); icon: "screenshot_region"; label: "Screenshot"; onClicked: { Shell.closeAll(); Shell.script("screenshot.sh", ["edit"]); } }
                Square { x: cc.col(1); icon: "coffee"; label: "Keep Awake"; on: Prefs.caffeine; onClicked: Prefs.caffeine = !Prefs.caffeine }
                Square { x: cc.col(2); icon: "grid_view"; label: "Tiling"; on: Prefs.tiling; onClicked: Shell.setTiling(!Prefs.tiling) }
                Square { x: cc.col(3); icon: "colorize"; label: "Colour"; onClicked: { Shell.closeAll(); Shell.run("sleep 0.2; hyprpicker -a -f hex"); } }
            }
        }
    }
}
