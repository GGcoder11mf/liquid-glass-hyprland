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
    readonly property string sinkName: sink ? nice(sink) : "No output"
    // what a person would call it: the screen for HDMI, no chip numbers or "Analog Stereo"
    function nice(n: var): string {
        const id = n?.name ?? "", d = n?.description || n?.nickname || id;
        if (id.startsWith("alsa_") && /hdmi|displayport/i.test(id)) {
            const s = Quickshell.screens;
            return s.length === 1 && s[0].model ? s[0].model + " Speakers" : "Display Speakers";
        }
        const cut = d.replace(/ (Analog|Digital|Pro|Mono)( (Stereo|Surround|Mono|Audio|Input|Output).*)?$/, "");
        if (/^(Built-in Audio|.*(High Definition Audio|HD Audio).*)$/.test(cut)) return id.startsWith("alsa_input") ? "Built-in Microphone" : "Built-in Speakers";
        return cut || d;
    }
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
