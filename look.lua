-- Geometry, materials and motion. Values chosen to match macOS Tahoe:
-- floating windows with large continuous corners, soft deep shadows, a hairline edge,
-- and Hyprland's acrylic blur = real liquid glass (lens refraction + chromatic edge) under
-- every translucent surface (the shell's glass, translucent terminals).

hl.config({
    general = {
        layout           = "dwindle",
        gaps_in          = 5,
        gaps_out         = 10,
        float_gaps       = 0,
        gaps_workspaces  = 0,
        border_size      = 1,
        resize_on_border = true,
        extend_border_grab_area = 14,
        hover_icon_on_border    = true,
        col = {
            active_border   = "rgba(ffffff26)",
            inactive_border = "rgba(ffffff14)",
        },
        snap = {                     -- windows click into place against edges and each other
            enabled        = true,
            window_gap     = 10,
            monitor_gap    = 12,
            border_overlap = false,
            respect_gaps   = true,
        },
    },

    decoration = {
        rounding         = 16,
        rounding_power   = 2.6,      -- continuous ("squircle") corners, same exponent the shell uses
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = false,
        dim_around       = 0.25,

        blur = {
            enabled           = true,
            variant           = 8,   -- acrylic: lens refraction + aberration + specular = liquid glass
            size              = 6,       -- frost, used only where a lens isn't clear (text-heavy panels, rims)
            passes            = 3,
            noise             = 0.012,
            contrast          = 1.0,
            brightness        = 1.06,
            vibrancy          = 0.22,
            vibrancy_darkness = 0.05,
            ignore_opacity    = true,
            new_optimizations = true,
            xray              = false,
            special           = false,
            popups            = true,
            popups_ignorealpha = 0.2,
            input_methods     = true,
            acrylic = {
                refraction = 34,     -- px the backdrop is bent at the rim (real lens displacement)
                bulb       = 26,     -- width of the curved, refracting edge
                clarity    = 0.0,    -- windows: frosted (shell glass picks its own clarity via the liquidglass plugin)
                aberration = 0.07,   -- chromatic fringe where the lens bends light
                tint       = "rgba(7f7f7f05)",
            },
        },

        shadow = {
            enabled        = true,
            range          = 48,
            render_power   = 3,
            sharp          = false,
            color          = "rgba(0000006b)",
            color_inactive = "rgba(00000038)",
            offset         = { 0, 14 },
            scale          = 1.0,
        },
    },

    dwindle = { preserve_split = true, smart_resizing = true },

    misc = {
        allow_session_lock_restore = true,          -- lets hyprlock take over if the lock screen crashes
        disable_hyprland_logo     = true,
        disable_splash_rendering  = true,
        force_default_wallpaper   = 0,
        background_color          = "rgba(000000ff)",
        focus_on_activate         = true,
        animate_manual_resizes    = false,
        animate_mouse_windowdragging = false,
        on_focus_under_fullscreen = 2,
        allow_session_lock_restore = true,
        middle_click_paste        = false,
        mouse_move_enables_dpms   = true,
        key_press_enables_dpms    = true,
        close_special_on_empty    = true,
        new_float_force_onscreen  = 1,
        enable_anr_dialog         = true,
    },

    layers = {
        layers_hog_keyboard_focus = true,
    },

    binds = {
        workspace_back_and_forth = false,
        allow_workspace_cycles   = false,
        scroll_event_delay       = 0,
        hide_special_on_workspace_change = true,
    },

    cursor = {
        hide_on_key_press = false,
        no_warps          = true,     -- focusing a window (Dock, ⌘Tab, menus) never yanks the pointer onto it
        inactive_timeout  = 0,
    },

    animations = {
        enabled              = true,
        workspace_wraparound = false,
    },
})

-- ── Motion ───────────────────────────────────────────────────
-- macOS motion is quick, decelerating and never bouncy for windows; Spaces slide with a soft spring.
hl.curve("macEase",   { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1.0 } } })   -- CSS "ease"
hl.curve("macOut",    { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })    -- ease-out-expo-ish
hl.curve("macIn",     { type = "bezier", points = { { 0.4, 0.0 }, { 1.0, 1.0 } } })
hl.curve("linear",    { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("spaces",    { type = "spring", mass = 1, stiffness = 180, dampening = 26 })
hl.curve("settle",    { type = "spring", mass = 1, stiffness = 260, dampening = 30 })

-- every animation is declared once in MAC.anims; MAC.set_anim_speed(f, reduce) re-applies them
-- faster/slower (Settings › Desktop & Dock) or, with reduce motion, swaps slides for fades.
MAC.anims = {
    -- Hyprland speed is in 100 ms units. macOS: windows open in ~0.25 s, close in ~0.2 s, Spaces ~0.35 s.
    { "global",        4,   "macEase" },
    { "windowsIn",     2.5, "macOut",  "popin 90%" },   -- open: grow + fade in from 90 %
    { "windowsOut",    1.8, "macIn",   "popin 94%" },   -- close: shrink a touch + fade
    { "windowsMove",   2.6, "macOut" },                  -- programmatic moves/tiling; drags stay 1:1
    { "fadeIn",        2.0, "macOut" },
    { "fadeOut",       1.6, "macIn" },
    { "fadeSwitch",    2.5, "macEase" },
    { "fadeShadow",    2.5, "macEase" },
    { "fadeDim",       2.5, "macEase" },
    { "fadeLayersIn",  1.8, "macOut" },
    { "fadeLayersOut", 1.4, "macIn" },
    { "border",        2.5, "macEase" },
    { "layers",        2.0, "macOut",  "fade" },
    { "workspaces",    3.6, "macOut",  "slide" },        -- Spaces: full-width horizontal slide
    { "specialWorkspace", 2.2, "macOut", "fade" },
    { "zoomFactor",    3,   "macOut" },
}

function MAC.set_anim_speed(f, reduce)
    f = (f and f > 0) and f or 1
    for _, a in ipairs(MAC.anims) do
        local leaf, speed, curve, style = a[1], a[2], a[3], a[4]
        if reduce then
            if leaf == "workspaces" then style = "fade"; curve = "macEase" end
            if leaf == "windowsIn" or leaf == "windowsOut" then style = "popin 98%" end
        end
        local spec = { leaf = leaf, enabled = true, speed = math.max(0.5, speed / f) }
        if curve == "spaces" or curve == "settle" then spec.spring = curve else spec.bezier = curve end
        if style then spec.style = style end
        hl.animation(spec)
    end
end
MAC.set_anim_speed(1, false)
