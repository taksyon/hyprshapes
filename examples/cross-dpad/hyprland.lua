-- hyprshapes example: cross-dpad
-- dofile() this from hyprland.lua (after loading the plugin and after your
-- own rounding/border/shadow rules), or paste it in.
local hyprshapes = require("hyprshapes")

local match = { title = "^(hyprshapes-demo:cross-dpad)$" }

hl.window_rule({ match = match, float = true, size = "320 320", pin = true })

-- 30% of 320 = 96 px arms; cut:18/8 = 18 px chamfers outside, 8 px inside
hyprshapes.rule(match, "cross:30%,30% cut:18/8")

-- let the four empty corners pass the pointer to the windows behind
hyprshapes.config({ input = 1 })
