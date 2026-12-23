import QtQuick
import Quickshell.Services.Pipewire
import qs.services
import qs.widgets

Column {
    spacing: 22
    Group {
        title: "Output"
        SSlider { label: "Output volume"; value: Audio.volume; from: 0; to: 1; step: 0.01; fmt: v => Math.round(v * 100) + "%"; onMoved: v => Audio.setVolume(v) }
        SToggle { label: "Mute"; checked: Audio.muted; onToggled: Audio.toggleMute() }
        Repeater {
            model: Audio.sinks
            SRow {
                required property var modelData
                label: modelData.description || modelData.nickname || modelData.name
                sub: modelData.name.startsWith("bluez") ? "Bluetooth" : modelData.name.includes("hdmi") ? "HDMI" : modelData.name.includes("usb") ? "USB" : "Built-in"
                icon: modelData.name.startsWith("bluez") ? "headphones" : modelData.name.includes("hdmi") ? "tv" : "speaker"
                iconColor: "#8e8e93"
                Sym { visible: Audio.sink === parent.modelData; text: "check"; size: 18; color: Theme.accent }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Audio.setSink(parent.modelData) }
            }
        }
    }
    Group {
        title: "Input"
        SSlider { label: "Input volume"; value: Audio.micVolume; from: 0; to: 1; step: 0.01; fmt: v => Math.round(v * 100) + "%"; onMoved: v => { if (Audio.source?.audio) Audio.source.audio.volume = v; } }
        SToggle { label: "Mute microphone"; checked: Audio.micMuted; onToggled: Audio.toggleMic() }
        Repeater {
            model: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio && !(n.name ?? "").includes(".monitor"))
            SRow {
                required property var modelData
                label: modelData.description || modelData.nickname || modelData.name
                icon: "mic"; iconColor: "#8e8e93"
                Sym { visible: Audio.source === parent.modelData; text: "check"; size: 18; color: Theme.accent }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Pipewire.preferredDefaultAudioSource = parent.modelData }
            }
        }
    }
    Group {
        SRow { label: "Advanced mixer"; sub: "Per-app volume, profiles and routing"; SButton { text: "Open…"; onClicked: Shell.run("pwvucontrol") } }
    }
}
