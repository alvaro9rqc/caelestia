local desktop = require("utils.desktop")

-- Personal Hyprland settings (migrated from HyprMod + settings not exposed by hypr-vars.lua).
hl.config({
    general = {
        border_size = 3,
        col = {
            active_border = "0xe3d8fef7",
        },
    },
    input = {
        kb_options = "compose:menu",
        numlock_by_default = true,
        touchpad = {
            disable_while_typing = false,
        },
    },
    -- Keep XWayland apps crisp when using per-monitor fractional scaling.
    xwayland = {
        force_zero_scaling = true,
    },
})

-- Native monitor baseline:
-- - eDP-1 always boots enabled so Hyprland/Aquamarine claims its CRTC cleanly (avoids
--   frozen TTY backlight and 0-output boot issues).
-- - Any external monitor defaults to auto-right (preferred) so multiple monitors
--   stack and re-compact cleanly without hardcoded pixel offsets.
-- - caelestia-fix-displays handles home LG auto-switch (disabling eDP-1) and caps
--   unknown newly connected monitors to <= 1920x1080 on first plug-in.
hl.monitor({
    output = "eDP-1",
    disabled = false,
    mode = "preferred",
    position = "0x0",
    scale = 1,
})
hl.monitor({
    output = "",
    disabled = false,
    mode = "preferred",
    position = "auto-right",
    scale = 1,
})

-- Vim-style directional focus.
for key, direction in pairs({ H = "left", J = "down", K = "up", L = "right" }) do
    hl.bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }))
end

-- Keep Notion on the todo workspace even when launched outside the toggle.
desktop.window_rule("notion", "special:todo")
desktop.window_rule("whatsapp", "special:communication")

-- Float wdisplays centered at a comfortable 70%x80% size.
hl.window_rule({
    match  = { class = "^wdisplays$" },
    float  = true,
    size   = "(monitor_w*0.7) (monitor_h*0.8)",
    center = true,
})

local fix_displays_bin = (os.getenv("HOME") or "") .. "/.local/bin/caelestia-fix-displays"

-- Open graphical Wayland display configurator (position, resolution, Hz, scale, enable/disable)
hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd("wdisplays"))

-- Lock session and turn off screen on CTRL + Escape (waits for lock animation to settle before DPMS off)
hl.bind("CTRL + Escape", function()
    hl.dispatch(hl.dsp.global("caelestia:lock"))
    hl.dispatch(hl.dsp.exec_cmd("caelestia-lock-screen"))
end)

------------------------------------------------------------------------
-- Multi-Monitor Support (Flexible & Native Caelestia Decades)
------------------------------------------------------------------------
local HOME_EXTERNAL_DESCS = {
    ["LG Electronics LG FHD 0x01010101"] = true,
}

-- Automatically assign each external monitor its own decade when 2+ monitors are active:
-- 2nd monitor -> workspace 11 (decade 11..20)
-- 3rd monitor -> workspace 21 (decade 21..30), etc.
local function setup_secondary_monitors()
    local mons = hl.get_monitors()
    if #mons > 1 then
        local ext_idx = 1
        for _, m in ipairs(mons) do
            if m.name ~= "eDP-1" then
                local target_ws = ext_idx * 10 + 1
                if m.active_workspace and m.active_workspace.id < 11 then
                    hl.dispatch(hl.dsp.focus({ monitor = m.name }))
                    hl.dispatch(hl.dsp.focus({ workspace = target_ws }))
                end
                ext_idx = ext_idx + 1
            end
        end
    end
end

setup_secondary_monitors()

hl.on("monitor.added", function(data)
    local name = (type(data) == "table" or type(data) == "userdata") and data.name or tostring(data)
    if not name or name == "" or name == "eDP-1" then
        return
    end

    hl.exec_cmd(fix_displays_bin .. " --on-added " .. name)

    -- Skip decade shift for home LG since eDP-1 will be disabled (single-monitor home mode).
    local mons = hl.get_monitors()
    local is_home_lg = false
    local ext_count = 0
    for _, m in ipairs(mons) do
        if m.name == name and m.description and HOME_EXTERNAL_DESCS[m.description] then
            is_home_lg = true
        end
        if m.name ~= "eDP-1" then
            ext_count = ext_count + 1
        end
    end
    if not is_home_lg then
        local target_ws = math.max(1, ext_count) * 10 + 1
        hl.dispatch(hl.dsp.focus({ monitor = name }))
        hl.dispatch(hl.dsp.focus({ workspace = target_ws }))
    end
end)

-- Cross-monitor navigation (focus other monitor)
hl.bind("SUPER + O", hl.dsp.focus({ monitor = "+1" }))

-- Home LG auto-switch + unknown external 1080p initial cap + unplug fallback
hl.on("hyprland.start", function()
    hl.exec_cmd(fix_displays_bin .. " --startup")
end)

hl.on("monitor.removed", function()
    hl.exec_cmd(fix_displays_bin .. " --on-removed")
end)
