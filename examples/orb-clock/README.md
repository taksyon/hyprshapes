# orb-clock

A circular analog clock: glass orb with a neon gradient ring, a smoothly
sweeping second hand (updated every frame), a pink day-progress arc that
runs from midnight at the top, digital time and date, and three world-time
readouts (UTC, Tokyo, New York, fixed offsets without DST).

**hyprshapes feature:** the `ellipse` part. The window is fixed at 360x360
and the orb is drawn as the inscribed circle (centre 180,180, radius 180);
`ellipse` is exactly that circle, so Hyprland's border and shadow trace the
orb, and with `input = 1` clicks in the transparent corners go to the
window underneath.

## Run

```sh
quickshell -p examples/orb-clock/shell.qml    # or ./run.sh
```

## Hyprland config (`hyprland.lua`, or `dofile` the bundled one)

```lua
local hyprshapes = require("hyprshapes")
hl.window_rule({ match = { title = "^(hyprshapes-demo:orb-clock)$" }, float = true, size = "360 360" })
hyprshapes.rule({ title = "^(hyprshapes-demo:orb-clock)$" }, "ellipse")
hyprshapes.config({ input = 1 })
```

Live, without a rule:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:orb-clock", "ellipse")'
```

## Variant: elliptical moon-phase dial

Make the window e.g. 420x300 and draw an ellipse filling it (scale the
Canvas context by `width/height` before the `arc` calls); the same
`ellipse` spec follows it, as it is the window's inscribed ellipse. For a
dial sitting in a box, use `ellipse:B`, e.g. `ellipse:10,10,-10,-10`
(a 10 px inset on every side; `-10` as a size reaches to 10 px from the
far edge).
