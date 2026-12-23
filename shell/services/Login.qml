pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Keeps the login screen (login/, an SDDM theme) showing the same picture and clock as the desktop.
// It runs before anybody is logged in and can't look into a home folder, so the desktop leaves it what it needs in
// one public folder, which login/install.sh creates. Without that folder this does nothing.
Singleton {
    id: root
    readonly property string dir: Quickshell.env("MACOS_LOGIN_DIR") || (Quickshell.env("MACOS_TEST") === "1" ? "" : "/var/lib/liquid-glass-login")
    property bool ready: false
    property var view: null                  // the desktop's WallView (modules/Background.qml)
    Process { id: probe; command: ["test", "-d", root.dir, "-a", "-w", root.dir]; onExited: code => root.ready = code === 0 }
    Timer { interval: 4000; running: root.dir !== ""; onTriggered: probe.running = true }
    // anything that changes the look; the picture is taken once things have been still for a while
    readonly property string key: [Wall.kind, Wall.image, Wall.mask, Wall.depthMode, Wall.depthCut, Wall.layered, Wall.lightTop, Wall.kind === "hills" ? Math.floor(Wall.hour) : 0, Clocks.deskBox, Prefs.clockFace, Prefs.clockStyle, Prefs.clockColor, Prefs.clockFont,
        Prefs.clockWeight, Prefs.clockSize, Prefs.clockWide, Prefs.clockStretch, Prefs.clockShowDate, Prefs.clockShowSecs, Prefs.clock24h, Prefs.desktopClock, Prefs.wallFit, Prefs.accent, Prefs.dark, Prefs.glassBulb, Prefs.glassRefraction, Prefs.glassAberration, Prefs.reduceTransparency].join("|")
    onKeyChanged: if (ready) soon.restart()
    onReadyChanged: if (ready) soon.restart()
    Timer { id: soon; interval: 5000; onTriggered: root.save() }
    function save(): void {
        const v = view;
        if (!ready || !v || !v.ready || Clocks.moving) return;
        const c = v.clockItem, b = c.block, layered = Wall.layered && c.visible;
        const q = x => `"${String(x).replace(/["\\\n]/g, "")}"`;
        const o = { user: Quickshell.env("USER"), layered: layered, faint: c.frontT < 0.9, lightTop: Wall.lightTop, tint: Wall.timeTint,
            clockPos: "free", clockDX: ((b.x + b.width / 2) / v.width).toFixed(5), clockDY: ((b.y + b.height / 2) / v.height).toFixed(5), clockSize: (Prefs.clockSize * c.fit).toFixed(4) };
        if (!Prefs.desktopClock) { o.clockPos = "auto"; o.clockSize = Prefs.clockSize; }
        for (const k of ["clock24h", "clockFace", "clockStyle", "clockColor", "clockFont", "clockWeight", "clockWide", "clockStretch", "clockShowSecs", "clockShowDate", "dark", "accent", "reduceMotion", "reduceTransparency", "glassBulb", "glassRefraction", "glassAberration"]) o[k] = Prefs[k];
        const conf = "[General]\n" + Object.keys(o).map(k => k + "=" + q(o[k])).join("\n") + "\n";
        const done = () => Quickshell.execDetached(["sh", "-c", 'cd "$1" || exit; [ -f .front.png ] && mv .front.png front.png; mv .back.png back.png; [ -f "$HOME/.face" ] && cp -L "$HOME/.face" .avatar && mv .avatar avatar; printf %s "$2" > .conf && mv .conf theme.conf.user; chmod 644 *', "sh", dir, conf]);
        v.backItem.grabToImage(r => {
            r.saveToFile(dir + "/.back.png");
            if (layered) v.frontItem.grabToImage(f => { f.saveToFile(dir + "/.front.png"); done(); });
            else done();
        });
    }
    IpcHandler { target: "login"; function save(): string { root.save(); return root.ready ? root.dir : "not installed"; } }
}
