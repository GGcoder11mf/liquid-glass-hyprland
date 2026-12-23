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

    readonly property string flag: Quickshell.env("XDG_RUNTIME_DIR") + "/macos-locked-" + Quickshell.env("WAYLAND_DISPLAY")
    readonly property int inMs: Prefs.reduceMotion ? 1 : 460
    readonly property int outMs: Prefs.reduceMotion ? 1 : 520

    function xray(on: bool): void { Quickshell.execDetached(["hyprctl", "eval", `hl.config({ misc = { session_lock_xray = ${on} } })`]); }

    function lockNow(instant: bool): void {
        if (lock.locked) return;
        Shell.closeAll(); Shell.widgetEdit = false; Shell.settingsOpen = false;
        leaving = false; busy = false; message = ""; fails = 0; secret = "";
        Shell.locked = true;
        if (instant) { Shell.lockT = 1; lock.locked = true; }
        else { xray(true); inDelay.restart(); }
        Quickshell.execDetached([Wall.rice + "/scripts/lock-guard.sh", String(Quickshell.processId), flag]);
    }
    Timer { id: inDelay; interval: 40; onTriggered: { lock.locked = true; anim.from = Shell.lockT; anim.to = 1; anim.duration = root.inMs; anim.restart(); } }

    function submit(text: string): void {
        if (busy || leaving || text === "") return;
        secret = text; busy = true; message = "";
        if (!pam.start()) { busy = false; message = "Authentication is unavailable"; }
    }
    PamContext {
        id: pam
        config: "hyprlock"                    // same rules as hyprlock: /etc/pam.d/hyprlock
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
        leaving = true;
        xray(true);
        outDelay.restart();
    }
    Timer { id: outDelay; interval: 140; onTriggered: { anim.from = 1; anim.to = 0; anim.duration = root.outMs; anim.restart(); } }

    NumberAnimation {
        id: anim
        target: Shell; property: "lockT"
        easing.type: Easing.InOutCubic
        onFinished: {
            if (Shell.lockT < 0.5) { lock.locked = false; Shell.locked = false; }
            root.xray(false);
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
