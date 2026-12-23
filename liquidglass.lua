-- Real liquid glass for the shell's own surfaces: plugins/liquidglass.so gives every "macos-glass-*:rNN"
-- layer a rounded lens (Hyprland only rounds windows), so the acrylic blur refracts along the exact
-- capsule/continuous corner the shell draws. Rebuild with `make -C plugins/liquidglass` after a Hyprland update.
local so = os.getenv("MACOS_LIQUIDGLASS") or MAC.dir .. "/plugins/liquidglass.so"      -- (another path: only for tests)
for _, p in ipairs(hl.get_loaded_plugins() or {}) do
    if p.name == "liquidglass" then MAC.liquidglass = true; return end
end
-- at login this runs before Hyprland's socket is up: retry for a few seconds
hl.exec_cmd("sh -c 'for i in $(seq 40); do hyprctl plugin list 2>/dev/null | grep -q liquidglass && exit; hyprctl plugin load " .. so .. " >/dev/null 2>&1; sleep 0.25; done'")
