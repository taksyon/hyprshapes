#!/usr/bin/env python3
"""morph-blob: an organic polygon that breathes with system load.

Each tick computes one N-point star-shaped blob (polar radius = base +
smooth noise, swelling with /proc/loadavg), then
  1. writes the exact points + spec to $XDG_RUNTIME_DIR/hyprshapes-morph-blob.json
     (atomic rename) for shell.qml to draw, and
  2. hands the same spec to hyprshapes:
     hyprctl eval 'hl.plugin.hyprshapes.set("title:...", "poly:...")'
Both sides use the very same rounded numbers, so drawing and outline agree.

stdlib only.  Ctrl-C clears the shape again.
"""
import argparse
import json
import math
import os
import subprocess
import sys
import time

TITLE = "hyprshapes-demo:morph-blob"
SIZE = 480            # must match implicitWidth/Height in shell.qml
CENTER = SIZE / 2
BASE_R = 150.0
MAX_R = SIZE / 2 - 6  # keep every point inside the window


def load_level():
    """0..1 from the 1-minute load average divided by the CPU count."""
    try:
        with open("/proc/loadavg") as f:
            l1 = float(f.read().split()[0])
    except (OSError, ValueError, IndexError):
        return 0.0
    return max(0.0, min(1.0, l1 / (os.cpu_count() or 1)))


def blob(t, n, level):
    """Star-shaped blob: a sum of a few drifting harmonics (smooth noise)."""
    amp = 0.10 + 0.22 * level             # calm blob at idle, wild under load
    breathe = 1.0 + 0.05 * math.sin(t * (1.1 + 1.6 * level))
    harmonics = (  # (k, weight, speed, phase)
        (2, 0.45, 0.31, 0.0),
        (3, 0.35, -0.47, 1.7),
        (5, 0.20, 0.73, 4.1),
        (7, 0.12, -1.05, 2.3),
    )
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        w = sum(wt * math.sin(k * a + sp * t + ph + 0.6 * math.sin(0.2 * t + k))
                for k, wt, sp, ph in harmonics)
        r = min(MAX_R, max(40.0, BASE_R * breathe * (1 + amp * w)))
        pts.append((round(CENTER + r * math.cos(a), 1),
                    round(CENTER + r * math.sin(a), 1)))
    return pts


def spec_of(pts):
    return "poly:" + ",".join(f"{x:g} {y:g}" for x, y in pts)


def hypr_set(spec):
    lua = f'hl.plugin.hyprshapes.set("title:{TITLE}", "{spec}")'
    subprocess.run(["hyprctl", "eval", lua],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def hypr_clear():
    subprocess.run(["hyprctl", "eval",
                    f'hl.plugin.hyprshapes.clear("title:{TITLE}")'],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--hz", type=float, default=25.0,
                    help="update rate (default 25; 20-30 is the sweet spot)")
    ap.add_argument("--points", type=int, default=40,
                    help="polygon points, 3..64 (default 40)")
    ap.add_argument("--dry-run", action="store_true",
                    help="print specs instead of calling hyprctl")
    a = ap.parse_args()
    n = max(3, min(64, a.points))
    period = 1.0 / max(1.0, min(60.0, a.hz))

    rt = os.environ.get("XDG_RUNTIME_DIR")
    if not rt:  # not /tmp: others could put a link there
        sys.exit("morph.py: XDG_RUNTIME_DIR is not set")
    out = os.path.join(rt, "hyprshapes-morph-blob.json")
    tmp = out + ".tmp"

    level = target = load_level()
    level_at = time.monotonic()
    t0 = time.monotonic()
    nxt = t0
    try:
        while True:
            now = time.monotonic()
            t = now - t0
            if now - level_at > 1.0:          # loadavg moves slowly
                target = load_level()
                level_at = now
            level += (target - level) * 0.05  # ease, so the blob never jumps
            pts = blob(t, n, level)
            spec = spec_of(pts)
            with open(tmp, "w") as f:
                json.dump({"t": t, "level": level, "size": SIZE,
                           "points": pts, "spec": spec}, f)
            os.replace(tmp, out)              # QML never sees a half file
            if a.dry_run:
                print(spec, flush=True)
            else:
                hypr_set(spec)
            nxt += period
            delay = nxt - time.monotonic()
            if delay > 0:
                time.sleep(delay)
            else:                             # fell behind: don't burst
                nxt = time.monotonic()
    except KeyboardInterrupt:
        pass
    finally:
        if not a.dry_run:
            hypr_clear()
    return 0


if __name__ == "__main__":
    sys.exit(main())
