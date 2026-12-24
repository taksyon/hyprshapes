-- lua/hyprshapes.lua: helpers for the hyprshapes plugin.
-- Put it beside your hyprland.lua (or on package.path) and:
--   local hyprshapes = require("hyprshapes")
--   hyprshapes.load("/path/to/hyprshapes.so")   -- or let hyprpm load it
--   hyprshapes.rule({ class = "^(org\\.example\\.Dial)$" }, "cross:60%,40% cut:12")
local M = {}

-- true once the plugin is loaded (its Lua functions are there)
function M.loaded()
    return hl.plugin ~= nil and hl.plugin.hyprshapes ~= nil and hl.plugin.hyprshapes.set ~= nil
end

-- Load the plugin from a path. Call it on every config read: Hyprland
-- unloads a config-loaded plugin whose load() is missing from a reload, and
-- skips one already loaded. The load happens after the read (followed by a
-- reload), so the rules below apply from the second read on.
function M.load(path)
    if path then hl.plugin.load(path) end
end

-- A window rule giving the matching windows `spec`, with Hyprland's own
-- rectangular border, shadow and rounding hidden (they would draw the
-- rectangle round the shape). Does nothing (returns false) before the
-- plugin is loaded: Hyprland reads the config once before plugins load,
-- and `hyprshapes` is an unknown rule field then. Put it after your own
-- rules that set rounding, border colours or shadows: the later rule wins.
function M.rule(match, spec, extra)
    if not M.loaded() then return false end
    local r = {
        match = match,
        hyprshapes = spec,
        rounding = 0,
        border_color = "rgba(00000000) rgba(00000000)",
        no_shadow = true,
    }
    for k, v in pairs(extra or {}) do r[k] = v end
    hl.window_rule(r)
    return true
end

-- Set plugin options, e.g. hyprshapes.config({ input = 1 })
function M.config(opts)
    if not M.loaded() then return false end
    hl.config({ plugin = { hyprshapes = opts } })
    return true
end

return M
