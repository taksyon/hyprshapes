# triad-player

A triangular now-playing widget. Play/pause sits at the centroid, previous
and next in the bottom corners, an animated neon gradient (blended with the
track's album art when the player gives one) fills the triangle, and the
track progress runs as a glowing edge clockwise around the perimeter from
the apex.

It uses `Quickshell.Services.Mpris` (the playing player, else the first);
with no MPRIS player running it falls back to a demo track list.

**hyprshapes features:** a `poly:` part with `round:` corners, `input = 1`
pointer pass-through outside the triangle. The window draws only inside the
same rounded triangle (tangent arcs of radius 22, flattened finely) and is
transparent elsewhere, so the plugin's border and shadow hug the drawing.

Spec (420x380 window):

```
poly:210 8,412 372,8 372 round:22
```

## Run

```sh
quickshell -p examples/triad-player/shell.qml
# or ./run.sh, which also sets the shape live via hyprctl
```

## hyprland.lua

```lua
local hyprshapes = require("hyprshapes")
hl.window_rule({
    match = { title = "^(hyprshapes-demo:triad-player)$" },
    float = true,
    size = "420 380",
})
hyprshapes.rule({ title = "^(hyprshapes-demo:triad-player)$" }, "poly:210 8,412 372,8 372 round:22")
hyprshapes.config({ input = 1 })
```

Or `dofile("/path/to/examples/triad-player/hyprland.lua")`.

Live, without a rule:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:triad-player", "poly:210 8,412 372,8 372 round:22")'
```

If you change the size or corners, change `tri` / `radius` in `shell.qml`
and the spec together.
