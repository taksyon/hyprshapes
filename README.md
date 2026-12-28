<p align="center"><img src="docs/branding/banner.png" alt="hyprshapes: borders, shadows and pointer pass-through for Hyprland windows that aren't rectangles" width="100%"></p>

# hyprshapes

A Hyprland plugin for windows that aren't rectangles. Windows can be a
cross, cut corners, a union of rectangles, a polygon, an ellipse, or the
app's own input region. hyprshapes gives Hyprland's side of such a window
the same shape:

- a **border** and a **shadow** along the outline, in place of Hyprland's
  rectangle;
- optionally, **pointer pass-through**: clicks and hovers in the empty
  parts of the shape go to whatever is underneath.

It is a tool for windows that are *designed* with a shape and are
see-through outside it: widgets, shell surfaces, docks, dials, apps made
that way. It does not cut an ordinary app's pixels to a shape (see
[What the plugin leaves alone](#what-the-plugin-leaves-alone)).

![Eight shaped windows on one Hyprland desktop: a chamfered launcher plate, a round clock, a hexagon hive, a morphing blob, a triangle player, a magnifier lens, a speech bubble and a cross d-pad](docs/shots/overview.png)

![Five more shaped windows, the desk widgets of a desktop shell: a tabbed plate of launcher keys, a triangle music player with a dial and two key feet, a clock on two leaning shards, a honeycomb of CPU cells and a three-bladed gauge](docs/shots/widgets.png)

Shaped windows at work in a full desktop shell: desk widgets in progress,
each one a single window with the outline you see. (Photographed in that
shell's own test rig, not by this repository's CI.)

Requires **Hyprland 0.57 or later** (Lua config) on the GL renderer.

## Examples

[examples/](examples/README.md) has eight Quickshell widgets. Each one draws
itself in a shape, and hyprshapes gives Hyprland the same outline, with the
border, the shadow and pointer pass-through all following it.
`examples/run-all.sh` starts them all.

<table>
<tr><td align="center" width="50%"><img src="docs/shots/orb-clock.png" alt="Orb clock"><br><b>Orb clock</b><br><code>ellipse</code></td><td align="center" width="50%"><img src="docs/shots/triad-player.png" alt="Triangle media player"><br><b>Triangle media player</b><br><code>poly:… round:22</code></td></tr>
<tr><td align="center" width="50%"><img src="docs/shots/hex-hive.png" alt="Hexagon system monitor"><br><b>Hexagon system monitor</b><br><code>poly:… | poly:… (7 cells)</code></td><td align="center" width="50%"><img src="docs/shots/morph-blob.png" alt="Morphing blob, reshaped live from Python"><br><b>Morphing blob, reshaped live from Python</b><br><code>poly:… via set()</code></td></tr>
<tr><td align="center" width="50%"><img src="docs/shots/cut-plate.png" alt="Chamfered launcher plate"><br><b>Chamfered launcher plate</b><br><code>rects:… cut:14</code></td><td align="center" width="50%"><img src="docs/shots/cross-dpad.png" alt="Cross d-pad"><br><b>Cross d-pad</b><br><code>cross:30%,30% cut:18/8</code></td></tr>
<tr><td align="center" width="50%"><img src="docs/shots/speech-bubble.png" alt="Speech-bubble note"><br><b>Speech-bubble note</b><br><code>poly:… round:22/10</code></td><td></td></tr>
</table>

The screenshots are taken by CI in a NixOS VM running stock Hyprland 0.57
with software rendering (`tests/vm/examples-test.nix`). The magnifier lens
is only in the overview: it needs screen capture, and the VM doesn't have it.

## Install

A plugin only loads into the exact Hyprland it was built against, so
rebuild it after every Hyprland update. hyprpm does that for you.

### hyprpm (any distro)

```sh
hyprpm update                 # fetches headers for the running Hyprland
hyprpm add https://github.com/taksyon/hyprshapes
hyprpm enable hyprshapes
```

Then load your plugins at start in `hyprland.lua`:

```lua
hl.on("hyprland.start", function() hl.exec_cmd("hyprpm reload -n") end)
```

After a Hyprland update, run `hyprpm update`.

### Arch Linux (AUR)

```sh
cd packaging/arch && makepkg -si   # builds the latest commit
```

This installs `/usr/lib/hyprland/plugins/hyprshapes.so`, the Lua helper
at `/usr/share/hyprshapes/hyprshapes.lua` and the
[shape editor](#the-shape-editor) (which needs `quickshell`). Load it from `hyprland.lua` with
`hl.plugin.load("/usr/lib/hyprland/plugins/hyprshapes.so")`.

### Nix

```nix
# flake input
hyprshapes.url = "github:taksyon/hyprshapes";
# build it against the Hyprland you run
hyprshapes.packages.${system}.hyprshapes.override { hyprland = config.programs.hyprland.package; }
```

That gives you `lib/libhyprshapes.so` and `share/hyprshapes/hyprshapes.lua`.
Load it with `hl.plugin.load("${pkg}/lib/libhyprshapes.so")` in your
`hyprland.lua`. The [shape editor](#the-shape-editor) is a package of its own,
`hyprshapes.packages.${system}.hyprshapes-editor`.

### From source

You need the Hyprland headers (`pkg-config hyprland`, which comes with
Hyprland or its `-devel` / `-dev` package), pixman, libdrm, and g++ 14 or
later (C++26).

```sh
make                          # hyprshapes.so
make test                     # unit tests, no Hyprland needed
sudo make install             # /usr/lib/hyprland/plugins, the Lua helper, the editor
```

## Quick start

Copy `lua/hyprshapes.lua` next to your `hyprland.lua` (or use the
installed `/usr/share/hyprshapes/hyprshapes.lua` on `package.path`):

```lua
local hyprshapes = require("hyprshapes")
-- skip load() if hyprpm loads the plugin
hyprshapes.load("/usr/lib/hyprland/plugins/hyprshapes.so")

-- after your own rules for rounding, borders and shadows (the later rule wins)
hyprshapes.rule({ class = "^(org\\.example\\.Plate)$" }, "rect cut:14")
hyprshapes.rule({ class = "^(org\\.example\\.Dial)$" }, "cross:60%,40% cut:12")
hyprshapes.rule({ class = "^(my-widget)$" }, "input")   -- follow the app's input region
hyprshapes.config({ input = 1 })                         -- pointer pass-through

-- at runtime:
hl.plugin.hyprshapes.set("class:org.example.Dial", "ellipse")   -- overrides the rule
hl.plugin.hyprshapes.clear("class:org.example.Dial")            -- back to the rule's shape
```

`hyprshapes.rule(match, spec)` adds `hl.window_rule({ match = match,
hyprshapes = spec, rounding = 0, border_color = "rgba(00000000)
rgba(00000000)", no_shadow = true })`. That hides Hyprland's own border,
shadow and rounding, which would otherwise draw the rectangle round the
shape. A bare `hyprshapes = ...` rule works too, but Hyprland's rectangular
border is still drawn round the window (`status()` reports
`builtin_border=visible`).

The helpers do nothing (and return `false`) while the plugin isn't loaded.
That matters at login: Hyprland reads the config once before it loads any
plugin, and `hyprshapes` is an unknown rule field on that first read.
Loading a plugin triggers a config reload, so the rules then apply.

Check what is going on with
`hyprctl eval 'error(hl.plugin.hyprshapes.status())'`. `hyprctl eval`
prints only `ok` or an error, so `status()` is passed to `error()` to see
its text.

## The shape editor

![The shape editor: a loaded widget in the middle with the outline and its handles over it, the parts of the shape and their numbers on the right, the spec and the rule it makes below](docs/shots/editor.png)

`hyprshapes-editor` draws a shape with the mouse and gives you the spec, or
the whole rule, to paste into `hyprland.lua`. It is a
[Quickshell](https://quickshell.org) app (0.3 or later): that is the only
thing it needs, and only the editor needs it, not the plugin.

```sh
hyprshapes-editor                         # installed (Arch package, make install)
nix run github:taksyon/hyprshapes#hyprshapes-editor
editor/hyprshapes-editor                  # from a checkout, nothing to build
hyprshapes-editor --spec "rect cut:14" --size 420x300 my-widget.qml
```

- **Parts.** Every part of the language below has handles: the corners and
  points, a box's eight sides, a cross's bars, how much is cut or rounded.
  Each number is also a field, with its unit (px or %) and the edge it is
  measured from; changing either keeps the place. Hold Alt while dragging to
  leave the grid and the snapping, Shift to go straight.
- **One corner on its own.** The language has one `cut:` or `round:` for the
  whole shape. To treat a single corner, turn the part into a polygon and cut
  or round that point: it is written as points.
- **Sizes.** Drag the sample window, or run it from its smallest to its
  largest size, to see what per cent and far edges do. Sizes at which there
  would be no shape are listed.
- **Your widget inside.** Open a `.qml` file (or drop it on the canvas) and
  it is shown live under the outline, loaded again whenever it changes. An
  Item is shown as it is; of a `FloatingWindow` or `PanelWindow`, at the root
  or inside a `ShellRoot`, the content is shown and the window itself never
  opens. Its size and its `mask` (the region an `input` shape follows) are
  taken over. **Loading a file runs its code, as you**: the editor asks
  first, and never loads one by itself. An error that keeps it from loading
  is shown on the canvas; what it says while it runs goes to the terminal.
  A QtQuick `Window` inside another item does open. A widget that needs a
  whole shell round it, or an app that is not QML, can be shown as a picture
  instead.
- **Out again.** Copy the spec, the `hyprshapes.rule(...)` line or a `set()`
  call, or save it as a file of its own. A pasted spec, rule or whole Lua
  file with one in it (Ctrl+V) can be edited. The editor never writes to
  Hyprland's config.
- **Try it**, off until pressed, opens a window of the editor's own and has
  the running plugin give it the shape, through `hyprctl eval`.

Keys: Ctrl+Z / Ctrl+Shift+Z, Escape in a drag to give it up, arrows (Shift:
by 10), Delete, `[` and `]` for the point before and after, `G` grid, `S`
snapping, Ctrl+wheel zoom, Ctrl+0 fit, Ctrl+E type the spec, Ctrl+C copy it,
Ctrl+Shift+C copy the Lua, Ctrl+V paste, Ctrl+O open, Ctrl+S save, Ctrl+T try
it.

The editor works a spec out with its own copy of the plugin's code, in
JavaScript. `make test` holds the two to each other over thousands of specs
and sizes.

## The shape language

```
spec := part (" | " part)* mod*
part := input | rect | rects:B;B;... | poly:X Y,X Y,... | hole:B
      | ellipse | ellipse:B | cross:W,H | off
B    := X,Y,W,H
num  := N | N% | -N      % of the window's width or height
mod  := cut:N[/M] | round:N[/M] | nodraw | debug
```

Coordinates are logical px from the window's top left: the top left of
the box Hyprland draws and hit-tests, which in Hyprland 0.57.2 is also the
top left of the app's surface (Hyprland draws an app's client-side shadow
inside the box too; such an app's xdg geometry offset is logged as a
warning when it is given a shape).

| part | |
|---|---|
| `input` | the window's own input region (`wl_surface.set_input_region`, Quickshell's `mask`): rectangles the app sets, following its every frame. No region set (an infinite one) is no shape: every such window's state before its first commit with a region, so it is a debug line in the log, not an error |
| `rect` | the whole window (with `cut:` or `round:`, a window with cut or rounded corners) |
| `rects:B;B;...` | the union of rectangles, at most 32 (more become their bounding box) |
| `poly:X Y,X Y,...` | a polygon, at most 64 points; it may not overlap the other parts |
| `hole:B` | a rectangle cut out of the rectangle parts |
| `ellipse`, `ellipse:B` | the inscribed ellipse of the window, or of a box |
| `cross:W,H` | a vertical bar `W` wide and a horizontal bar `H` high, centred, each the window's full length |
| `off` | explicitly no shape (overrides a rule from `set()`) |

A size written `-N` reaches to `N` from the far edge (`-0` to the edge); a
position written `-N` is measured from the right or bottom. Rectangles are
cut to the window; a polygon or ellipse wholly outside it is an error.

| mod | |
|---|---|
| `cut:N[/M]` | cut corners: convex ones `N` px along each edge, concave ones `M` (default 0) |
| `round:N[/M]` | rounded corners: an arc of radius `N` at convex corners, `M` at concave ones (default 0), touching both edges whatever the corner's angle |
| `nodraw` | pass-through only: no border, no shadow from the plugin |
| `debug` | a 1 px magenta line on the outline instead of the border |

A cut or an arc takes at most half of each edge next to its corner, so
neighbouring corners never run into each other. At a right angle an arc
of radius `N` takes `N` px of each edge; at a sharper corner it takes more
(`N * tan(turn / 2)`, the turn being how far the outline changes direction
there), so a pointed tip without that much edge gets the largest radius
that fits, and one sharper than 10 degrees is cut across instead: a needle
loses its point. `poly:0 40%,100% 50%,0 60% round:30` on a 400x300 window,
a tip of under 9 degrees, ends flat about half way along; leave `round:`
off a shape like that, or give the tip more angle.

Only neighbours are kept apart. In a concave shape a cut or an arc can
reach an edge that is not next to its corner, when a part is thinner than
the amount asked for: `rects:0,0,10,300;0,290,300,10 round:40`, an L of
10 px walls, gets an outer arc that passes the inner corner, and the
outline crosses itself there. Keep the amount under the thinnest part's
width; convex shapes are never affected.

Curves (an ellipse, `round:` corners) are drawn and hit-tested as straight
segments, as many as keep them within a quarter of a device px of the true
curve on the window's monitor (0.25 / scale logical px): 16 to 256 for an
ellipse (about 80 for 400x300 at scale 1.6, about 170 for one filling a
2880x1800 panel), up to 64 a corner. `status()` gives the count.

Limits: 4096 characters, 16 parts, 8 contours, 512 segments (a shape whose
curves would pass that is made coarser until it fits). A spec that doesn't
parse, an empty result, or one past a limit leaves the window a rectangle
and says why in Hyprland's log (as an error) and in `status()`. A shape
never makes a window invisible.

The border and the shadow are each drawn from a picture of their own, at
most 8192 device px a side (less if the GPU's textures are smaller): the
shape's bounds with the border round them, for the shadow with its range
and offset too. A window too large for that (a shape more than about 5100
logical px wide at scale 1.6) is drawn without that part: no shadow, or no
outline at all, which with `hyprshapes.rule` means no border, Hyprland's own
being hidden. Hyprland's log has a warning, once for the window; the
pointer still follows the shape.

## Lua

| | |
|---|---|
| `hl.plugin.hyprshapes.version()` | `1` |
| `hl.plugin.hyprshapes.set(window, spec)` | `true`, or `false, error`. `window` an `HL.Window`, a selector (`"address:0x..."`, `"class:foot"`) or nil for the focused one |
| `hl.plugin.hyprshapes.clear(window)` | back to the rule's shape |
| `hl.plugin.hyprshapes.get(window)` | `spec, outline, why`: the outline in global logical px (as `hyprctl -j clients`' `at`), a list of contours, each `{x1, y1, x2, y2, ...}`; nil and a reason when the window is drawn as a rectangle |
| `hl.plugin.hyprshapes.status()` | the options, the hook, every window with a shape, as text |

`hyprctl eval` prints only `ok` or an error, so from a shell:
`hyprctl eval 'error(hl.plugin.hyprshapes.status())'` (the error is the text).
It also goes to Hyprland's log.

## Options

| Option | Default | |
|---|---|---|
| `enabled` | `1` | `0`: every window a rectangle again (the decorations come off) |
| `draw` | `1` | border and shadow along the outline (`nodraw` turns them off per window) |
| `input` | `0` | `1`: the pointer goes through the empty parts. `0` here and after every reload until your config sets `1` again (the config is read again on every reload, so a `hyprshapes.config({ input = 1 })` line keeps it on), so a reload leaves the corners taking the pointer, as without the plugin |
| `shadow` | `1` | the outline's shadow, while `decoration:shadow:enabled` is on |
| `on_tiled` | `0` | `1`: tiled windows keep their shape |
| `on_maximized` | `0` | `1`: maximised windows keep their shape |
| `debug` | `0` | `1`: every shape outlined by a magenta line |

## What is drawn, and where not

The border is drawn outside the outline, `general:border_size` wide, in
`general:col.active_border` / `inactive_border` (gradients and angle
included, blended in OkLab as Hyprland does), fading between them on focus
over the `border` animation's time (linearly). With `border_size` 0 there
is no border, as in Hyprland (not a hairline along cuts and curves either);
the shadow is still drawn. Per-window `border_color`
rules are not followed: the helper uses them to hide Hyprland's own. The
shadow follows `decoration:shadow:range`, `render_power`, `offset` and
`color` / `color_inactive`; not `scale` or `sharp`.
It is filled as Hyprland's is for a rectangle: solid over everything the
shape, moved by `offset` and grown by the border, covers, fading out over
`range` round that, and left out where the shape itself is (Hyprland leaves
the window's box out of its own). Its colour is made the way Hyprland's
shadow shader makes it: `color` (or `color_inactive` for a window without
focus, when that is set) as the gradient it may be, across the shadow's
whole box, and multiplied by its alpha in linear light when Hyprland's
`render:cm_enabled` is on (the default), which is what makes a translucent
coloured shadow glow as it does round an ordinary window, far brighter
than the colour times its alpha. With two colours the whole shadow fades
from one to the other on focus over the `fadeShadow` animation's time
(linearly). Neither fade runs with that animation off or with
`animations:enabled` off: the colour changes at once, as Hyprland's does.
The gradients' own turning (`borderangle`, `shadowangle`) is not followed.

Next to Hyprland's shadow on a rectangle of the same size, a `rect`
shape's is the same picture, colour for colour, along the straight edges,
to within a device px of falloff at a fractional scale (Hyprland cuts the
scaled range to whole px), and a little tighter at the corners, where this
border is round. A window that is not opaque (an opacity rule, a fade in)
gets its shadow as Hyprland would draw it once its alpha has stood still
for a frame; while the alpha moves, a coloured shadow is a little fainter
than Hyprland's would be.
The outline is redrawn in the next frame when the shape changes (`set()`,
`clear()`, a rule, an `input` window committing another region), an option
it is drawn with does, or the focus does; nothing else about the window
has to.

On the pixel grid the outline does what Hyprland does with its own boxes:
at a fractional scale (1.6, 1.25) Hyprland rounds a window's box to whole
device px, edge by edge, and draws the app's picture and its border there.
The outline's straight horizontal and vertical edges, and the window's own
four edges, are put on those same px, so a `rect` shape's border is
Hyprland's border px for px (but for the outer corners, which are round
here and square there), crisp and flush with the app's picture wherever
the window stands; a border is `round(border_size * scale)` px wide, as
Hyprland's. Cuts and curves run between those edges and are antialiased
over one device px. `get()` and the hit test stay in logical px, so they
can differ from the picture by up to one device px.

Shapes apply to floating windows. Not shaped (drawn as the rule says
otherwise, which with `hyprshapes.rule` is without a border): fullscreen,
maximised (unless `on_maximized`), tiled (unless `on_tiled`), grouped and
X11 windows. Hyprland itself leaves the decorations out of a window
screen-share or capture, and of fullscreen. The outline is drawn in the
window's close animation, so it fades with it. A window drawn with its
shape fades out with its outline.

While Hyprland animates a window to another size (opening, a resize
animation), the shape stays at the size the app last committed and is
stretched over the box with the app's picture, outline and pass-through
alike; it is worked out again at the new size once the box settles.

## What the plugin leaves alone

The window's picture. A shape is meant for a window whose own drawing
already has it, see-through outside the outline: then the border, the
shadow and the pointer agree with what is on screen. An ordinary app
paints its whole rectangle, and given a shape it goes on doing so: the
outline is drawn across its picture, and the parts of the picture outside
it stay on screen (with `input` on, the pointer goes through them all the
same). Cutting an app's pixels to a shape is left out on purpose: a window
made as a rectangle is best left one, and there is no option for it.

Blur is behind the window's whole box too, unless the window limits it
(Quickshell windows can, with `HyprlandWindow.visibleMask`) or has none
(`no_blur`). Also unchanged: dim_around, and anything else that draws a
window by its box (overviews, task switchers), where it stays a rectangle. HDR
monitors get the outline in sRGB, and a shadow's colour multiplied by its
alpha plainly there (Hyprland uses the monitor's own curve).
`render:cm_enabled` changed while Hyprland runs leaves a shaped window's
shadow a different colour from an ordinary window's until Hyprland is
restarted (Hyprland keeps the shader it compiled at start, as that option
says it does; the plugin reads the option as it stands). A shadow offset
that is not a number draws no shadow (Hyprland 0.57.2 itself aborts on
one as soon as it draws an ordinary window's shadow, plugin or no
plugin).

## Pointer pass-through

With `input = 1`, one hook on Hyprland's window hit test
(`CViewHitTester::windowAtInternal`) asks again with the shaped window left
out whenever the point is outside its shape, outside Hyprland's own border
grab area round the outline (`resize_on_border`: `border_size +
extend_border_grab_area`) and not on one of its popups. That covers
hover, clicks, scrolling, touch, tablets, drag-and-drop targets and focus
follows mouse. The window under the empty part is asked about as it is: it
is not asked about its own shape in turn. When an `input` shape changes
under a pointer that stands still (a sliding tray), the pointer is looked
at again within 50 ms.

Not covered: a button held down (Hyprland keeps sending to the window that
got the press), where a window dragged with the mouse is dropped, and
which window gets focus where a window moved silently to another
workspace stood (those callers already leave one window out, so the
corner stays the shaped window's: a drop there doesn't go into a group
underneath; the drag itself crosses corners freely), a confined pointer, popup menus' grabs, and subsurfaces outside
the shape. `input:follow_mouse_shrink` isn't applied round the outline.

The hook goes in when `input` becomes 1 and comes out at 0 and when the
plugin unloads. If Hyprland's function can't be found or hooked, or
anything inside the hook fails, pass-through switches off with a
notification and the pointer works as it always did, until the next config
reload. Outlines fail the same way (a shader that won't compile): off, with
a notification. Each reason is shown once a session (a missing function
would otherwise come back after every reload); the log has every time.

Getting out of a bad state: `hl.config({ plugin = { hyprshapes = { enabled
= 0 } } })` takes every shape
away; `hyprctl plugin unload` (or `hyprpm disable hyprshapes`) unloads the
plugin; a crash restarts Hyprland in safe mode, without plugins. Without
the plugin `hyprshapes.rule` adds nothing, so after the reload an unload
brings, those windows are rectangles with Hyprland's own border again.

## Development

- `make test`: the unit tests (the shape language, the outline geometry,
  hit testing, the draw decisions). They are plain C++ and need no
  Hyprland. With `node` there, also the editor's shape code against the
  plugin's (`tests/editor/compare.mjs`).
- `tests/editor/run.py`: the editor used with mouse and keyboard in a
  headless sway of its own (the flake check `editor`).
- `nix flake check`: all of these, plus a NixOS VM test that runs the
  plugin in a real Hyprland. The VM test is in [tests/vm](tests/vm).
- `nix develop`: a shell with the Hyprland headers.

Source layout: `src/main.cpp` registers the plugin and its options,
`src/Shape.cpp` tracks which windows are shaped, `src/ShapeDecoration.cpp`
draws the border and shadow, and `src/ShapeInput.cpp` hooks the window hit
test for pass-through. `src/shape/` holds the Hyprland-free parts: the
shape language, the geometry and the shaders. `editor/` is the shape editor:
`js/spec.mjs` is its twin of `src/shape/ShapeSpec.cpp` and `ShapeGeom.cpp`
(change them together), `js/model.mjs` what editing does to a spec, `ui/` and
`controls/` the window, `guest/` and `shim/` how a widget is loaded.

## License

GPL-3.0-only, see [LICENSE](LICENSE).
