-- Only fires when Hyprland boots straight into this rice; when switching live, `rice macos` runs start.sh.
hl.on("hyprland.start", function()
    -- started locked (login/session): the shell is already on its way, with the lock screen up
    hl.exec_cmd(MAC.scripts .. "start.sh" .. (os.getenv("LIQUID_GLASS_LOCKED") == "1" and " boot" or ""))
end)
