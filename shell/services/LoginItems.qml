pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Apps that open at login (Prefs.loginItems: desktop ids), once per session and not before the screen is unlocked. Programs that
// put themselves into ~/.config/autostart are listed too, but only start when they are switched on here.
Singleton {
    id: root
    property var own: []                     // [{ id, name }] of ~/.config/autostart
    function has(id: string): bool { return Prefs.loginItems.includes(id); }
    function set(id: string, on: bool): void { Prefs.loginItems = Prefs.loginItems.filter(x => x !== id).concat(on ? [id] : []); }
    readonly property var list: {
        const seen = {}, out = [];
        for (const id of Prefs.loginItems) { seen[id] = 1; const e = DesktopEntries.byId(id), o = own.find(x => x.id === id); if (e || o) out.push({ id: id, name: e ? Apps.label(e) : o.name, icon: e ? Quickshell.iconPath(e.icon, true) : "", on: true, self: !!o }); }
        for (const o of own) if (!seen[o.id]) { const e = DesktopEntries.byId(o.id); out.push({ id: o.id, name: e ? Apps.label(e) : o.name, icon: e ? Quickshell.iconPath(e.icon, true) : "", on: false, self: true }); }
        return out;
    }
    function read(): void { look.running = true; }
    Process {
        id: look
        running: true
        command: ["sh", "-c", 'for f in "${XDG_CONFIG_HOME:-$HOME/.config}"/autostart/*.desktop; do [ -e "$f" ] || continue; grep -q "^Hidden=true" "$f" && continue; printf "%s\\t%s\\n" "$(basename "$f" .desktop)" "$(sed -n "s/^Name=//p" "$f" | head -1)"; done']
        stdout: StdioCollector { onStreamFinished: root.own = text.trim() ? text.trim().split("\n").map(l => ({ id: l.split("\t")[0], name: l.split("\t")[1] || l.split("\t")[0] })) : [] }
    }
    // the mark is kept beside Hyprland's own socket, so it goes with the session; a restarted shell finds it and starts nothing
    readonly property bool ready: Prefs.loaded && Shell.lockT < 0.01
    property bool done: false
    onReadyChanged: if (ready && !done) { done = true; wait.start(); }
    Component.onCompleted: if (ready && !done) { done = true; wait.start(); }
    Timer { id: wait; interval: 1500; onTriggered: first.running = true }
    Process {
        id: first
        command: ["sh", "-c", 'd="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE"; [ -d "$d" ] && [ ! -e "$d/macos-login-items" ] && [ $(($(date +%s) - $(stat -c %Y "$d/hyprland.lock" 2>/dev/null || stat -c %Y "$d"))) -lt 600 ] && : > "$d/macos-login-items" && echo go']
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "go") { for (const id of Prefs.loginItems) root.open(id); Chains.fire("login", ""); } }
    }
    function open(id: string): void {
        const e = DesktopEntries.byId(id);
        if (e && !own.some(o => o.id === id)) Apps.launch(e);
        else Quickshell.execDetached(["sh", "-c", 'exec gio launch "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/$1.desktop"', "open", id]);      // with the options the app chose for itself, such as --background
    }
}
