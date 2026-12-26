---
name: hyprshapes
description: Build windows and widgets that aren't rectangles on Hyprland (circle, hexagon, cut corners, speech bubble, cross, any polygon) with the hyprshapes plugin. Use when designing a shaped Quickshell/QML widget, dock, dial or panel for Hyprland, or when a hyprshapes rule or shape string isn't working.
license: GPL-3.0-only
---

# hyprshapes: shaped windows on Hyprland

Two halves have to match:

1. **Your window draws the shape itself** and is transparent outside it.
2. **hyprshapes gets the same outline as a string.** Hyprland's border, shadow and (optionally) pointer area then follow it.

The plugin never cuts pixels. Give an ordinary app a shape and its full rectangle still shows.

## 1. Is it loaded?

```sh
hyprctl eval 'error(hl.plugin.hyprshapes.status())'
```

`eval` prints only `ok` or an error, so the status arrives as an error with a non-zero exit code. That is success: look for `hyprshapes 1: enabled=1`. `attempt to index a nil value` means not loaded.

It needs Hyprland 0.57+ with the Lua config. Installing takes root and a trust prompt, so ask the user to run:

```sh
hyprpm update && hyprpm add https://github.com/taksyon/hyprshapes && hyprpm enable hyprshapes
```

and add to `hyprland.lua`: `hl.on("hyprland.start", function() hl.exec_cmd("hyprpm reload -n") end)`. For Arch, Nix or source builds, see the README. Rebuild after every Hyprland update.

hyprpm doesn't install the Lua helper used below. Copy the repo's `lua/hyprshapes.lua` next to `hyprland.lua`.

## 2. Draw it

`shell.qml`, run with `quickshell -p ./shell.qml`:

```qml
import QtQuick
import QtQuick.Shapes
import Quickshell

ShellRoot {
    FloatingWindow {
        title: "my-widget"
        color: "transparent"
        implicitWidth: 320
        implicitHeight: 160
        minimumSize: Qt.size(320, 160)
        maximumSize: Qt.size(320, 160)

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: "#e6101a2e"
                // same points as the spec, first one repeated to close
                PathPolyline {
                    path: [Qt.point(24, 0), Qt.point(320, 0), Qt.point(320, 136),
                           Qt.point(296, 160), Qt.point(0, 160), Qt.point(0, 24), Qt.point(24, 0)]
                }
            }
        }
        Text { anchors.centerIn: parent; text: "hello"; color: "white" }
    }
}
```

Paint nothing outside the outline, and no border: the plugin draws one just outside it.

## 3. Give Hyprland the outline

In `hyprland.lua`, after any rounding, border or shadow rules (the later rule wins):

```lua
local hyprshapes = require("hyprshapes")
local mine = { title = "^(my-widget)$" }
hl.window_rule({ match = mine, float = true, size = "320 160" })
hyprshapes.rule(mine, "poly:24 0,320 0,320 136,296 160,0 160,0 24")
hyprshapes.config({ input = 1 })   -- clicks pass through the empty parts; affects every shaped window
```

Use `hyprshapes.rule`, not a bare `hyprshapes = ...` field: it also hides Hyprland's rectangular border. If blur is on, it fills the whole rectangle: pass `{ no_blur = true }` as a third argument.

To try a shape live (lasts until `clear(window)` or the window closes):

```sh
hyprctl eval 'local ok, e = hl.plugin.hyprshapes.set("title:my-widget", "rect cut:24"); if not ok then error(e) end'
```

Without that check a refused shape still prints `ok`.

## 4. Shape strings

`part | part ... modifiers`, in logical px from the window's top left.

| Part | Shape | Draw it in QML as |
|---|---|---|
| `rect` | whole window; add `cut:` or `round:` | `round:N`: `Rectangle` with `radius: N` |
| `ellipse` or `ellipse:X,Y,W,H` | ellipse filling the window or box | square box: `Rectangle` with `radius: width / 2` |
| `poly:X Y,X Y,...` | polygon, 3 to 64 points | `PathPolyline`, same points |
| `rects:X,Y,W,H;X,Y,W,H` | union of up to 32 boxes | the union's outline |
| `cross:W,H` | centred bars: vertical `W` wide, horizontal `H` high | 12-point polygon |
| `hole:X,Y,W,H` | cut out of the rectangle parts | leave it transparent |
| `input` | the app's own input region (Quickshell `mask`) | same boxes as the mask |

- **Numbers:** `N`, `N%` of the window, or `-N` measured from the far edge. `ellipse:10,10,-10,-10` is a 10 px inset.
- **Corners:** `cut:N` or `round:N` at the end, one per string, px only. `N/M` sets concave corners to `M` (default 0). Each takes at most half of its edge.
- **Other modifiers:** `nodraw` (pointer area only), `debug` (magenta outline).

Easiest exact match: put every corner in a `poly:` with no modifier and draw the same points.

Common refusals:

- `poly:` and `ellipse` parts whose **bounding boxes** overlap each other or a rectangle part, even if the shapes don't touch. Draw one polygon instead.
- More than 16 parts or 8 separate outlines.

## 5. Did it work?

Run the status command from step 1 with the widget open. Its line should read like:

```
"my-widget": "poly:24 0,..." from rule shaped, 1 contours, 6 segments, builtin_border=hidden, offset=0,0
```

| You see | Fix |
|---|---|
| no line for the window | the title or class doesn't match, or the config hasn't reloaded (`hyprctl reload`) |
| `error: ...` or `no shape: ...` | the string was refused; the reason follows. `set()` returns true for some of these, so always check here |
| `not shaped: tiled` | add `float = true`. Fullscreen, maximised, grouped and X11 windows aren't shaped either |
| `builtin_border=visible` | use `hyprshapes.rule` |
| `input=0` | `hyprshapes.config({ input = 1 })` in the config; it resets on every reload |

Status can't see your drawing. Add ` debug` to the string and screenshot that part of the **screen**: the magenta line should sit on the edge of what you drew. Captures of a single window leave the outline out.

Working widgets to copy from are in the repo's `examples/`. Full reference: `README.md`.
