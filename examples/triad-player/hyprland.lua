-- triad-player: paste into hyprland.lua or dofile() this file
-- (needs lua/hyprshapes.lua on package.path).
local hyprshapes = require("hyprshapes")

hl.window_rule({
    match = { title = "^(hyprshapes-demo:triad-player)$" },
    float = true,
    size = "420 380",
})
-- keep in sync with tri/radius in shell.qml
hyprshapes.rule({ title = "^(hyprshapes-demo:triad-player)$" }, "poly:210 8,412 372,8 372 round:22")
hyprshapes.config({ input = 1 })   -- clicks outside the triangle go to the window below
