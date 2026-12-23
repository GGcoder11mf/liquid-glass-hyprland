import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// Control Center (macOS Tahoe): no pane behind it, every control is a piece of glass of its own floating over the desktop.
// 4 columns, 66 px controls, 12 px apart. What is on is solid white with a coloured symbol.
Popover {
    id: cc
    name: "control"
    anchorX: -1
    implicitWidth: 4 * cell + 3 * gapG
    readonly property int gapG: 12
    readonly property int cell: 66
    function at4(i) { return i * (cell + gapG); }
    function span(n) { return n * cell + (n - 1) * gapG; }
    property bool outputs: false
    property string hint: ""                 // what the round control under the pointer is
    onShownChanged: if (!shown) { outputs = false; hint = ""; }

    component Round: GlassPiece {
        id: rd
        property string icon
        property string label
        signal clicked()
        signal details()
        host: cc; capsule: true
        width: cc.cell; height: cc.cell
        pressed: rma.pressed
        Sym { anchors.centerIn: parent; text: rd.icon; size: 27; fill: 1; color: rd.inkOn }
        MouseArea {
            id: rma
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onEntered: cc.hint = rd.label; onExited: if (cc.hint === rd.label) cc.hint = ""
            onClicked: m => m.button === Qt.RightButton ? rd.details() : rd.clicked()
        }
    }
    component Pill: GlassPiece {
        id: pl
        property string icon
        property bool on: false
        property string title
        property string sub
        signal clicked()
        signal labelClicked()
        host: cc; capsule: true
        width: cc.span(2); height: cc.cell
        pressed: lma.pressed
        Rectangle {
            id: disc
            x: 14; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: 19
            color: pl.on ? "white" : Theme.dark ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.10)
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Sym { anchors.centerIn: parent; text: pl.icon; size: 21; fill: 1; color: pl.on ? Theme.accent : Theme.text }
        }
        Column {
            anchors { left: disc.right; leftMargin: 9; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: pl.title; font.weight: Font.DemiBold; font.pixelSize: 13 }
            Txt { width: parent.width; visible: text !== ""; text: pl.sub; color: Theme.text2; font.pixelSize: 12 }
        }
        MouseArea { id: lma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pl.labelClicked() }
        MouseArea { anchors.fill: disc; cursorShape: Qt.PointingHandCursor; onClicked: pl.clicked() }
    }

    Item {
        width: cc.implicitWidth
        height: edit.y + edit.height

        Pill {
            icon: Net.wired ? "lan" : Net.icon
            on: Net.online
            title: Net.wired ? "Ethernet" : "Wi-Fi"
            sub: Net.wired ? "Connected" : Net.label
            onClicked: if (!Net.wired) Net.setWifi(!Net.wifiOn); else Shell.togglePopup("network", -1)
            onLabelClicked: Shell.togglePopup("network", -1)
        }
        Round {
            y: cc.cell + cc.gapG
            icon: Bt.on ? "bluetooth" : "bluetooth_disabled"; lit: Bt.on
            label: "Bluetooth: " + (!Bt.on ? "Off" : Bt.connected.length ? Bt.connected[0].name : "On")
            onClicked: Bt.toggle(); onDetails: Shell.togglePopup("bluetooth", -1)
        }
        Round {
            readonly property bool wifi: Net.wired && Net.hasWifi
            x: cc.at4(1); y: cc.cell + cc.gapG
            icon: wifi ? "wifi" : "coffee"; lit: wifi ? Net.wifiOn : Prefs.caffeine
            label: wifi ? "Wi-Fi: " + Net.wifiLabel : "Keep Awake"
            onClicked: wifi ? Net.setWifi(!Net.wifiOn) : Prefs.caffeine = !Prefs.caffeine
            onDetails: if (wifi) Shell.togglePopup("network", -1)
        }

        // ── Now Playing (2×2) ──
        GlassPiece {
            host: cc
            x: cc.at4(2); width: cc.span(2); height: cc.span(2); radius: 28
            ClippingRectangle {
                x: 14; y: 14; width: 44; height: 44; radius: 9; color: Theme.fill
                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(128, 128); asynchronous: true; visible: status === Image.Ready }
                Sym { anchors.centerIn: parent; visible: Media.art === ""; text: "music_note"; size: 21; fill: 1; color: Theme.text2 }
            }
            Txt { x: 14; y: 65; width: parent.width - 28; text: Media.title; font.weight: Font.DemiBold; font.pixelSize: 13 }
            Txt { x: 14; y: 82; width: parent.width - 28; text: Media.artist; color: Theme.text2; font.pixelSize: 12 }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: 103; spacing: 7
                component Ctl: Hover { property string icon; property int sz: 24; width: 34; height: 34; radius: 17; Sym { anchors.centerIn: parent; text: parent.icon; size: parent.sz; fill: 1 } }
                Ctl { icon: "fast_rewind"; onClicked: Media.prev() }
                Ctl { icon: Media.playing ? "pause" : "play_arrow"; sz: 31; onClicked: Media.toggle() }
                Ctl { icon: "fast_forward"; onClicked: Media.next() }
            }
        }

        Pill {
            y: cc.at4(2)
            icon: "dark_mode"; on: Prefs.dnd
            title: "Focus"; sub: Prefs.dnd ? "On" : ""
            onClicked: Prefs.dnd = !Prefs.dnd; onLabelClicked: Prefs.dnd = !Prefs.dnd
        }
        Round { x: cc.at4(2); y: cc.at4(2); icon: "contrast"; label: Prefs.dark ? "Dark Mode: On" : "Dark Mode: Off"; lit: Prefs.dark; onClicked: Prefs.dark = !Prefs.dark }
        Round { x: cc.at4(3); y: cc.at4(2); icon: "wb_twilight"; label: Prefs.nightShift ? "Night Shift: On" : "Night Shift: Off"; lit: Prefs.nightShift; onClicked: Shell.setNightShift(!Prefs.nightShift) }

        // ── Sound (4×1) ──
        GlassPiece {
            id: sound
            host: cc
            y: cc.at4(3); width: cc.span(4); radius: 28
            height: cc.outputs ? cc.cell + 4 + outs.height + 10 : cc.cell
            Behavior on height { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 240; easing.type: Easing.OutCubic } }
            Txt { x: 17; y: 11; text: "Sound"; font.weight: Font.DemiBold; font.pixelSize: 13 }
            Slider {
                x: 14; y: 31; width: parent.width - 28 - 38
                icon: "volume_mute"; iconMax: "volume_up"
                value: Audio.muted ? 0 : Audio.volume
                onMoved: v => Audio.setVolume(v)
            }
            Hover {
                x: parent.width - 42; y: 31; width: 28; height: 28; radius: 14
                color: hovered ? Theme.fillHover : Theme.fill
                Sym { anchors.centerIn: parent; text: Bt.connected.length ? "headphones" : "speaker"; size: 17; fill: 1 }
                onClicked: cc.outputs = !cc.outputs
            }
            Item {
                x: 8; y: cc.cell + 4; width: parent.width - 16; height: parent.height - y - 6
                clip: true
                Column {
                    id: outs
                    width: parent.width
                    opacity: cc.outputs ? 1 : 0; visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Theme.med } }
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
        }

        Item {
            id: last
            y: sound.y + sound.height + cc.gapG; width: parent.width; height: cc.cell
            Round { icon: Cap.recording ? "stop_circle" : "screenshot_region"; label: Cap.recording ? "Stop Recording" : "Screenshot or Recording"; lit: Cap.recording; onClicked: { Shell.closeAll(); if (Cap.recording) Cap.stop(); else Cap.show(""); } }
            Round { x: cc.at4(1); icon: "coffee"; label: Prefs.caffeine ? "Keep Awake: On" : "Keep Awake: Off"; lit: Prefs.caffeine; onClicked: Prefs.caffeine = !Prefs.caffeine }
            Round { x: cc.at4(2); icon: "grid_view"; label: Prefs.tiling ? "Tiling: On" : "Tiling: Off"; lit: Prefs.tiling; onClicked: Shell.setTiling(!Prefs.tiling) }
            Round { x: cc.at4(3); icon: "colorize"; label: "Pick a Colour"; onClicked: { Shell.closeAll(); Shell.run("sleep 0.2; hyprpicker -a -f hex"); } }
        }

        // names the control under the pointer; otherwise the way to its settings
        GlassPiece {
            id: edit
            host: cc; capsule: true
            anchors.horizontalCenter: parent.horizontalCenter
            y: last.y + last.height + 16; height: 26
            width: Math.max(90, etx.implicitWidth + 26)
            Behavior on width { NumberAnimation { duration: Prefs.reduceMotion ? 0 : 200; easing.type: Easing.OutCubic } }
            pressed: ema.pressed
            Txt { id: etx; anchors.centerIn: parent; text: cc.hint || "Edit Controls"; font.pixelSize: 12; font.weight: Font.Medium }
            MouseArea { id: ema; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Shell.closePopup(); Shell.openSettings("menubar"); } }
        }
    }
}
