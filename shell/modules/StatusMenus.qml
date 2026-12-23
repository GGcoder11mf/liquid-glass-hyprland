import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// Status-item menus: Wi-Fi/network, Bluetooth, Sound, Now Playing. Each is a Popover (own glass surface).
Scope {
    // ── Network ──
    Popover {
        id: net
        name: "network"
        anchorX: Shell.popupX
        implicitWidth: 300
        radius: Theme.radiusMenu + 2
        onShownChanged: if (shown && Net.wifiOn) Net.scan()

        Column {
            x: Theme.menuPad; y: Theme.menuPad
            width: parent.width - 2 * Theme.menuPad
            bottomPadding: Theme.menuPad

            Header {
                visible: Net.hasWifi
                title: "Wi-Fi"
                toggle: true
                checked: Net.wifiOn
                onToggled: v => { Net.setWifi(v); if (v) Net.scan(); }
            }
            Row2 {
                visible: Net.wired
                icon: "lan"
                active: true
                title: "Ethernet"
                subtitle: Net.wiredName || "Connected"
            }
            Sep { visible: Net.hasWifi && Net.wifiOn }
            Header { visible: Net.hasWifi && Net.wifiOn; small: true; title: Net.scanning && !Net.networks.length ? "Searching…" : "Networks" }
            Repeater {
                model: Net.wifiOn ? Net.networks : []
                Row2 {
                    required property var modelData
                    icon: modelData.signal > 66 ? "wifi" : modelData.signal > 33 ? "wifi_2_bar" : "wifi_1_bar"
                    active: modelData.active
                    title: modelData.ssid
                    trailing: modelData.secure ? "🔒" : ""
                    onClicked: modelData.active ? Net.disconnect() : Net.connect(modelData.ssid)
                }
            }
            Sep {}
            LinkRow { text: "Network Settings…"; onClicked: { Shell.closeAll(); Quickshell.execDetached(["foot", "-T", "Network", "nmtui"]); } }
        }
    }

    // ── Focus ──
    Popover {
        id: fo
        name: "focus"
        anchorX: Shell.popupX
        implicitWidth: 280
        radius: Theme.radiusMenu + 2
        property string more: ""
        onShownChanged: if (shown) more = Prefs.focus
        Column {
            x: Theme.menuPad; y: Theme.menuPad
            width: parent.width - 2 * Theme.menuPad
            bottomPadding: Theme.menuPad
            Header { title: "Focus" }
            Repeater {
                model: Focus.modes
                Column {
                    id: fr
                    required property var modelData
                    readonly property bool on: Prefs.focus === modelData.id
                    width: parent.width
                    Row2 {
                        icon: fr.modelData.icon; active: fr.on; title: fr.modelData.name; subtitle: fr.on ? Focus.sub : Focus.plan(fr.modelData)
                        onClicked: { if (fr.on) { Focus.set("", 0, "me"); fo.more = ""; } else { Focus.set(fr.modelData.id, 0, "me"); fo.more = fr.modelData.id; } }
                    }
                    Column {
                        width: parent.width; visible: fr.on && fo.more === fr.modelData.id && Prefs.focusBy !== "time"
                        Repeater {
                            model: [{ t: "For 1 hour", w: "hour" }].concat(Focus.now.getHours() < 18 ? [{ t: "Until this evening", w: "evening" }] : []).concat([{ t: "Until tomorrow morning", w: "morning" }])
                            Hover { required property var modelData; width: parent.width; height: 26; radius: 8; Txt { x: 42; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.t } onClicked: Focus.set(fr.modelData.id, Focus.later(modelData.w), "me") }
                        }
                    }
                }
            }
            Sep {}
            LinkRow { text: "Focus Settings…"; onClicked: Shell.openSettings("focus") }
        }
    }

    // ── Bluetooth ──
    Popover {
        name: "bluetooth"
        anchorX: Shell.popupX
        implicitWidth: 300
        radius: Theme.radiusMenu + 2
        Column {
            x: Theme.menuPad; y: Theme.menuPad
            width: parent.width - 2 * Theme.menuPad
            bottomPadding: Theme.menuPad
            Header { title: "Bluetooth"; toggle: true; checked: Bt.on; onToggled: Bt.toggle() }
            Sep { visible: Bt.on }
            Header { visible: Bt.on; small: true; title: Bt.devices.length ? "My Devices" : "No devices paired" }
            Repeater {
                model: Bt.on ? Bt.devices : []
                Row2 {
                    required property var modelData
                    icon: Bt.icon(modelData)
                    active: modelData.connected
                    title: modelData.name || modelData.deviceName
                    subtitle: Bt.busy(modelData) || (modelData.connected ? (modelData.batteryAvailable ? "Connected · " + Math.round(modelData.battery * 100) + " %" : "Connected") : "")
                    onClicked: Bt.press(modelData)
                }
            }
            Sep {}
            LinkRow { text: "Bluetooth Settings…"; onClicked: Shell.openSettings("bluetooth") }
        }
    }

    // ── Sound ──
    Popover {
        name: "sound"
        anchorX: Shell.popupX
        implicitWidth: 300
        radius: Theme.radiusMenu + 2
        Column {
            x: Theme.menuPad; y: Theme.menuPad
            width: parent.width - 2 * Theme.menuPad
            bottomPadding: Theme.menuPad
            Header { title: "Sound" }
            Item {
                width: parent.width; height: 36
                Slider {
                    x: 10; width: parent.width - 20
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Audio.icon
                    value: Audio.muted ? 0 : Audio.volume
                    onMoved: v => Audio.setVolume(v)
                }
            }
            Sep {}
            Header { small: true; title: "Output" }
            Repeater {
                model: Audio.sinks
                Row2 {
                    required property var modelData
                    icon: (modelData.name ?? "").startsWith("bluez") ? "headphones" : (modelData.description ?? "").includes("HDMI") ? "tv" : "speaker"
                    active: modelData === Audio.sink
                    title: Audio.nice(modelData)
                    onClicked: Audio.setSink(modelData)
                }
            }
            Sep {}
            LinkRow { text: "Sound Settings…"; onClicked: Shell.openSettings("sound") }
        }
    }

    // ── Now Playing ──
    Popover {
        name: "media"
        anchorX: Shell.popupX
        implicitWidth: 320
        Item {
            width: parent.width
            height: 156
            NowPlaying { anchors.fill: parent; anchors.margins: 14 }
        }
    }
}
