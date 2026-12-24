# speech-bubble

A glass speech-bubble toast that pops up at the pointer: a dark gradient
body with a slowly turning neon rim, a pulsing avatar, the time, and an
editable message that types itself in. Use it as a **scratch note** (empty,
stays open) or pop it from a script with a **message** that dismisses itself
after a few seconds (a neon countdown line; hovering pauses it, typing pins
it). Buttons: `think`/`say` swaps the shape live, `pin`, `copy`
(`wl-copy`), `x`. Ctrl+Enter copies the text and closes, Esc closes.

**hyprshapes features:** `poly:` with `round:N/M` (convex and concave
corners), unions with ` | ` (`rects` + two `ellipse:B` parts), and
runtime `hl.plugin.hyprshapes.set()` from the app itself.

The window is a fixed 440x220 (logical px). Its two shapes:

| mode | spec |
|---|---|
| say | `poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10` |
| think | `rects:0,0,440,168 \| ellipse:54,176,26,20 \| ellipse:30,200,16,16 round:22/10` |

`say` is the body and the tail as **one** polygon on purpose. Written as a
union (`rects:0,0,440,168 | poly:60 168,108 168,30 216 round:22`), the
plugin rounds each part's corners separately, so the two base corners of
the tail would be rounded away and leave notches at the seam. As one
outline the junctions are concave corners and `round:22/10` gives them a
10 px fillet, while the tip, too sharp for r=22, gets the largest arc that
fits. `think` is a real union: the parts don't overlap (the plugin refuses
a `poly`/`ellipse` that overlaps another part), so they're separate
outlines, each with its own border and shadow.

`shell.qml` draws the outline with a port of the plugin's corner code
(`applyCorners` in `src/shape/ShapeGeom.cpp`), with exact arcs where the
plugin uses segments within 1/4 device px, so drawing and outline agree.
Nothing is painted outside the shape; the neon rim sits inside it, and
Hyprland's border (drawn by the plugin) goes outside.

## Run

```sh
examples/speech-bubble/run.sh                      # empty scratch note
examples/speech-bubble/say.sh "build finished in 42s"
examples/speech-bubble/say.sh --think --timeout 0 "rebuild the plugin after updating"
make && examples/speech-bubble/say.sh "done" || examples/speech-bubble/say.sh "failed"
```

or `HSB_MESSAGE=... HSB_MODE=say|think HSB_TIMEOUT=secs quickshell -p examples/speech-bubble/shell.qml`.

## Hyprland config (`hyprland.lua`, or `dofile` the bundled one)

```lua
local hyprshapes = require("hyprshapes")
local T = { title = "^(hyprshapes-demo:speech-bubble)$" }
hl.window_rule({
    match = T, float = true, size = { 440, 220 }, pin = true,
    move = { "cursor_x-30", "cursor_y-222" },     -- tail tip at the pointer
    -- move = { "24", "monitor_h-window_h-24" },  -- or the bottom-left corner
})
hyprshapes.rule(T, "poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10")
hyprshapes.config({ input = 1 })                  -- clicks beside the tail go through
```

The app also calls `set()` itself at start and on every mode switch, so the
shape is right without the `hyprshapes.rule` line (you still want the float
rule). By hand:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:speech-bubble", "rects:0,0,440,168 | ellipse:54,176,26,20 | ellipse:30,200,16,16 round:22/10")'
hyprctl eval 'error(hl.plugin.hyprshapes.status())'
```

## Variants

- Tail on the right: mirror the x of every point (`x -> 440 - x`), e.g.
  `poly:0 0,440 0,440 168,380 168,410 216,332 168,0 168 round:22/10`, and
  `sayPoly` in `shell.qml` the same way (keep the points clockwise, as
  above), the `dots` too, and move the window with `cursor_x-410`.
- A longer tail: keep the tip below `bodyH` and inside the window, and
  grow the window (`h`, the `size` rule and the `move` offset).
