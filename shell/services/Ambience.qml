pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Background sounds: scripts/ambience.py makes and plays them; this only says what and how loud. No process while it is off.
Singleton {
    id: root
    readonly property var sounds: [{ id: "balanced", name: "Balanced Noise" }, { id: "bright", name: "Bright Noise" }, { id: "dark", name: "Dark Noise" }, { id: "rain", name: "Rain" }, { id: "ocean", name: "Ocean" }, { id: "stream", name: "Stream" }, { id: "night", name: "Night" }, { id: "fire", name: "Fire" }]
    function label(id: string): string { return sounds.find(s => s.id === id)?.name ?? ""; }
    // Media.playing is the last player only; its own silence between two songs should not let the rain in
    readonly property bool wanted: Prefs.loaded && Prefs.ambience && !(Prefs.ambiencePause && hold)
    property bool hold: false
    Connections { target: Media; function onPlayingChanged(): void { if (Media.playing) root.hold = true; else back.restart(); } }
    Timer { id: back; interval: 2500; onTriggered: root.hold = Media.playing }
    Component.onCompleted: hold = Media.playing
    onWantedChanged: { if (wanted) { ending.stop(); if (p.running) p.write("q\n"); again.restart(); } else if (p.running) p.write("q\n"); }
    Timer { id: again; interval: 60; onTriggered: { if (!root.wanted) return; if (p.running) { ending.restart(); return; } p.command = ["python3", "-I", Quickshell.shellPath("../scripts/ambience.py"), "play", Prefs.ambienceSound, root.level(Prefs.ambienceVolume)]; p.running = true; } }
    Timer { id: ending; interval: 200; onTriggered: again.restart() }
    function level(v: real): string { return (v * v * 2).toFixed(3); }           // by ear, not by numbers
    Process { id: p; stdinEnabled: true }
    Connections {
        target: Prefs
        function onAmbienceSoundChanged(): void { if (p.running) p.write("s " + Prefs.ambienceSound + "\n"); }
        function onAmbienceVolumeChanged(): void { if (p.running) p.write("v " + root.level(Prefs.ambienceVolume) + "\n"); }
    }
}
