import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pam
import qs.services
import qs.widgets

// The lock screen. It draws the very same wallpaper (and clock) as the desktop, so locking makes the windows,
// Dock and menu bar melt into the wallpaper and unlocking lets them come back: the picture never changes.
//
// Safety: the session is locked by the compositor (ext-session-lock) from the first frame. Hyprland only
// renders the desktop under this surface (misc.session_lock_xray) while one of the two short animations
// runs; in between it is off, so nothing but the lock screen can be shown even if this process dies.
// scripts/lock-guard.sh watches the shell meanwhile and starts hyprlock if it crashes or hangs.
Scope {
    id: root
    property bool leaving: false
    property bool busy: false
    property string message: ""
    property int fails: 0
    property string secret: ""
    signal shake()

    property string flag: ""                 // one per lock; it goes once the lock is properly over, and the guard with it
    readonly property int inMs: Prefs.reduceMotion ? 1 : 460
    readonly property int outMs: Prefs.reduceMotion ? 1 : 520

    function xray(on: bool): void { Quickshell.execDetached(["hyprctl", "eval", `hl.config({ misc = { session_lock_xray = ${on} } })`]); }

    function lockNow(instant: bool): void {
        if (lock.locked) return;
        Shell.closeAll(); Shell.widgetEdit = false; Shell.settingsOpen = false;
        leaving = false; busy = false; message = ""; fails = 0; secret = "";
        Shell.locked = true;
        if (instant) { Shell.lockT = 1; Shell.wallT = Prefs.reduceMotion ? 0 : 1; lock.locked = true; Qt.callLater(rest); }
        else { xray(true); inDelay.restart(); }
        flag = Quickshell.env("XDG_RUNTIME_DIR") + "/macos-locked-" + Quickshell.env("WAYLAND_DISPLAY") + "-" + Date.now();
        Quickshell.execDetached([Wall.rice + "/scripts/lock-guard.sh", String(Quickshell.processId), flag]);
    }
    Timer { id: inDelay; interval: 40; onTriggered: { lock.locked = true; anim.from = Shell.lockT; anim.to = 1; anim.duration = root.inMs; anim.restart(); root.drift(1, 900); } }

    FileView { id: ownPam; path: "/etc/pam.d/liquid-glass"; blockLoading: true; printErrors: false }

    // Started locked: this is the login screen (login/session). The note stays until the right password,
    // so a shell that crashes and comes back is locked again.
    property bool fresh: false
    readonly property string note: Quickshell.env("XDG_RUNTIME_DIR") + "/macos-start-locked-" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    FileView { id: noteFile; path: root.note; blockLoading: true; printErrors: false }
    Component.onCompleted: { noteFile.text(); if (noteFile.loaded) { fresh = true; lockNow(true); } }

    function submit(text: string): void {
        if (busy || leaving || text === "") return;
        secret = text; busy = true; message = "";
        if (!pam.start()) { busy = false; message = "Authentication is unavailable"; }
    }
    PamContext {
        id: pam
        // the same rules as a text login; the first one also opens the keyring (login/pam)
        config: ownPam.text() !== "" ? "liquid-glass" : "hyprlock"
        onPamMessage: { if (responseRequired) respond(root.secret); else if (messageIsError || message) root.message = message; }
        onCompleted: result => {
            root.secret = ""; root.busy = false;
            if (result === PamResult.Success) root.unlock();
            else { root.fails++; if (!root.message) root.message = result === PamResult.MaxTries ? "Too many attempts. Try again later." : "Incorrect password"; root.shake(); }
        }
        onError: e => { root.secret = ""; root.busy = false; root.message = "Authentication error"; root.shake(); }
    }
    function unlock(): void {
        if (leaving) return;
        leaving = true; ownNote();
        Shell.away = false; Shell.lockT = 0.97;          // Dock, menu bar and widgets are made now, while nothing moves yet
        xray(true);
        outDelay.restart();
    }
    function ownNote(): void { if (fresh) Quickshell.execDetached(["rm", "-f", note]); }
    Timer { id: outDelay; interval: 140; onTriggered: { anim.from = Shell.lockT; anim.to = 0; anim.duration = root.outMs; anim.restart(); root.drift(0, 950); } }

    function drift(to: real, ms: int): void { glide.stop(); if (Prefs.reduceMotion) { Shell.wallT = 0; return; } glide.from = Shell.wallT; glide.to = to; glide.duration = ms; glide.start(); }
    NumberAnimation { id: glide; target: Shell; property: "wallT"; easing.type: Easing.OutCubic; onFinished: { if (root.leaving) { if (Shell.lockT < 0.01) root.release(); } else if (lock.locked) root.rest(); } }
    function rest(): void { Shell.away = true; gc(); }       // tidied up now, so it doesn't happen while unlocking
    // Taking the lock surface down holds the shell up for a tenth of a second, so it waits until everything stands still.
    function release(): void { if (!lock.locked) return; lock.locked = false; Shell.locked = false; fresh = false; xray(false); Quickshell.execDetached(["rm", "-f", flag]); }
    NumberAnimation {
        id: anim
        target: Shell; property: "lockT"
        easing.type: Easing.InOutCubic
        onFinished: {
            if (Shell.lockT > 0.5) { root.xray(false); if (!glide.running) root.rest(); } else if (!glide.running) root.release();
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lockNow(false); }
        function instant(): void { root.lockNow(true); }
        function state(): string { return lock.locked ? (lock.secure ? "locked" : "locking") : "unlocked"; }
    }

    WlSessionLock {
        id: lock
        WlSessionLockSurface {
            id: surf
            color: "transparent"
            LockView { anchors.fill: parent; lockRoot: root; screenName: surf.screen?.name ?? "" }
        }
    }
}
