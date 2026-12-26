# hyprshapes examples

Eight small Quickshell widgets, each built around one shape.

The idea is the same in every one: the window **draws itself** in a
shape (transparent everywhere else), and hyprshapes tells Hyprland the
**same outline**, so the border, the shadow and the pointer hit area
follow what you see instead of the window's rectangle. Each `shell.qml`
paints exactly the geometry of its spec, so the two line up.

## Setup

1. Load the plugin (hyprpm or `hyprshapes.load(...)`, see the top-level
   [README](../README.md#quick-start)).
2. Load the rules: either one example's `hyprland.lua`, or all of them:

   ```lua
   HYPRSHAPES_EXAMPLES = "/path/to/hyprshapes/examples"   -- optional, defaults to this file's dir
   dofile(HYPRSHAPES_EXAMPLES .. "/hyprland.lua")
   ```

   Put this after your own rounding/border/shadow rules. Each snippet
   floats and sizes its window (matched on the title
   `hyprshapes-demo:<name>`) and calls `hyprshapes.rule(...)`.
3. Pointer pass-through needs `hyprshapes.config({ input = 1 })`. Every
   snippet sets it; note that it is a global option.
4. Run one example with `./<name>/run.sh`, or all with `./run-all.sh`
   (`./run-all.sh stop` stops them). Needs `quickshell`; morph-blob also
   needs `python3`.

Live changes: `hyprctl eval 'hl.plugin.hyprshapes.set("title:hyprshapes-demo:<name>", "<spec>")'`
and `...clear("title:hyprshapes-demo:<name>")`.

To see or change a shape by hand, open the widget in the
[shape editor](../README.md#the-shape-editor), which also has these shapes
under "Start from":
`../editor/hyprshapes-editor --spec "poly:210 8,412 372,8 372 round:22" triad-player/shell.qml`

## orb-clock

A neon glass analog clock with a day-progress arc and world-time readouts.

- Spec: `ellipse` (360x360 window)
- Shows: the bare `ellipse` form, the window's inscribed circle; clicks in
  the corners pass through.
- Run: `./orb-clock/run.sh`

## triad-player

An MPRIS media player in a rounded triangle, with the progress bar running
round its edge.

- Spec: `poly:210 8,412 372,8 372 round:22` (420x380)
- Shows: `poly:` with `round:N` corners.
- Run: `./triad-player/run.sh`

## cross-dpad

A d-pad: up/down for volume, left/right for workspaces, centre to mute,
wheel for brightness.

- Spec: `cross:30%,30% cut:18/8` (320x320)
- Shows: `cross:` with percentage arms and `cut:N/M` (different chamfers
  for convex and concave corners).
- Run: `./cross-dpad/run.sh` (uses `wpctl`, `brightnessctl` if present)

## morph-blob

A blob whose outline writhes with system load, re-shaped 25 times a second.

- Spec: a live 40-point `poly:` from `morph.py`; starts as
  `ellipse:90,90,300,300` (480x480)
- Shows: driving the shape at runtime with `hl.plugin.hyprshapes.set()`.
- Run: `./morph-blob/run.sh [--hz N] [--points N]` (`morph.py --dry-run` prints specs)

## hex-hive

Seven hexagon cells in one window: clock, CPU, memory, temperature,
battery, network, load.

- Spec: seven `poly:` hexagons joined with ` | `, `round:10` (400x380)
- Shows: unions of parts, and pass-through in the gaps. The gaps are wide
  because `poly:` parts may not have overlapping bounding boxes.
- Run: `./hex-hive/run.sh`

## speech-bubble

A glass speech bubble that pops up at the pointer with a message, or opens
as a scratch note.

- Specs: say `poly:0 0,440 0,440 168,108 168,30 216,60 168,0 168 round:22/10`;
  think `rects:0,0,440,168 | ellipse:54,176,26,20 | ellipse:30,200,16,16 round:22/10` (440x220)
- Shows: `round:N/M` concave fillets, and an app switching its own shape.
- Run: `./speech-bubble/run.sh`, or `./speech-bubble/say.sh [--think] [--timeout N] message`

## cut-plate

A sci-fi control plate with tabs (SYS / LAUNCH / NET) and an exit grip.

- Spec: `rects:0,40,720,440;24,0,150,40;186,0,150,40;348,0,150,40;720,180,40,120 cut:14` (760x480)
- Shows: `rects:` unions and `cut:N` (clamped to half an edge: 12 px at
  the top-left corner).
- Run: `./cut-plate/run.sh`

## lens

A round pixel magnifier with a colour picker. Drag it, wheel to zoom,
middle click to copy the hex.

- Spec: `ellipse` (320x320)
- Shows: a shaped window over live screen content (Quickshell
  `ScreencopyView`).
- Run: `./lens/run.sh`

## Status

These have been checked statically (spec parser, Quickshell and Hyprland
sources, qmllint where possible) but not yet run in a live session.
