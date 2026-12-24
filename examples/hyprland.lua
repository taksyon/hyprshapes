-- Load every hyprshapes example's rules at once.
-- dofile() this from your hyprland.lua after loading the plugin and after
-- your own rounding/border/shadow rules (the later rule wins), e.g.
--   HYPRSHAPES_EXAMPLES = "/home/you/Dev/hyprshapes/examples"
--   dofile(HYPRSHAPES_EXAMPLES .. "/hyprland.lua")
-- The snippets need require("hyprshapes") to resolve, i.e. lua/hyprshapes.lua
-- on package.path. Every snippet matches only its own title
-- (^(hyprshapes-demo:<name>)$), so loading all of them is harmless. Each
-- snippet also calls hyprshapes.config({ input = 1 }), which is global.

local dir = HYPRSHAPES_EXAMPLES
if not dir then
    local src = debug.getinfo(1, "S").source
    dir = src:sub(1, 1) == "@" and src:sub(2):match("^(.*)/[^/]*$") or "."
end

local hs_lua = dir .. "/../lua/?.lua"
if not package.path:find(hs_lua, 1, true) then
    package.path = package.path .. ";" .. hs_lua
end

local examples = {
    "orb-clock", "triad-player", "cross-dpad", "morph-blob",
    "hex-hive", "speech-bubble", "cut-plate", "lens",
}

for _, name in ipairs(examples) do
    local ok, err = pcall(dofile, dir .. "/" .. name .. "/hyprland.lua")
    if not ok then print("hyprshapes example " .. name .. ": " .. tostring(err)) end
end
