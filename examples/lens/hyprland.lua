-- lens: dofile() this from hyprland.lua, or paste it.
-- The window is 320x320 and draws a circle of radius 160; "ellipse" is that
-- inscribed circle, so border, shadow and hit area follow the lens rim.
local hyprshapes = require("hyprshapes")
hl.window_rule({
    match = { title = "^(hyprshapes-demo:lens)$" },
    float = true,
    size = "320 320",
})
hyprshapes.rule({ title = "^(hyprshapes-demo:lens)$" }, "ellipse")
hyprshapes.config({ input = 1 })   -- clicks outside the circle go through
