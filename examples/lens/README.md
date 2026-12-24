# lens

A draggable circular magnifier and colour picker. The lens shows a zoomed,
pixel-exact view of the screen beneath it (nearest-neighbour, 2x to 24x,
with a pixel grid from 10x), a crosshair boxing the centre pixel, a neon
bezel with ticks, and the hex colour of the centre pixel in a pill.

**hyprshapes feature:** the `ellipse` part plus pointer pass-through. The
window is fixed at 320x320 and the lens is drawn as the inscribed circle
(centre 160,160, radius 160); `ellipse` is exactly that circle, so
Hyprland's border and shadow trace the rim, and with `input = 1` clicks in
the transparent corners go to the window underneath, which matters for a
tool you park on top of other windows.

The picture comes from Quickshell's `ScreencopyView` capturing the lens's
monitor (`wlr-screencopy` / `ext-image-copy-capture`, both offered by
Hyprland). The lens finds its own position with `hyprctl -j clients`.

| input | action |
|---|---|
| left drag | move the lens; it re-captures when it comes to rest |
| left click | capture again |
| wheel | zoom |
| right click | toggle a live feed (the lens then sees itself: a tunnel effect) |
| middle click | copy the hex colour (needs `wl-copy`) |

In still mode the lens turns fully transparent for about 70 ms while one
frame is captured, so it does not magnify itself; you see a brief blink.

## Run

```sh
quickshell -p examples/lens/shell.qml    # or ./run.sh
```

## Hyprland config (`hyprland.lua`, or `dofile` the bundled one)

```lua
local hyprshapes = require("hyprshapes")
hl.window_rule({ match = { title = "^(hyprshapes-demo:lens)$" }, float = true, size = "320 320" })
hyprshapes.rule({ title = "^(hyprshapes-demo:lens)$" }, "ellipse")
hyprshapes.config({ input = 1 })
```

Live, without a rule:

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:lens", "ellipse")'
```
