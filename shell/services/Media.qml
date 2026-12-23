pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// The "current" player: the one playing, else the last one that played.
Singleton {
    id: root
    readonly property var players: Mpris.players.values
    property MprisPlayer last: null
    readonly property MprisPlayer player: players.find(p => p.isPlaying) ?? (players.includes(last) ? last : null) ?? players[0] ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || "Not Playing"
    readonly property string artist: player?.trackArtist || player?.identity || ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.length ?? 0
    property real position: 0

    onPlayingChanged: if (playing) last = player
    Timer {
        interval: 1000; repeat: true
        running: root.player !== null
        triggeredOnStart: true
        onTriggered: root.position = root.player?.position ?? 0
    }
    function toggle(): void { player?.togglePlaying(); }
    function next(): void { player?.next(); }
    function prev(): void { player?.previous(); }
    function fmt(s: real): string {
        s = Math.max(0, Math.floor(s));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    IpcHandler {
        target: "media"
        function toggle(): void { root.toggle(); }
        function next(): void { root.next(); }
        function prev(): void { root.prev(); }
    }
}
