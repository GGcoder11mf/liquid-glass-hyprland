-- ╔═══════════════════════════════════════════════════════════╗
-- ║  KEYBINDS — Super plays the role of ⌘ Command.             ║
-- ║  Every bind has "Category › Description"; System Settings  ║
-- ║  › Keyboard lists them.                                     ║
-- ╚═══════════════════════════════════════════════════════════╝
local mod = "SUPER"
local function b(key, action, desc, flags)
    flags = flags or {}
    flags.description = desc
    hl.bind(key, action, flags)
end
local exec   = hl.dsp.exec_cmd
local global = function(n) return hl.dsp.global("macos:" .. n) end
local lua    = function(fn) return function() fn() end end
local L, LR, R = { locked = true }, { locked = true, repeating = true }, { repeating = true }
local S = MAC.scripts
local ipc = MAC.qs .. " ipc call "

local term    = "foot"
local files   = MAC.scripts .. "files.sh"
local browser = "zen-browser"

-- ── Spotlight, Launchpad, Mission Control ───────────────────
b(mod .. " + Space",          global("spotlight"),  "System › Spotlight search")
b(mod .. " + CTRL + Space",   global("emoji"),      "System › Emoji & Symbols")
b(mod .. " + period",         global("emoji"),      "System › Emoji & Symbols (short way)")
b(mod .. " + CTRL + D",       global("lookup"),     "System › Look up the selected word")
b(mod .. " + ALT + F5",        global("keyboard"),   "System › On-screen keyboard")
b(mod .. " + V",              global("clipboard"),  "System › Clipboard history")
b(mod .. " + A",              global("launchpad"),  "System › Launchpad")
b(mod .. " + Up",             global("mission"),    "System › Mission Control")
-- ⌘Tab: the compositor itself watches for ⌘ being let go (hl.is_key_down), so a quick ⌘Tab tap always
-- switches to the previous app and the switcher never has to grab the keyboard (it can't get stuck open).
MAC.switching = false
local function switcher(dir)
    hl.dispatch(global(dir > 0 and "switcher" or "switcherPrev"))
    if MAC.switching then return end
    MAC.switching = true
    if not MAC.sw_timer then
        MAC.sw_timer = hl.timer(function()
            if not MAC.switching then MAC.sw_timer:set_enabled(false) return end
            if not (hl.is_key_down("Super_L") or hl.is_key_down("Super_R")) then
                MAC.switching = false
                MAC.sw_timer:set_enabled(false)
                hl.dispatch(global("switcherCommit"))
            end
        end, { timeout = 15, type = "repeat" })
    else
        MAC.sw_timer:set_enabled(true)
    end
end
-- while ⌘ is held with the switcher up, these keys act on the switcher instead of their usual job
local function during_switch(name, otherwise)
    return function()
        if MAC.switching then hl.dispatch(global(name)) elseif otherwise then otherwise() end
    end
end
b(mod .. " + Tab",            function() switcher(1) end,  "System › App switcher (hold ⌘, tap Tab)")
b(mod .. " + SHIFT + Tab",    function() switcher(-1) end, "System › App switcher, backwards")
b(mod .. " + Escape",         during_switch("switcherCancel"), "System › Cancel the app switcher")
b(mod .. " + C",              global("control"),    "System › Control Center")
b(mod .. " + N",              global("notifs"),     "System › Notification Center")
b(mod .. " + Comma",          global("settings"),   "System › System Settings")
b(mod .. " + Slash",          global("shortcuts"),  "System › Keyboard shortcuts")
b(mod .. " + CTRL + Q",       exec("loginctl lock-session"), "System › Lock screen", L)
b(mod .. " + SHIFT + Q",      global("logout"),     "System › Log out…")
b(mod .. " + ALT + Escape",   exec("hyprctl kill"), "System › Force quit (click a window)")
b(mod .. " + CTRL + ALT + R", exec(S .. "start.sh"), "System › Restart the shell")

-- ── Apps ─────────────────────────────────────────────────────
b(mod .. " + Return",         exec(term),    "Apps › Terminal")
b(mod .. " + T",              exec(term),    "Apps › Terminal")
b(mod .. " + E",              exec(files),   "Apps › Finder (files)")
b(mod .. " + B",              exec(browser), "Apps › Browser")
b(mod .. " + SHIFT + N",      exec("$HOME/.local/bin/rice-suite notes --new"), "Apps › Quick note")

-- ── Windows (⌘Q ⌘W ⌘M ⌘H like macOS) ────────────────────────
-- ⌘Q closes only the window in front (the user keeps several terminals open); ⌥⌘Q quits the whole app
b(mod .. " + Q",              during_switch("switcherQuit", function() hl.dispatch(hl.dsp.window.close()) end), "Windows › Close window")
b(mod .. " + ALT + Q",        lua(MAC.quit_app),             "Windows › Quit app (all its windows)")
b(mod .. " + W",              hl.dsp.window.close(),         "Windows › Close window")
b(mod .. " + M",              lua(MAC.minimize),             "Windows › Minimise to the Dock")
b(mod .. " + H",              during_switch("switcherHide", MAC.hide_app), "Windows › Hide app")
b(mod .. " + Grave",          lua(MAC.cycle_app),            "Windows › Next window of this app")
b(mod .. " + CTRL + F",       lua(MAC.full_screen),          "Windows › Full screen")
b(mod .. " + CTRL + SHIFT + Left",  function() MAC.split("left") end,  "Windows › Split View: this window left, choose one for the right")
b(mod .. " + CTRL + SHIFT + Right", function() MAC.split("right") end, "Windows › Split View: this window right, choose one for the left")
b(mod .. " + F",              hl.dsp.window.float({ action = "toggle" }),        "Windows › Float / tile this window")
b(mod .. " + SHIFT + T",      global("tiling"),              "Windows › Tiling mode on / off")
b(mod .. " + P",              hl.dsp.window.pin(),           "Windows › Keep on all desktops")
b(mod .. " + CTRL + Up",      function() MAC.tile("fill") end,   "Windows › Fill")
b(mod .. " + CTRL + Left",    function() MAC.tile("left") end,   "Windows › Tile left half")
b(mod .. " + CTRL + Right",   function() MAC.tile("right") end,  "Windows › Tile right half")
b(mod .. " + CTRL + Down",    function() MAC.tile("center") end, "Windows › Centre")
b(mod .. " + mouse:272",      hl.dsp.window.drag(),          "Windows › Move (drag)", { mouse = true })
b(mod .. " + mouse:273",      hl.dsp.window.resize(),        "Windows › Resize (drag)", { mouse = true })
b(mod .. " + ALT + Left",     hl.dsp.focus({ direction = "l" }), "Windows › Focus left")
b(mod .. " + ALT + Right",    hl.dsp.focus({ direction = "r" }), "Windows › Focus right")
b(mod .. " + ALT + Up",       hl.dsp.focus({ direction = "u" }), "Windows › Focus up")
b(mod .. " + ALT + Down",     hl.dsp.focus({ direction = "d" }), "Windows › Focus down")

-- ── Desktops (Spaces) ───────────────────────────────────────
b(mod .. " + Left",           during_switch("switcherPrev", function() MAC.space(-1) end), "Desktops › Previous desktop")
b(mod .. " + Right",          during_switch("switcher", function() MAC.space(1) end), "Desktops › Next desktop")
b(mod .. " + SHIFT + Left",   hl.dsp.window.move({ workspace = "r-1" }), "Desktops › Move window to previous desktop")
b(mod .. " + SHIFT + Right",  hl.dsp.window.move({ workspace = "r+1" }), "Desktops › Move window to next desktop")
for i = 1, 9 do
    b(mod .. " + " .. i,           hl.dsp.focus({ workspace = i }),       "Desktops › Desktop " .. i)
    b(mod .. " + ALT + " .. i,     hl.dsp.window.move({ workspace = i }), "Desktops › Move window to desktop " .. i)
    -- ⇧⌘3 ⇧⌘4 ⇧⌘5 are the screenshots
    if i < 3 or i > 5 then b(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }), "Desktops › Move window to desktop " .. i) end
end
b(mod .. " + ALT + equal",      function() MAC.magnify(1.25) end, "Accessibility › Zoom in")
b(mod .. " + ALT + minus",      function() MAC.magnify(0.8) end,  "Accessibility › Zoom out")
b(mod .. " + ALT + 0",          function() MAC.magnify(0) end,    "Accessibility › Zoom on or off")
b(mod .. " + CTRL + mouse_up",   function() MAC.magnify(1.12) end, "Accessibility › Zoom in (scroll)")
b(mod .. " + CTRL + mouse_down", function() MAC.magnify(0.89) end, "Accessibility › Zoom out (scroll)")
b("ALT + Escape",               global("speak"),       "Accessibility › Read the selection aloud, or stop")
b(mod .. " + mouse_down",     hl.dsp.focus({ workspace = "e+1" }), "Desktops › Next desktop (scroll)")
b(mod .. " + mouse_up",       hl.dsp.focus({ workspace = "e-1" }), "Desktops › Previous desktop (scroll)")

-- ── Screenshots (⇧⌘3 / ⇧⌘4 / ⇧⌘5, add Ctrl to copy) ─────────
b(mod .. " + SHIFT + 3",        exec(S .. "screenshot.sh screen"),       "Screenshots › Whole screen")
b(mod .. " + SHIFT + 4",        exec(S .. "screenshot.sh area"),         "Screenshots › Selection")
b(mod .. " + SHIFT + 5",        exec(ipc .. "capture open"),               "Screenshots › Capture toolbar: screenshots and screen recording")
b(mod .. " + CTRL + SHIFT + 5", exec(S .. "screenshot.sh edit"),         "Screenshots › Selection, then mark up")
b(mod .. " + CTRL + Escape",    exec(S .. "record.sh stop"),             "Screenshots › Stop recording the screen")
b(mod .. " + CTRL + SHIFT + 3", exec(S .. "screenshot.sh screen copy"),  "Screenshots › Whole screen, also copy")
b(mod .. " + CTRL + SHIFT + 4", exec(S .. "screenshot.sh area copy"),    "Screenshots › Selection, also copy")
b(mod .. " + SHIFT + O",        exec(S .. "ocr.sh"),                     "Screenshots › Copy the text in a selection")
b("Print",                      exec(S .. "screenshot.sh area"),         "Screenshots › Selection")
b("SHIFT + Print",              exec(S .. "screenshot.sh screen"),       "Screenshots › Whole screen")

-- ── Media / volume (through the shell so the HUD shows) ──────
b("XF86AudioRaiseVolume", exec(ipc .. "audio step 6"),  "Sound › Volume up", LR)
b("XF86AudioLowerVolume", exec(ipc .. "audio step -6"), "Sound › Volume down", LR)
b("XF86AudioMute",        exec(ipc .. "audio mute"),    "Sound › Mute", L)
b("XF86AudioMicMute",     exec(ipc .. "audio mic"),     "Sound › Mute microphone", L)
b("XF86AudioPlay",        exec("playerctl play-pause"), "Sound › Play / pause", L)
b("XF86AudioPause",       exec("playerctl play-pause"), "Sound › Play / pause", L)
b("XF86AudioNext",        exec("playerctl next"),       "Sound › Next track", L)
b("XF86AudioPrev",        exec("playerctl previous"),   "Sound › Previous track", L)
b(mod .. " + F12",        exec(ipc .. "audio step 6"),  "Sound › Volume up", LR)
b(mod .. " + F11",        exec(ipc .. "audio step -6"), "Sound › Volume down", LR)
b(mod .. " + F10",        exec(ipc .. "audio mute"),    "Sound › Mute", L)
