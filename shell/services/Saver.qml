pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screen saver's state: hypridle starts it (HyprSync.writeIdle), any key or movement ends it. It has one clock, so the
// picture goes on without a jump when the screen is locked meanwhile.
Singleton {
    id: root
    readonly property var kinds: [{ id: "silk", name: "Silk" }, { id: "drops", name: "Liquid Drops" }, { id: "hills", name: "Glass Hills" }, { id: "flip", name: "Flip Clock" }, { id: "photos", name: "Photos" }]
    property bool on: false
    property real show: on ? 1 : 0           // 0 … 1, for both places that draw it
    Behavior on show { NumberAnimation { duration: root.on ? 1400 : 420; easing.type: Easing.InOutQuad } }
    property string kind: "silk"
    property real t: 0
    property int previews: 0                 // visible previews in System Settings
    property real hour: 12
    property int seed: 0
    property date date: new Date()
    readonly property bool moving: show > 0 || previews > 0
    FrameAnimation { running: root.moving && !Prefs.reduceMotion; onTriggered: root.t += Math.min(frameTime, 0.05) }
    Timer { interval: 1000; repeat: true; running: root.moving; triggeredOnStart: true; onTriggered: root.date = new Date() }
    function start(): void {
        if (on || Windows.fullscreen && !Shell.locked) return;
        Shell.closeAll();
        const d = new Date(); hour = d.getHours() + d.getMinutes() / 60; seed = Math.floor(Math.random() * 500); t = kindTime();
        kind = Prefs.saver === "random" ? kinds[Math.floor(Math.random() * kinds.length)].id : Prefs.saver;
        on = true;
    }
    function kindTime(): real { return Prefs.saver === "silk" || Prefs.saver === "drops" ? 20 + Math.random() * 400 : 0; }      // never the same picture twice
    function stop(): void { on = false; }
    IpcHandler { target: "saver"; function start(): void { root.start(); } function stop(): void { root.stop(); } function state(): string { return root.on ? root.kind : "off"; } }
}
