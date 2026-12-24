-- morph-blob (hyprshapes example). dofile() this from hyprland.lua or paste it.
-- morph.py sets the live poly: spec at runtime; the rule only gives the
-- window a starting shape and hides Hyprland's rectangular border/shadow.
local hyprshapes = require("hyprshapes")
hl.window_rule({
    match = { title = "^(hyprshapes-demo:morph-blob)$" },
    float = true,
    size = "480 480",
})
hyprshapes.rule({ title = "^(hyprshapes-demo:morph-blob)$" }, "ellipse:90,90,300,300")
hyprshapes.config({ input = 1 })   -- clicks pass through outside the blob
