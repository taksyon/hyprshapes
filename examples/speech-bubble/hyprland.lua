-- speech-bubble: dofile() this from hyprland.lua, or paste it.
-- The window is 440x220. The default ("say") shape is one polygon, body plus
-- tail, with rounded corners: r=22 convex, a 10 px fillet where the tail
-- meets the body. shell.qml draws exactly this outline. Its "think" button
-- swaps in a union at runtime with hl.plugin.hyprshapes.set():
--   rects:0,0,440,168 | ellipse:54,176,26,20 | ellipse:30,200,16,16 round:22/10
local hyprshapes = require("hyprshapes")
local T = { title = "^(hyprshapes-demo:speech-bubble)$" }

hl.window_rule({
    match = T,
    float = true,
    size = "440 220",
    pin = true,                                   -- follow you across workspaces
    -- pop up with the tail tip (30,216) just above the pointer
    move = { "cursor_x-30", "cursor_y-222" },
    -- or a screen corner instead (bottom left, 24 px margin):
    -- move = { "24", "monitor_h-window_h-24" },
})
hyprshapes.rule(T, "poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10")
hyprshapes.config({ input = 1 })                  -- clicks beside the tail go through
