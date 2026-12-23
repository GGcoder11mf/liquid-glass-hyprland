-- hidden test compositor: the rice's own config, isolated state, no idle daemon
local T = os.getenv("HOME") .. "/.local/share/macos-rice/test"
hl.env("MACOS_TEST", "1"); hl.env("MACOS_STATE", T .. "/state")
MAC = { dir = os.getenv("HOME") .. "/.config/hypr/rices/macos" }
MAC.shell = MAC.dir .. "/shell"; MAC.scripts = MAC.dir .. "/scripts/"; MAC.qs = "qs -p " .. MAC.shell
hl.monitor({ output = "", mode = "1920x1080", position = "auto", scale = 1 })
for _, f in ipairs({ "look", "input", "rules", "windows", "liquidglass", "titlebars", "keybinds" }) do dofile(MAC.dir .. "/" .. f .. ".lua") end
hl.config({ misc = { disable_watchdog_warning = true } })
