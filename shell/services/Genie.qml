pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

// Which windows are flying into or out of the Dock right now. modules/Genie.qml draws them.
Singleton {
    id: root
    property var flights: []                 // { addr, win, x, y, w, h, back }
    property var slots: ({})                 // address → centre of its place in the Dock (modules/Dock.qml), screen pixels
    // where each app sits in the Dock, for windows opening and closing (plugins/liquidglass, part 5): "class=x,y;…"
    property string icons: ""
    onIconsChanged: tellIcons.restart()
    Timer { id: tellIcons; interval: 60; onTriggered: Shell.hypr(`if hl.plugin.liquidglass and hl.plugin.liquidglass.icons then hl.plugin.liquidglass.icons(${JSON.stringify(root.icons)}) end`) }
    function keys(id: string): var {          // every window class that may belong to an app
        const e = Apps.entry(id), out = [id, id.split(".").pop(), e?.startupClass ?? "", ...Windows.forApp(id).map(t => Windows.cls(t))];
        if (id === "settings") out.push("org.quickshell");
        return out.map(k => k.toLowerCase()).filter((k, i, a) => k && !/[=;,]/.test(k) && a.indexOf(k) === i);
    }
    // the next window of this app comes out of a point on the screen (a Launchpad icon)
    function openFrom(id: string, x: real, y: real): void {
        Shell.hypr(`if hl.plugin.liquidglass and hl.plugin.liquidglass.from then for _, k in ipairs({ ${keys(id).map(k => JSON.stringify(k)).join(", ")} }) do hl.plugin.liquidglass.from(k, ${Math.round(x)}, ${Math.round(y)}) end end`);
    }
    property real trashX: -1                 // where the next minimised window will land: just left of the Trash
    property real dockY: 0
    property var last: ({})                  // address → [x, y, w, h] when it was minimised
    readonly property bool on: Prefs.minimizeEffect !== "off" && !Prefs.reduceMotion && !Prefs.dockAutohide
    function flying(addr: string): bool { return flights.some(f => f.addr === addr); }
    function park(addr: string): void { Hyprland.dispatch(`hl.dsp.window.move({ window = "address:0x${addr}", workspace = "special:minimized", follow = false })`); }
    function anim(addr: string, yes: bool): void { Hyprland.dispatch(`hl.dsp.window.set_prop({ window = "address:0x${addr}", prop = "no_anim", value = "${yes ? 0 : 1}" })`); }
    function minimize(addr: string, x: real, y: real, w: real, h: real): void {
        if (flying(addr)) return;
        const t = Windows.all.find(o => o.address === addr);
        last[addr] = [x, y, w, h];
        if (!t || !on || !(w > 0)) { park(addr); return; }
        flights = flights.concat([{ addr: addr, win: t, x: x, y: y, w: w, h: h, back: false }]);
    }
    // true: the effect takes care of it
    function restore(t: var): bool {
        const g = last[t.address];
        if (!on || !g || Windows.wsName(t) !== "special:minimized" || flying(t.address)) return false;
        flights = flights.concat([{ addr: t.address, win: t, x: g[0], y: g[1], w: g[2], h: g[3], back: true }]);
        return true;
    }
    function done(addr: string): void { flights = flights.filter(f => f.addr !== addr); }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name !== "custom" || !e.data.startsWith("macos-minimize,")) return;
            const p = e.data.split(",");
            root.minimize(p[1].replace(/^0x/, ""), Number(p[2]), Number(p[3]), Number(p[4]), Number(p[5]));
        }
    }
}
