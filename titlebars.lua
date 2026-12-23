-- macOS titlebars with traffic lights, via the official hyprbars plugin (built for this Hyprland version
-- into plugins/hyprbars.so). Apps that draw their own titlebar (browsers, Electron, GTK4/libadwaita…) are
-- excluded so they never get two bars. If the plugin can't load (e.g. after a Hyprland update), nothing breaks.
local so = MAC.dir .. "/plugins/hyprbars.so"

local loaded = false
for _, p in ipairs(hl.get_loaded_plugins() or {}) do
    if p.name == "hyprbars" then loaded = true end
end
if not loaded then
    -- load asynchronously; the plugin reloads the config once it's in, which re-runs this file
    hl.exec_cmd("sh -c 'for i in $(seq 40); do hyprctl plugin list 2>/dev/null | grep -q hyprbars && exit; hyprctl plugin load " .. so .. " >/dev/null 2>&1; sleep 0.25; done'")
    return
end
if not hl.plugin.hyprbars then return end
MAC.titlebars = true

hl.config({
    plugin = {
        hyprbars = {
            enabled                    = true,
            bar_height                 = 32,
            bar_color                  = "rgba(26262acc)",
            bar_blur                   = true,
            ["col.text"]               = "rgba(ffffffd9)",
            bar_text_font              = "Inter Variable",
            bar_text_size              = 11,
            bar_text_weight            = "semibold",
            bar_text_align             = "center",
            bar_title_enabled          = true,
            bar_buttons_alignment      = "left",
            bar_padding                = 14,
            bar_button_padding         = 8,
            bar_part_of_window         = true,
            bar_precedence_over_border = true,
            icon_on_hover              = true,
            inactive_button_color      = "rgba(5a5a5eff)",
            on_double_click            = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
        },
    },
})

-- traffic lights; with left alignment the first button added is the leftmost: close, minimise, zoom
local function btn(bg, icon, action)
    hl.plugin.hyprbars.add_button({ bg_color = bg, fg_color = "rgba(00000099)", size = 12, icon = icon, action = action })
end
if not MAC.bars_added then
    btn("rgb(ff5f57)", "×", [[hyprctl dispatch 'hl.dsp.window.close()']])
    btn("rgb(febc2e)", "−", [[hyprctl eval 'MAC.minimize()']])
    btn("rgb(28c840)", "+", [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']])
    MAC.bars_added = true
end

-- no bar on apps with client-side titlebars, on fullscreen windows, and on the shell's own windows
local csd = { "zen", "zen-browser", "firefox", "chromium", "google-chrome", "brave-browser", "code", "code-oss", "Code",
    "discord", "vesktop", "spotify", "Spotify", "steam", "obsidian", "org.gnome.*", "com.github.*", "io.github.*",
    "org.quickshell", "com.obsproject.Studio", "Slack", "electron", "mpv", "gamescope", "steam_app_.*", "rice\\..*" }
for _, c in ipairs(csd) do
    hl.window_rule({ match = { class = "^(" .. c .. ")$" }, ["hyprbars:no_bar"] = true })
end
-- height of the bar above a window: tiling has to leave room for it
function MAC.bar_of(w)
    if w.fullscreen ~= 0 then return 0 end
    for _, c in ipairs(csd) do
        if (w.class or ""):match("^" .. c:gsub("%-", "%%-"):gsub("\\%.", "%%.") .. "$") then return 0 end
    end
    return MAC.bar_height or 32
end
hl.window_rule({ match = { fullscreen = true }, ["hyprbars:no_bar"] = true })
