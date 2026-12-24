# cross-dpad

A game-pad style **cross** control pad for your desktop, drawn in Quickshell
and shaped by hyprshapes.

```
        ┌──▲──┐
        │ VOL │
  ┌─────┘     └─────┐
  ◀ WS     42%   WS ▶      four arms = four controls
  └─────┐     ┌─────┘      centre    = status + mute
        │ VOL │
        └──▼──┘
```

| where | click | hold |
|---|---|---|
| top / bottom arm | volume +5% / -5% (`wpctl`) | repeats |
| left / right arm | previous / next workspace (Hyprland IPC) | repeats |
| centre hub | mute toggle | |
| mouse wheel anywhere on the pad | brightness ±5% (`brightnessctl`) | |

The hub shows volume (outer ring, red when muted), brightness (inner ring),
the focused workspace and the time.

## The hyprshapes feature: `cross:` + `cut:` + pass-through

```
cross:30%,30% cut:18/8
```

- `cross:30%,30%` on the 320x320 window: a 96 px vertical and a 96 px
  horizontal bar, centred (both span 112..208).
- `cut:18/8`: the eight outer corners chamfered 18 px, the four inner
  (concave) corners 8 px.
- Hyprland's border and shadow follow that outline instead of the
  rectangle. `shell.qml` draws exactly the same polygon (antialiased, with
  `Shape.CurveRenderer`) and is transparent everywhere else.
- **With `input = 1` the four empty corners are not part of the window**:
  click, hover and scroll there go straight to whatever is behind the pad.
  Park it over a browser or editor and only the cross itself is in the way.

## Run

1. Load the rules (after loading the plugin):

   ```lua
   dofile(os.getenv("HOME") .. "/path/to/hyprshapes/examples/cross-dpad/hyprland.lua")
   ```

   or paste them:

   ```lua
   local hyprshapes = require("hyprshapes")
   local match = { title = "^(hyprshapes-demo:cross-dpad)$" }
   hl.window_rule({ match = match, float = true, size = "320 320", pin = true })
   hyprshapes.rule(match, "cross:30%,30% cut:18/8")
   hyprshapes.config({ input = 1 })
   ```

2. Start it:

   ```sh
   ./run.sh            # = quickshell -p examples/cross-dpad/shell.qml
   ```

Try other shapes live (the drawing will no longer match, but you can see
the outline change):

```sh
hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:cross-dpad", "cross:30%,30% round:24/10")'
hyprctl eval 'hl.plugin.hyprshapes.clear("title:hyprshapes-demo:cross-dpad")'
hyprctl eval 'error(hl.plugin.hyprshapes.status())'
```

Optional tools: `wpctl` (PipeWire) for volume, `brightnessctl` for
brightness. Without them those readouts show `--` and the arms do nothing;
workspaces still work. If you change the window size, change the spec
percentages and `side` in `shell.qml` together.
