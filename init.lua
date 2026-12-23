-- ============================================================
--  macOS (Tahoe-style) rice — entry point.
--  Loaded by ~/.config/hypr/hyprland.lua when the rice flag
--  says "macos" (see `rice` in ~/.local/bin).
-- ============================================================
local home = os.getenv("HOME")
MAC = { dir = home .. "/.config/hypr/rices/macos" }
MAC.shell   = MAC.dir .. "/shell"
MAC.scripts = MAC.dir .. "/scripts/"
MAC.qs      = "qs -p " .. MAC.shell

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

for _, f in ipairs({ "env", "look", "input", "rules", "windows", "liquidglass", "titlebars", "keybinds", "autostart" }) do
    dofile(MAC.dir .. "/" .. f .. ".lua")
end
