-- Only fires when Hyprland boots straight into this rice; when switching live, `rice macos` runs start.sh.
hl.on("hyprland.start", function()
    hl.exec_cmd(MAC.scripts .. "start.sh")
end)
