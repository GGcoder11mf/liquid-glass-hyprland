hl.config({
    input = {
        kb_layout          = "us",
        repeat_delay       = 250,
        repeat_rate        = 35,
        follow_mouse       = 2,      -- macOS: click to focus; scrolling still reaches the window under the pointer
        float_switch_override_focus = 0,
        focus_on_close     = 2,      -- the window used before gets the focus, wherever the pointer is
        numlock_by_default = false,
        touchpad = {
            natural_scroll       = true,
            disable_while_typing = true,
            scroll_factor        = 0.3,
            clickfinger_behavior = true,
            tap_to_click         = true,
        },
    },
    gestures = {
        workspace_swipe_distance           = 700,
        workspace_swipe_cancel_ratio       = 0.15,
        workspace_swipe_min_speed_to_force = 5,
        workspace_swipe_create_new         = true,
    },
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "up",   action = function() hl.dispatch(hl.dsp.global("macos:mission")) end })
hl.gesture({ fingers = 4, direction = "down", action = function() hl.dispatch(hl.dsp.global("macos:launchpad")) end })
