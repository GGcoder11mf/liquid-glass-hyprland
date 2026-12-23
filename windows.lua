-- macOS window management helpers (called from keybinds, the menu bar and the shell via `hyprctl eval`).

local function active() return hl.get_active_window() end
local function sel(w) return "address:" .. w.address end

-- Work area of the window's monitor (minus menu bar / dock reservations), with a margin
local function workarea(w, margin)
    local m = (w and w.monitor) or hl.get_active_monitor()
    local r = m.reserved or {}
    local top, right, bottom, left = r.top or r[1] or 0, r.right or r[2] or 0, r.bottom or r[3] or 0, r.left or r[4] or 0
    if type(m.reserved) == "number" then top, right, bottom, left = m.reserved, m.reserved, m.reserved, m.reserved end
    local s = m.scale or 1
    local W, H = m.width / s, m.height / s
    return m.x + left + margin, m.y + top + margin, W - left - right - 2 * margin, H - top - bottom - 2 * margin
end

local function place(w, x, y, ww, hh)
    if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "on", window = sel(w) })) end
    hl.dispatch(hl.dsp.window.resize({ x = math.floor(ww), y = math.floor(hh), window = sel(w) }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = sel(w) }))
end

-- Sequoia-style tiling: fill / left / right / top / bottom halves, quarters, centre
-- (also by dragging a window to an edge: plugins/liquidglass tells, shell/modules/Snap.qml shows, MAC.drop places)
local before = {}           -- address → size before it was tiled: dragging it away gives that back
function MAC.tile(where, w)
    w = w or active()
    if not w then return end
    local g = 10
    local x, y, W, H = workarea(w, g)
    local hw, hh = (W - g) / 2, (H - g) / 2
    local t = {
        fill = { x, y, W, H },
        left = { x, y, hw, H }, right = { x + hw + g, y, hw, H },
        top = { x, y, W, hh }, bottom = { x, y + hh + g, W, hh },
        tl = { x, y, hw, hh }, tr = { x + hw + g, y, hw, hh },
        bl = { x, y + hh + g, hw, hh }, br = { x + hw + g, y + hh + g, hw, hh },
    }
    if where == "center" then
        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "on", window = sel(w) })) end
        hl.dispatch(hl.dsp.window.center())
        return
    end
    local r = t[where]
    if r then
        if not before[w.address] then before[w.address] = { w.size.x or w.size[1], w.size.y or w.size[2] } end
        local bar = MAC.bar_of and MAC.bar_of(w) or 0
        place(w, r[1], r[2] + bar, r[3], r[4] - bar)
    end
end

-- The green button, a double click on a title bar and "Zoom": the window fills the space between menu bar and Dock,
-- and goes back on the second time. It stays an ordinary window: its edges resize, it can be dragged away.
function MAC.by_address(a)
    for _, w in ipairs(hl.get_windows({ mapped = true })) do if (w.address:gsub("^0x", "")) == a then return w end end
end
function MAC.zoom(w)
    w = w or active()
    if not w then return end
    if w.fullscreen ~= 0 then hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = sel(w) })) return end
    local bar = MAC.bar_of and MAC.bar_of(w) or 0
    local x, y, W, H = workarea(w, 0)
    y, H = y + bar, H - bar
    local wx, wy, ww, wh = w.at.x or w.at[1], w.at.y or w.at[2], w.size.x or w.size[1], w.size.y or w.size[2]
    local b = before[w.address]
    if math.abs(wx - x) + math.abs(wy - y) + math.abs(ww - W) + math.abs(wh - H) < 8 then
        before[w.address] = nil
        if b and b[3] then place(w, b[3], b[4], b[1], b[2])
        else place(w, x + W * 0.15, y + H * 0.12, W * 0.7, H * 0.76) end
        return
    end
    before[w.address] = { ww, wh, wx, wy }
    place(w, x, y, W, H)
end

function MAC.drop(addr, zone, cx, cy)
    if MAC.tiling then return end
    for _, w in ipairs(hl.get_windows({ mapped = true })) do
        if (w.address:gsub("^0x", "")) == addr then
            if zone ~= "" then MAC.tile(zone, w) return end
            local b = before[w.address]
            if not b then return end
            before[w.address] = nil
            local x, y, sw = w.at.x or w.at[1], w.at.y or w.at[2], w.size.x or w.size[1]
            place(w, cx - (cx - x) * b[1] / sw, y, b[1], b[2])          -- the pointer keeps its place on the title bar
            return
        end
    end
end

-- Floating (macOS) <-> tiling (Hyprland) for every window, live
local tiled = false          -- how windows are now; the settings sync calls this on every change of any setting
function MAC.set_tiling(on)
    if on == tiled then return end
    tiled = on
    MAC.tiling = on
    MAC.float_rule:set_enabled(not on)
    for _, w in ipairs(hl.get_windows({ mapped = true })) do
        local ws = w.workspace and w.workspace.name or ""
        if not ws:match("^special:") then
            hl.dispatch(hl.dsp.window.float({ action = on and "off" or "on", window = sel(w) }))
            if not on then hl.dispatch(hl.dsp.window.center({ window = sel(w) })) end
        end
    end
end

-- ⌥⌘Q: close every window of the active app
function MAC.quit_app()
    local w = active()
    if not w then return end
    for _, o in ipairs(hl.get_windows({ mapped = true })) do
        if o.class == w.class then hl.dispatch(hl.dsp.window.close({ window = sel(o) })) end
    end
end

-- ⌘M minimise / ⌘H hide app (the dock shows and restores both)
-- The shell draws the genie effect (shell/modules/Genie.qml) and then parks the window. If it doesn't answer, park it here.
function MAC.minimize(w)
    w = w or active()
    if not w then return end
    local at, size, addr = w.at, w.size, w.address
    local function n(v, k, i) return math.floor((type(v) == "table" and (v[k] or v[i])) or 0) end
    hl.dispatch(hl.dsp.event(string.format("macos-minimize,%s,%d,%d,%d,%d", addr, n(at, "x", 1), n(at, "y", 2), n(size, "x", 1), n(size, "y", 2))))
    hl.timer(function()
        for _, o in ipairs(hl.get_windows({ mapped = true })) do
            if o.address == addr and not ((o.workspace and o.workspace.name) or ""):match("^special:") then
                hl.dispatch(hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = sel(o) }))
            end
        end
    end, { timeout = 700, type = "oneshot" })
end
function MAC.hide_app()
    local w = active()
    if not w then return end
    for _, o in ipairs(hl.get_windows({ mapped = true })) do
        if o.class == w.class then hl.dispatch(hl.dsp.window.move({ workspace = "special:hidden", follow = false, window = sel(o) })) end
    end
end

-- ⌘` : next window of the same app
function MAC.cycle_app()
    local w = active()
    if not w then return end
    local same = {}
    for _, o in ipairs(hl.get_windows({ mapped = true })) do
        local ws = o.workspace and o.workspace.name or ""
        if o.class == w.class and not ws:match("^special:") then table.insert(same, o) end
    end
    table.sort(same, function(a, b) return a.focus_history_id < b.focus_history_id end)
    if #same > 1 then hl.dispatch(hl.dsp.focus({ window = sel(same[#same]) })) end
end

-- Night Shift (screen shader)
function MAC.night_shift(on)
    hl.config({ decoration = { screen_shader = on and (MAC.dir .. "/shaders/nightshift.glsl") or "" } })
end

-- macOS: the active window is always the frontmost one. Hyprland's focus action (used by the Dock, ⌘Tab,
-- Mission Control, menus, focus_on_activate…) changes keyboard focus but leaves a floating window's
-- stacking order alone, so a window could be "active" yet stay buried. Raise it on every focus change
-- except plain hover focus (focus-follows-mouse), which would otherwise shuffle windows as the pointer moves.
local FOCUS_FFM = 1
hl.on("window.active", function(w, reason)
    if not w or not w.floating or reason == FOCUS_FFM then return end
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = "address:" .. w.address }))
end)

-- With no window open, the Dock or a desktop widget holds the keyboard (Hyprland only lets layer surfaces keep a
-- drag that way), and Hyprland never focuses a new window while a layer does: the app opened, but unfocused.
hl.on("window.open", function(w)
    if not w or w.pinned or active() or not w.class or w.class == "" then return end
    if ((w.workspace and w.workspace.name) or ""):match("^special:") then return end
    hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address }))
end)

-- macOS cascade: a new window that would land exactly on top of another one (every window opens
-- centred) is nudged down-right in 26 px steps, so nothing is ever hidden behind an identical twin.
local function xy(v) if type(v) ~= "table" then return 0, 0 end return v.x or v[1] or 0, v.y or v[2] or 0 end
hl.on("window.open", function(w)
    if not w or not w.floating or w.fullscreen ~= 0 or w.pinned then return end
    local ws = w.workspace and w.workspace.name or ""
    if ws:match("^special:") then return end
    local x, y = xy(w.at)
    local sw, sh = xy(w.size)
    local ax, ay, aw, ah = workarea(w, 0)
    local others = {}
    for _, o in ipairs(hl.get_windows({ mapped = true })) do
        if o.address ~= w.address and o.floating and o.workspace and o.workspace.name == ws then
            local ox, oy = xy(o.at); table.insert(others, { ox, oy })
        end
    end
    local function taken(px, py)
        for _, p in ipairs(others) do if math.abs(p[1] - px) < 40 and math.abs(p[2] - py) < 40 then return true end end
        return false
    end
    local nx, ny, step = x, y, 0
    while taken(nx, ny) and step < 12 do
        step = step + 1
        nx, ny = nx + 26, ny + 26
        if nx + sw > ax + aw or ny + sh > ay + ah then nx, ny = ax + 20 + step * 6, ay + 20 + step * 6 end
    end
    -- a window as high as the screen (it opens at the size it was closed with): its title bar stays under the menu bar
    local bar = MAC.titlebars and MAC.bar_of and MAC.bar_of(w) or 0
    if ny - bar < ay then ny = ay + bar; step = math.max(step, 1) end
    if step > 0 then hl.dispatch(hl.dsp.window.move({ x = math.floor(nx), y = math.floor(ny), window = "address:" .. w.address })) end
end)

-- where the windows on this desktop are, title bars included: for the capture toolbar (event macos-frames)
function MAC.frames()
    local out = {}
    local here = hl.get_active_workspace and hl.get_active_workspace() or nil
    for _, w in ipairs(hl.get_windows({ mapped = true })) do
        local ws = (w.workspace and w.workspace.name) or ""
        if not ws:match("^special:") and (not here or (w.workspace and w.workspace.id == here.id)) then
            local x, y, sw, sh = w.at.x or w.at[1], w.at.y or w.at[2], w.size.x or w.size[1], w.size.y or w.size[2]
            local bar = MAC.titlebars and MAC.bar_of and MAC.bar_of(w) or 0
            out[#out + 1] = string.format("%s:%d:%d:%d:%d", w.address, math.floor(x), math.floor(y - bar), math.floor(sw), math.floor(sh + bar))
        end
    end
    hl.dispatch(hl.dsp.event("macos-frames," .. table.concat(out, ";")))
end

-- ── screen zoom (System Settings › Accessibility) ──
-- ⌥⌘= closer, ⌥⌘- back, ⌥⌘0 there and back again, ⌃⌘ and the wheel. The picture follows the pointer.
local zoom, last = 1, 2
function MAC.magnify(step)
    if MAC.zoom_keys == false and zoom == 1 then return end
    if step == 0 then if zoom > 1 then last = zoom; zoom = 1 else zoom = last end
    else zoom = math.max(1, math.min(10, zoom * step)); if zoom < 1.04 then zoom = 1 end end
    hl.config({ cursor = { zoom_factor = zoom } })
end
