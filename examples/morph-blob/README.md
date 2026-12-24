# morph-blob

A 480x480 neon glass blob that never stops moving: a 40-point organic
polygon that breathes, and swells and writhes harder as system load
(`/proc/loadavg` / CPU count) rises. The clock and load sit in its middle.
hyprshapes draws the border and shadow along the moving outline, and with
`input = 1` clicks outside the blob reach the window below.

Feature shown: the **`poly:` spec driven live** through the runtime API,
`hl.plugin.hyprshapes.set(selector, spec)`, from outside Hyprland.

## How it works

`morph.py` (stdlib only) computes the blob every tick (a sum of a few
drifting sine harmonics in polar form, so the polygon is always simple and
star-shaped round the centre), rounds the points to 0.1 px, and

1. writes points + spec to `$XDG_RUNTIME_DIR/hyprshapes-morph-blob.json`
   (atomic rename),
2. runs `hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:morph-blob", "poly:402.8 240,396.3 264.8,...")'`.

`shell.qml` (Quickshell) reloads that file every 40 ms and fills exactly
those points with a `Shape` (`CurveRenderer`, antialiased) on a transparent
window; its inner rims are the same polygon scaled to 96% / 88%, so no
paint lands outside the outline. Spec and drawing are the same numbers in
the same window px (absolute coordinates, no percentages; window size fixed
at 480x480 on both sides).

### Rate tradeoff

Default 25 Hz (`--hz`). Each update is one `hyprctl` process plus a spec
re-parse and outline rebuild in the compositor; at 20-30 Hz the motion reads
as smooth (it is slow, low-frequency motion) at a few percent of one core.
Higher rates cost proportionally more and gain little; lower rates (10 Hz)
make the border visibly step behind the paint. Drawing and outline can be
up to one tick (~40 ms) apart, because QML polls the file and Hyprland gets
the spec independently; the motion per tick is a pixel or two.
`--points` (3..64, default 40) trades smoothness for cost.

## Run

```sh
# in hyprland.lua (see hyprland.lua here): dofile("/path/to/examples/morph-blob/hyprland.lua")
./run.sh              # quickshell -p shell.qml & python3 morph.py
./run.sh --hz 20 --points 48
python3 morph.py --dry-run   # print specs, no hyprctl
```

Ctrl-C stops both and clears the shape.

## Lua

```lua
local hyprshapes = require("hyprshapes")
hl.window_rule({
    match = { title = "^(hyprshapes-demo:morph-blob)$" },
    float = true,
    size = "480 480",
})
-- starting shape until morph.py takes over; also hides Hyprland's own border
hyprshapes.rule({ title = "^(hyprshapes-demo:morph-blob)$" }, "ellipse:90,90,300,300")
hyprshapes.config({ input = 1 })
```
