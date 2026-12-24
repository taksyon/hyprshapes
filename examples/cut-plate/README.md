# cut-plate

A sci-fi control plate: a chamfered panel with three tabs sticking out of its
top edge (SYS / LAUNCH / NET) and an EXIT grip on its right side. SYS shows
live load and memory bars, LAUNCH is a grid of app launchers, NET shows the
spec that shapes the window. A light sweep runs across the plate.

hyprshapes features: a **union of rectangles** (`rects:`) with **cut
corners** (`cut:N`). The five rectangles merge into one outline; every convex
corner gets a 14 px 45-degree chamfer (12 px at the plate's top left, whose
24 px top edge allows at most half of it), the concave corners where tabs and grip
meet the plate stay sharp. The QML draws exactly that polygon (same
coordinates, see `outline` in `shell.qml`) on a transparent 760x480 window, so
the plugin's border and shadow follow the painted edge. With the plugin option
`input = 1`, clicks between the tabs and around the grip go to the window
below.

## Run

```sh
quickshell -p examples/cut-plate/shell.qml     # or ./run.sh
```

## Hyprland config

```lua
local hyprshapes = require("hyprshapes")
local M = { title = "^(hyprshapes-demo:cut-plate)$" }
hl.window_rule({ match = M, float = true, size = "760 480" })
hyprshapes.rule(M,
    "rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14")
```

(or `dofile("/path/to/examples/cut-plate/hyprland.lua")`)

Without a rule, shape the running window by hand:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:cut-plate", "rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14")'
```

Launcher commands (`foot`, `firefox`, ...) are in the `apps` list at the top
of `shell.qml`; edit them to taste.
