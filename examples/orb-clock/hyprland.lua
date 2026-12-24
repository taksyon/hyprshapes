-- orb-clock: dofile() this from hyprland.lua, or paste it.
-- The window is 360x360 and draws a circle of radius 180; "ellipse" is that
-- inscribed circle, so border, shadow and hit area follow the drawn orb.
local hyprshapes = require("hyprshapes")
hl.window_rule({
    match = { title = "^(hyprshapes-demo:orb-clock)$" },
    float = true,
    size = "360 360",
})
hyprshapes.rule({ title = "^(hyprshapes-demo:orb-clock)$" }, "ellipse")
hyprshapes.config({ input = 1 })   -- clicks outside the circle go through
