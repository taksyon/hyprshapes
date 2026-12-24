-- hyprshapes demo: cut-plate (dofile() this or paste it into hyprland.lua,
-- after your own rounding/border/shadow rules)
local hyprshapes = require("hyprshapes")
local M = { title = "^(hyprshapes-demo:cut-plate)$" }

hl.window_rule({ match = M, float = true, size = "760 480" })

-- plate 720x440 under three 150x40 tabs, a 40x120 grip on the right,
-- 14 px chamfers on every convex corner, sharp concave ones
hyprshapes.rule(M,
    "rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14")

-- pointer pass-through in the notches between the tabs
hyprshapes.config({ input = 1 })
