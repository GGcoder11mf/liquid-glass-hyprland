pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property string sinkName: sink?.description || sink?.nickname || sink?.name || "No output"
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property string icon: muted || volume < 0.005 ? "volume_off" : volume < 0.34 ? "volume_mute" : volume < 0.67 ? "volume_down" : "volume_up"

    function setVolume(v: real): void {
        if (sink?.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)); }
    }
    function toggleMute(): void { if (sink?.audio) sink.audio.muted = !sink.audio.muted; }
    function toggleMic(): void { if (source?.audio) source.audio.muted = !source.audio.muted; }
    function setSink(n: PwNode): void { Pipewire.preferredDefaultAudioSink = n; }

    PwObjectTracker { objects: [root.sink, root.source, ...root.sinks] }

    // volume keys go through here so the HUD shows: ipc call audio step 5 | ipc call audio mute
    IpcHandler {
        target: "audio"
        function step(pct: int): void {
            root.setVolume(Math.round((root.volume + pct / 100) * 100) / 100);
            Shell.hud("volume");
        }
        function mute(): void { root.toggleMute(); Shell.hud("volume"); }
        function mic(): void { root.toggleMic(); Shell.hud("mic"); }
    }
}
