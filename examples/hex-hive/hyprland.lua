-- hex-hive: seven hexagon cells, one window. dofile() this or paste it
-- into hyprland.lua after loading the plugin.
local hyprshapes = require("hyprshapes")

local match = { title = "^(hyprshapes-demo:hex-hive)$" }

hl.window_rule({ match = match, float = true, size = "400 380" })

-- Seven pointy-top hexagons (radius 60, half width 52, ~36 px gaps: hyprshapes
-- refuses poly: parts whose bounding boxes overlap, so the rows stand apart),
-- the same vertices and corner arcs shell.qml paints.
hyprshapes.rule(match,
    "poly:200 130,252 160,252 220,200 250,148 220,148 160 | poly:130 8,182 38,182 98,130 128,78 98,78 38 | poly:270 8,322 38,322 98,270 128,218 98,218 38 | poly:340 130,392 160,392 220,340 250,288 220,288 160 | poly:270 252,322 282,322 342,270 372,218 342,218 282 | poly:130 252,182 282,182 342,130 372,78 342,78 282 | poly:60 130,112 160,112 220,60 250,8 220,8 160 round:10")

-- pointer pass-through in the gaps between the cells
hyprshapes.config({ input = 1 })
