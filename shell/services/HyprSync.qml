pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Pushes the compositor-side preferences (glass, windows, input, titlebars, Night Shift, idle) into
// Hyprland live, and again after every config reload (Hyprland resets runtime values on reload).
Singleton {
    id: root
    readonly property string rice: Quickshell.env("HOME") + "/.config/hypr/rices/macos"
    readonly property string state: Prefs.stateDir

    readonly property var hyprKeys: ["glassStyle", "glassTint", "glassClarity", "glassPanelClarity", "glassWindowClarity", "glassRefraction", "glassBulb", "glassAberration", "glassBlur",
        "reduceTransparency", "reduceMotion", "tiling", "rounding", "borders", "shadows", "inactiveOpacity", "dimInactive", "gapsIn",
        "gapsOut", "animations", "animSpeed", "focusFollowsMouse", "focusAlone", "keepSizes", "glassButtons", "snap", "titlebars", "titlebarHeight", "titlebarIconsOnHover",
        "titlebarCenter", "nightShift", "nightShiftWarmth", "kbLayout", "kbVariant", "repeatRate", "repeatDelay", "numlock",
        "mouseSensitivity", "mouseAccel", "mouseNatural", "tpNatural", "tapToClick", "tpScroll", "mouseScroll", "dark", "colorFilter", "colorFilterAmount", "invertColors", "stickyKeys", "zoomKeys"]
    readonly property var idleKeys: ["saverAfter", "lockAfter", "screenOffAfter", "sleepAfter", "lockOnSleep"]

    function q(s: string): string { return JSON.stringify(String(s)); }      // Lua-safe string literal
    function n(v: real): string { return Number(v).toFixed(3); }

    // rows of a 3x4 matrix on the colours. For colour blindness: what the eye can't tell apart (Machado 2009) is moved into
    // the colours it can.
    function colorMatrix(warm: real, filter: string, amount: real, invert: bool): var {
        const I = [[1, 0, 0], [0, 1, 0], [0, 0, 1]], mul = (A, B) => A.map(r => [0, 1, 2].map(k => r[0] * B[0][k] + r[1] * B[1][k] + r[2] * B[2][k]));
        const sims = {
            protan: [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
            deutan: [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
            tritan: [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]] };
        let m = I;
        if (filter === "gray") m = [0, 1, 2].map(() => [0.2126, 0.7152, 0.0722]);
        else if (sims[filter]) {
            const move = filter === "tritan" ? [[1, 0, 0.7], [0, 1, 0.7], [0, 0, 0]] : [[0, 0, 0], [0.7, 1, 0], [0.7, 0, 1]];
            const add = mul(move, I.map((r, i) => r.map((v, k) => v - sims[filter][i][k])));
            m = I.map((r, i) => r.map((v, k) => v + add[i][k]));
        }
        m = I.map((r, i) => r.map((v, k) => v + (m[i][k] - v) * amount));
        let o = m.map(r => [r[0], r[1], r[2], 0]);
        if (invert) o = o.map(r => [-r[0], -r[1], -r[2], 1]);
        const g = [1, 1 - 0.32 * warm, 1 - 0.66 * warm];
        return o.map((r, i) => r.map(v => v * g[i]));
    }

    function apply(): void {
        const P = Prefs;
        const solid = P.reduceTransparency;
        // Night Shift, colour filters and inverted colours are one matrix, in a shader file per combination (Hyprland
        // caches shaders by path)
        let shader = "";
        const w = P.nightShift ? Math.round(P.nightShiftWarmth * 100) : 0, f = P.colorFilter, a = Math.round(P.colorFilterAmount * 20) / 20;
        if (w || f || P.invertColors) {
            shader = `${state}/screen-${w}-${f || "none"}-${Math.round(a * 100)}${P.invertColors ? "-inverted" : ""}.glsl`;
            if (nsDone !== shader) {
                const m = colorMatrix(w / 100, f, a, P.invertColors);
                nsFile.path = shader;
                nsFile.setText(`#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(clamp(vec3(${m.map(r => `dot(c.rgb, vec3(${n(r[0])}, ${n(r[1])}, ${n(r[2])})) + ${n(r[3])}`).join(",\n        ")}), 0.0, 1.0), c.a);
}
`);
                shader = "";      // onSaved comes back here
            }
        }
        const lua = `
hl.config({
  general = { gaps_in = ${P.gapsIn}, gaps_out = ${P.gapsOut}, border_size = ${P.borders ? 1 : 0}, snap = { enabled = ${P.snap} } },
  decoration = {
    rounding = ${P.rounding}, inactive_opacity = ${n(P.inactiveOpacity)}, dim_inactive = ${P.dimInactive}, dim_strength = 0.12,
    shadow = { enabled = ${P.shadows} },
    blur = { size = ${solid ? 10 : P.glassBlur}, passes = ${solid ? 3 : 2},
      acrylic = { refraction = ${n(P.glassRefraction)}, bulb = ${n(P.glassBulb)}, clarity = ${n(solid ? 0 : P.glassWindowClarity)}, aberration = ${n(P.glassAberration)},
        tint = ${q(Theme.dark ? "rgba(1c1c1e0a)" : "rgba(f5f5f70a)")} } },   -- the lens shader reads the appearance from this
    screen_shader = ${q(shader)},
  },
  animations = { enabled = ${P.animations} },
  input = {
    kb_layout = ${q(P.kbLayout || "us")}, kb_variant = ${q(P.kbVariant)}, repeat_rate = ${P.repeatRate}, repeat_delay = ${P.repeatDelay},
    numlock_by_default = ${P.numlock}, sensitivity = ${n(P.mouseSensitivity)}, accel_profile = ${q(P.mouseAccel ? "adaptive" : "flat")},
    natural_scroll = ${P.mouseNatural}, scroll_factor = ${n(P.mouseScroll)}, follow_mouse = ${P.focusFollowsMouse ? 1 : 2},
    touchpad = { natural_scroll = ${P.tpNatural}, tap_to_click = ${P.tapToClick}, scroll_factor = ${n(P.tpScroll)} },
  },
})
-- per-material lens clarity (liquidglass plugin); harmless if the plugin isn't loaded
pcall(hl.config, { plugin = { liquidglass = {
  clear_clarity = ${n(solid ? 0 : P.glassClarity + (Math.min(P.glassClarity, 0.4) - P.glassClarity) * P.glassTint)},
  focus_alone = ${P.focusAlone},
  keep_sizes = ${P.keepSizes},
  panel_clarity = ${n(solid ? 0 : P.glassPanelClarity * (1 - P.glassTint))},
} } })
MAC.set_anim_speed(${n(P.animSpeed)}, ${P.reduceMotion})
if hl.plugin.liquidglass and hl.plugin.liquidglass.icons then hl.plugin.liquidglass.icons(${q(Genie.icons)}) end
MAC.set_tiling(${P.tiling})
MAC.zoom_keys = ${P.zoomKeys}
if hl.plugin.liquidglass and hl.plugin.liquidglass.sticky then hl.plugin.liquidglass.sticky(${P.stickyKeys}) end
MAC.bar_height = ${P.titlebars ? P.titlebarHeight : 0}
if hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = {
    enabled = ${P.titlebars}, bar_height = ${P.titlebarHeight}, icon_on_hover = ${P.titlebarIconsOnHover},
    bar_text_align = ${q(P.titlebarCenter ? "center" : "left")},
    bar_color = ${q(P.dark ? "rgba(26262acc)" : "rgba(ececefd9)")}, ["col.text"] = ${q(P.dark ? "rgba(ffffffd9)" : "rgba(000000cc)")},
  } } })
  pcall(hl.config, { plugin = { hyprbars = { glass_buttons = ${P.glassButtons} } } })
end`;
        Quickshell.execDetached(["hyprctl", "eval", lua]);
        Typer.sync();
    }

    // the pointer's size: for the compositor, and for programs that draw their own
    function pointer(): void {
        const z = String(Math.round(Prefs.pointerSize)), T = "WhiteSur-cursors";
        Quickshell.execDetached(["sh", "-c", 'hyprctl setcursor "$1" "$2"; hyprctl eval "hl.env(\'XCURSOR_SIZE\', \'$2\') hl.env(\'HYPRCURSOR_SIZE\', \'$2\')"; [ -n "$MACOS_TEST" ] || gsettings set org.gnome.desktop.interface cursor-size "$2"', "pointer", T, z]);
    }
    Connections { target: Prefs; enabled: Prefs.loaded; function onPointerSizeChanged(): void { pointerIn.restart(); } }
    Timer { id: pointerIn; interval: 80; onTriggered: root.pointer() }

    function writeIdle(): void {
        const P = Prefs;
        const lock = `${rice}/scripts/lock.sh`;
        let c = `# generated by the macOS shell from System Settings › Lock Screen — edits are overwritten
general {
    lock_cmd = ${lock}
    ${P.lockOnSleep ? `before_sleep_cmd = ${lock} instant` : ""}
    after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'
    ignore_dbus_inhibit = false
}
`;
        if (P.saverAfter > 0) c += `listener {
    timeout = ${P.saverAfter * 60 - (P.saverAfter === P.lockAfter ? 2 : 0)}
    on-timeout = qs -p ${rice}/shell ipc call saver start
}
`;
        if (P.lockAfter > 0) c += `listener {
    timeout = ${P.lockAfter * 60}
    on-timeout = loginctl lock-session
}
`;
        if (P.screenOffAfter > 0) c += `listener {
    timeout = ${P.screenOffAfter * 60}
    on-timeout = hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'
    on-resume = hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'
}
`;
        if (P.sleepAfter > 0) c += `listener {
    timeout = ${P.sleepAfter * 60}
    on-timeout = systemctl suspend
}
`;
        idleFile.setText(c);
        idle.running = false;
        idleRestart.restart();
    }

    // lock screen variables (wallpaper, clock format, name) for hyprlock.conf
    function writeLock(): void {
        lockFile.setText(`# generated by the macOS shell — edits are overwritten
$wallpaper = ${Wall.current}
$timefmt = ${Prefs.clock24h ? "%H:%M" : "%-I:%M"}
$realname = ${Sys.userName || Quickshell.env("USER")}
`);
    }
    FileView { id: lockFile; path: root.rice + "/generated/hyprlock-vars.conf"; printErrors: false }
    Connections { target: Wall; function onCurrentChanged(): void { root.writeLock(); } }
    Connections { target: Prefs; function onClock24hChanged(): void { root.writeLock(); } }
    Connections { target: Sys; function onUserNameChanged(): void { root.writeLock(); } }

    Timer { id: debounce; interval: 120; onTriggered: root.apply() }
    Timer { id: idleDebounce; interval: 600; onTriggered: root.writeIdle() }
    // MACOS_TEST=1 (a nested test compositor): no idle daemon — its "loginctl lock-session" would lock the real session too
    Timer { id: idleRestart; interval: 300; onTriggered: idle.running = Quickshell.env("MACOS_TEST") !== "1" }

    // Hyprland is told about the shader only once the file is really there; otherwise it shows a red error bar
    property string nsDone: ""
    FileView {
        id: nsFile
        printErrors: false; preload: false
        onSaved: { root.nsDone = path; root.apply(); }
        onSaveFailed: console.warn("Screen colours: could not write " + path)
    }
    FileView { id: idleFile; path: root.rice + "/generated/hypridle.conf"; printErrors: false }
    // hypridle belongs to the shell: it restarts with the new timeouts whenever they change
    Process {
        id: idle
        command: ["hypridle", "-c", root.rice + "/generated/hypridle.conf"]
    }

    Connections {
        target: Theme
        function onDarkChanged(): void { if (Prefs.loaded) root.apply(); }
    }
    Connections {
        target: Prefs
        function onLoadedChanged(): void {
            if (!Prefs.loaded) return;
            Quickshell.execDetached(["mkdir", "-p", root.state, root.rice + "/generated"]);
            debounce.restart();
            idleDebounce.restart();
            root.writeLock();
            if (Prefs.pointerSize !== 24) root.pointer();
            for (const k of root.hyprKeys) Prefs[k + "Changed"].connect(debounce.restart);
            for (const k of root.idleKeys) Prefs[k + "Changed"].connect(idleDebounce.restart);
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e: HyprlandEvent): void {
            if (e.name === "configreloaded") { debounce.restart(); if (Prefs.pointerSize !== 24) pointerIn.restart(); }
        }
    }
}
