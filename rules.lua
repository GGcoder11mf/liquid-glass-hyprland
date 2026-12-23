-- Window, workspace and layer rules

local function rule(match, props)
    props.match = match
    return hl.window_rule(props)
end

-- ── Floating by default (macOS). `MAC.set_tiling(true)` disables this rule live. ──
-- No `center = true` here: Hyprland centres new windows anyway, and the rule would also drag X11 menus, tooltips and tab
-- previews (windows of their own there) to the middle of the screen.
MAC.float_rule = rule({ class = ".*" }, { float = true })

rule({ class = ".*" }, { suppress_event = "maximize" })
rule({ class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, { no_focus = true })

-- Dialogs / utilities: centred, sensibly sized, dim the rest like a sheet
rule({ title = "^(Open File|Save File|Save As|Open Folder|Select a File|Choose Files|File Upload).*" },
    { float = true, center = true, size = "(monitor_w*0.55) (monitor_h*0.65)", dim_around = true })
rule({ class = "^(polkit-gnome-authentication-agent-1|org.kde.polkit-kde-authentication-agent-1|hyprpolkitagent)$" },
    { float = true, center = true, dim_around = true, pin = true })
for _, cls in ipairs({ "pwvucontrol", "com.saivert.pwvucontrol", "pavucontrol", "nm-connection-editor", "blueman-manager",
    "org.kde.kcalc", "qalculate-gtk", "xdg-desktop-portal-gtk", "file-roller", "zenity", "yad", "com.gabm.satty", "satty",
    "nwg-look", "qt6ct", "kvantummanager", "mpv" }) do
    rule({ class = "^(" .. cls .. ")$" }, { float = true, center = true, size = "(monitor_w*0.5) (monitor_h*0.6)" })
end

-- The shell's own windows (System Settings, About): fixed size, no hairline (they draw their own)
rule({ class = "^(org.quickshell)$", title = "^(System Settings)$" }, { float = true, center = true, size = "860 600", border_size = 0 })
rule({ class = "^(org.quickshell)$", title = "^(About This Computer)$" }, { float = true, center = true, size = "300 420", border_size = 0 })

-- Windows with a toolbar have rounder corners than plain ones (26 and 16, as on macOS 26)
rule({ class = "^(rice\\..*)$" }, { rounding = 26 })
rule({ class = "^(org.quickshell)$", title = "^(System Settings|About This Computer)$" }, { rounding = 26 })

-- Picture-in-picture: small, pinned, bottom-right
rule({ title = "^(Picture[- ]in[- ][Pp]icture)$" }, {
    float = true, pin = true, keep_aspect_ratio = true,
    size = "(monitor_w*0.25) (monitor_h*0.25)", move = "(monitor_w*0.74) (monitor_h*0.68)",
})

-- Translucent terminals become liquid glass (acrylic blur follows the window's rounded shape)
rule({ class = "^(foot|footclient|kitty|Alacritty)$" }, { opacity = "0.9 override 0.86 override" })

-- Games / fullscreen video: no effects, stay awake
rule({ class = "^(steam_app_.*|gamescope|.*\\.exe)$" }, { immediate = true, opaque = true, idle_inhibit = "always", no_blur = true, no_shadow = true })
rule({ fullscreen = true }, { idle_inhibit = "fullscreen" })

-- ── Layer rules ──────────────────────────────────────────────
-- macos-glass*: each glass element is its own exactly-sized surface, so the acrylic lens follows its edge.
-- Motion: glass panels (Control Center, popovers, Spotlight, ⌘Tab, alerts, HUD) grow in from 95 % while
-- fading, like Tahoe's glass; menus flow out of their title; banners slide in from the right.
hl.layer_rule({ match = { namespace = "^macos-glass.*$" }, blur = true, ignore_alpha = 0.02, animation = "popin 95%" })
hl.layer_rule({ match = { namespace = "^macos-glass-(menu|submenu|control|notifs|network|bluetooth|sound|media|spotres|snap|snapassist|shelf|alert|capture|controls|hud|stack|emoji|lookup|sticky)(:.*)?$" }, no_anim = true })       -- they move by themselves (widgets/GlassHost.qml)
hl.layer_rule({ match = { namespace = "^macos-glass-banner(:.*)?$" }, animation = "slide right" })
hl.layer_rule({ match = { namespace = "^macos-glass-(switcher|spotlight|spotmode).*$" }, animation = "popin 86%" })
hl.layer_rule({ match = { namespace = "^macos-glass-(bar|dock|widget|widgetdrag)(:.*)?$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^macos-glass-gallery(:.*)?$" }, animation = "slide bottom" })
hl.layer_rule({ match = { namespace = "^macos-(wall|bar|catcher|content|hud-shadow|dock-ui|hotcorner|island|stage|stackfan|genie|capture|capture-thumb|capture-marks|splitbar)$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^macos-full(:.*)?$" }, blur = true, ignore_alpha = 0.01, animation = "fade", order = 2 })   -- Launchpad / Mission Control backdrop (widgets/Backdrop.qml)
hl.layer_rule({ match = { namespace = "^macos-dock-ui$" }, order = 3 })     -- higher = further back: Dock icons, then the backdrop, then everything else
hl.layer_rule({ match = { namespace = "^macos-over$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^macos-dim$" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "^(selection|hyprpicker)$" }, animation = "fade" })
hl.layer_rule({ match = { namespace = "^notifications$" }, blur = true, ignore_alpha = 0.3 })

-- Split View (windows.lua): edge to edge, square corners
rule({ workspace = "r[101-199]", float = false }, { rounding = 0, border_size = 0, no_shadow = true })

-- The rice's own apps (Cove, Ripple, Notes, Calculator…): their own titlebar; they float or tile like any other window
rule({ class = "^(rice\\..*)$" }, { border_size = 0 })
rule({ class = "^rice\\.calculator$" }, { float = true, center = true })      -- a fixed size
-- Ripple's floating video stays on every desktop, bottom right
rule({ class = "^rice\\.ripple$", title = "^Ripple Picture in Picture.*" }, { float = true, pin = true, center = false, move = "100%-w-24 100%-h-110", size = "480 270", border_size = 0, keep_aspect_ratio = true })
