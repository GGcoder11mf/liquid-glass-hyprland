import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Volume and microphone (macOS Tahoe): a wide pane that flows out of the speaker symbol in the menu bar, names the device
// and has a slider that can be dragged, with a mark for every sixteenth. It stays while the pointer is on it.
GlassHost {
    id: hud
    name: "hud"; uid: 45
    property string kind: "volume"
    readonly property bool mic: kind === "mic"
    property bool on: false
    shown: on && Shell.popup === "" && !Shell.locked
    keys: WlrKeyboardFocus.None
    radius: 24
    readonly property real sw: screen?.width ?? 1920
    readonly property real w: 306
    readonly property real wx: Shell.hudX < 0 ? sw - w - Theme.gap : Math.round(Math.max(Theme.gap, Math.min(sw - w - Theme.gap, Shell.hudX - w / 2)))
    want: Qt.rect(wx, Theme.barHeight + 4, w, 76)
    origin: Shell.hudX < 0 ? 0.8 : Math.max(0, Math.min(1, (Shell.hudX - wx) / w))
    onShownChanged: Shell.hudOn = shown && !mic

    Connections {
        target: Shell
        function onHud(k: string): void { if (k === "mic" && Prefs.island && Prefs.islandEvents) return; hud.kind = k; hud.on = true; hide.restart(); }
    }
    Timer { id: hide; interval: 1600; running: hud.on && !sl.dragging && !over.hovered; onTriggered: hud.on = false }

    Item {
        anchors.fill: parent
        HoverHandler { id: over }
        Txt {
            x: 19; y: 12; width: parent.width - 38
            text: hud.mic ? Audio.source ? Audio.nice(Audio.source) : "Microphone" : Audio.sinkName
            font.pixelSize: 13; font.weight: Font.DemiBold
        }
        Slider {
            id: sl
            x: 17; y: 33; width: parent.width - 34
            icon: hud.mic ? "mic_off" : Audio.muted ? "volume_off" : "volume_mute"; iconMax: hud.mic ? "mic" : "volume_up"
            value: hud.mic ? (Audio.micMuted ? 0 : Audio.micVolume) : Audio.muted ? 0 : Audio.volume
            onMoved: v => {
                if (!hud.mic) { if (Audio.muted) Audio.toggleMute(); Audio.setVolume(v); }
                else if (Audio.source?.audio) { if (Audio.micMuted) Audio.toggleMic(); Audio.source.audio.volume = v; }
            }
        }
        Repeater {
            model: 15
            Rectangle {
                required property int index
                x: sl.x + sl.x0 + (sl.x1 - sl.x0) * (index + 1) / 16 - 1.25; y: 57
                width: 2.5; height: 2.5; radius: 1.25; color: Theme.text; opacity: 0.45
            }
        }
    }
}
