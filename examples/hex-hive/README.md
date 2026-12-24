# hex-hive

A honeycomb system monitor: one window, seven glass hexagons with neon
gauges for time, CPU, memory, temperature, battery, network and load,
read straight from `/proc` and `/sys` with Quickshell's `FileView`.

hyprshapes features shown:

- a **union of `poly:` parts** (`" | "`), whose bounding boxes may not overlap (the parser refuses that), so the
  rows stand 122 px apart and every gap is about 36 px;
- **`round:10`** on polygon corners (120 degree corners, so each arc takes
  `10 * tan(30)` = 5.77 px of each edge; shell.qml draws the same arcs);
- the border and shadow follow every cell, and with `input = 1` the
  **pointer passes through the gaps** between them.

The window is a fixed 400x380; the hexagons use integer vertices so the
spec and the painted shape agree to the pixel. Everything outside the
cells is transparent.

## Run

Add the lines from [hyprland.lua](hyprland.lua) (or `dofile()` it), then:

```sh
quickshell -p examples/hex-hive/shell.qml   # or ./run.sh
```

```lua
local hyprshapes = require("hyprshapes")
local match = { title = "^(hyprshapes-demo:hex-hive)$" }
hl.window_rule({ match = match, float = true, size = "400 380" })
hyprshapes.rule(match, "poly:200 130,252 160,252 220,200 250,148 220,148 160 | poly:130 8,182 38,182 98,130 128,78 98,78 38 | poly:270 8,322 38,322 98,270 128,218 98,218 38 | poly:340 130,392 160,392 220,340 250,288 220,288 160 | poly:270 252,322 282,322 342,270 372,218 342,218 282 | poly:130 252,182 282,182 342,130 372,78 342,78 282 | poly:60 130,112 160,112 220,60 250,8 220,8 160 round:10")
hyprshapes.config({ input = 1 })
```

Or at runtime:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:hex-hive", "poly:200 130,252 160,252 220,200 250,148 220,148 160 | poly:130 8,182 38,182 98,130 128,78 98,78 38 | poly:270 8,322 38,322 98,270 128,218 98,218 38 | poly:340 130,392 160,392 220,340 250,288 220,288 160 | poly:270 252,322 282,322 342,270 372,218 342,218 282 | poly:130 252,182 282,182 342,130 372,78 342,78 282 | poly:60 130,112 160,112 220,60 250,8 220,8 160 round:10")'
```

Temperature reads `thermal_zone0`, battery `BAT0`; missing ones show
`--` / `AC`. Hover a cell to light it up.
