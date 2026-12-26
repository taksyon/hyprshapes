#!/usr/bin/env python3
# tests/editor/run.py
"""The shape editor opened in a headless sway and used like a user would:
dragged with a mouse, typed at, pasted into, its clipboard read.

    tests/editor/run.py [--editor DIR] [--out DIR] [--gl] [CHECK ...]

Everything it starts lives in a scratch directory with its own
XDG_RUNTIME_DIR, HOME and clipboard, and is stopped by pid at the end; the
desktop it is run from is never touched. `hyprctl` is a stand-in that writes
down what it is asked. Needs sway, quickshell, grim, wtype and wl-clipboard:
    nix shell nixpkgs#{sway,quickshell,grim,wtype,wl-clipboard} -c tests/editor/run.py
The flake check `editor` runs it in the build sandbox. Pictures go to --out."""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from vptr import Pointer  # noqa: E402

SIZE = (1280, 820)
CHECKS = []


def check(fn):
    CHECKS.append(fn)
    return fn


class Failed(Exception):
    pass


def same(got, want, what=""):
    if got != want:
        raise Failed("%s: got %r, want %r" % (what or "value", got, want))


def true(ok, what):
    if not ok:
        raise Failed(what)


class Rig:
    def __init__(self, editor, out, gl):
        self.editor, self.out = editor, out
        self.dir = tempfile.mkdtemp(prefix="hse-")
        self.procs = []
        for d in ("run", "home", "bin", "work"):
            os.mkdir(os.path.join(self.dir, d), 0o700)
        self.work = os.path.join(self.dir, "work")
        self.asked = os.path.join(self.dir, "hyprctl.log")
        fake = os.path.join(self.dir, "bin", "hyprctl")
        with open(fake, "w") as f:
            f.write("#!/bin/sh\nprintf '%%s\\n' \"$*\" >>'%s'\necho ok\n" % self.asked)
        os.chmod(fake, 0o755)
        keep = ("PATH", "LANG", "LOCALE_ARCHIVE", "FONTCONFIG_FILE", "TZ", "LIBGL_DRIVERS_PATH", "__EGL_VENDOR_LIBRARY_DIRS", "QML_IMPORT_PATH", "NIXPKGS_QT6_QML_IMPORT_PATH")
        self.env = {k: os.environ[k] for k in keep if k in os.environ}
        # quickshell says on stdout when it finds a locale without UTF-8
        self.env.setdefault("LANG", "C.UTF-8")
        home = os.path.join(self.dir, "home")
        self.env.update({
            "PATH": os.path.join(self.dir, "bin") + ":" + self.env.get("PATH", ""), "HOME": home, "XDG_RUNTIME_DIR": os.path.join(self.dir, "run"),
            "XDG_CONFIG_HOME": home + "/.config", "XDG_STATE_HOME": home + "/.local/state", "XDG_CACHE_HOME": home + "/.cache", "XDG_DATA_HOME": home + "/.local/share",
            "DBUS_SESSION_BUS_ADDRESS": "unix:path=/nonexistent", "WLR_BACKENDS": "headless", "WLR_RENDERER": "pixman", "WLR_LIBINPUT_NO_DEVICES": "1",
            "QT_QPA_PLATFORM": "wayland", "HYPRSHAPES_EDITOR_TEST": "1"})
        self.env.update({"LIBGL_ALWAYS_SOFTWARE": "1"} if gl else {"QT_QUICK_BACKEND": "software"})
        conf = os.path.join(self.dir, "sway.conf")
        with open(conf, "w") as f:
            f.write("output HEADLESS-1 resolution %dx%d position 0 0\ndefault_border none\nxwayland disable\nfocus_follows_mouse no\n" % SIZE)
        self.start("sway", ["sway", "-c", conf])
        self.wait(lambda: [f for f in os.listdir(self.env["XDG_RUNTIME_DIR"]) if re.fullmatch(r"wayland-\d+", f)], "sway to start")
        self.env["WAYLAND_DISPLAY"] = [f for f in os.listdir(self.env["XDG_RUNTIME_DIR"]) if re.fullmatch(r"wayland-\d+", f)][0]
        self.env["SWAYSOCK"] = [os.path.join(self.env["XDG_RUNTIME_DIR"], f) for f in os.listdir(self.env["XDG_RUNTIME_DIR"]) if f.startswith("sway-ipc")][0]
        self.wait(lambda: self.windows() == [], "sway's IPC")
        self.mouse = Pointer(os.path.join(self.env["XDG_RUNTIME_DIR"], self.env["WAYLAND_DISPLAY"]), *SIZE)
        self.app = None

    def start(self, name, cmd, env=None):
        log = open(os.path.join(self.dir, name + ".log"), "ab")
        p = subprocess.Popen(cmd, env=dict(self.env, **(env or {})), stdin=subprocess.DEVNULL, stdout=log, stderr=log)
        self.procs.append(p)
        return p

    def stop(self, p):
        if p.poll() is None:
            p.terminate()
            try:
                p.wait(5)
            except subprocess.TimeoutExpired:
                p.kill()
                p.wait()
        if p in self.procs:
            self.procs.remove(p)

    def close(self):
        for p in reversed(list(self.procs)):
            self.stop(p)
        shutil.rmtree(self.dir, ignore_errors=True)

    def cmd(self, *args, text=None, check=True):
        r = subprocess.run(args, env=self.env, input=text, capture_output=True, text=True, timeout=30)
        if check and r.returncode:
            raise Failed("%s: %s" % (" ".join(args)[:200], (r.stderr or r.stdout).strip()))
        return r.stdout

    def wait(self, ready, what, seconds=30):
        end = time.time() + seconds
        why = ""
        while time.time() < end:
            for p in self.procs:
                if p.poll() is not None:
                    raise Failed("%s ended (%s) waiting for %s\n%s" % (p.args[0], p.returncode, what, self.log()[-3000:]))
            try:
                if ready():
                    return
            except (Failed, OSError, ValueError, KeyError) as e:
                why = str(e)
            time.sleep(0.05)
        raise Failed("waited %d s for %s %s" % (seconds, what, why))

    def log(self):
        out = ""
        for f in ("editor.log", "sway.log"):
            p = os.path.join(self.dir, f)
            if os.path.exists(p):
                with open(p, errors="replace") as fh:
                    out += fh.read()
        return out

    def windows(self):
        found = []

        def walk(n):
            if n.get("pid") and n["type"] in ("con", "floating_con"):
                found.append(n["name"])
            for c in n.get("nodes", []) + n.get("floating_nodes", []):
                walk(c)
        walk(json.loads(self.cmd("swaymsg", "-t", "get_tree", "-r")))
        return found

    # ---- the editor ----
    def open(self, *args, env=None):
        self.app = self.start("editor", [os.path.join(self.editor, "hyprshapes-editor"), *args], env)
        self.wait(lambda: self.state()["zoom"] > 0 and self.windows(), "the editor to open", 60)
        self.mouse.move(5, 500)
        time.sleep(0.3)

    def quit(self):
        self.stop(self.app)

    def ipc(self, *args):
        return self.cmd("quickshell", "ipc", "--pid", str(self.app.pid), "call", "editor", *args).rstrip("\n")

    def state(self):
        return json.loads(self.ipc("state"))

    def until(self, ready, what, seconds=10):
        self.wait(lambda: ready(self.state()), what, seconds)
        return self.state()

    def at(self, kind, name):
        r = self.ipc(kind, name)
        if r == "none":
            raise Failed("no %s %r on screen" % (kind, name))
        return tuple(float(v) for v in r.split())

    def click(self, x, y, which=0x110):
        self.mouse.move(x, y)
        time.sleep(0.03)
        self.mouse.button(True, which)
        time.sleep(0.03)
        self.mouse.button(False, which)
        time.sleep(0.08)

    def press(self, name):
        self.click(*self.at("spot", name))

    def drag(self, start, dx, dy):
        x, y = start
        self.mouse.move(x, y)
        time.sleep(0.03)
        self.mouse.button(True)
        for i in range(1, 9):
            self.mouse.move(x + dx * i / 8, y + dy * i / 8)
            time.sleep(0.02)
        self.mouse.button(False)
        time.sleep(0.1)

    def key(self, *keys):
        """key("ctrl", "z"): the last one pressed with the others held"""
        args = []
        for m in keys[:-1]:
            args += ["-M", m]
        # its keyboard is a new one each time: a moment for the editor to see it
        self.cmd("wtype", "-s", "50", *args, "-k", keys[-1], "-s", "20")
        time.sleep(0.1)

    def type(self, text):
        self.cmd("wtype", "-s", "50", "-", text=text)
        time.sleep(0.1)

    def fill(self, name, text):
        self.press(name)
        self.key("ctrl", "a")
        self.type(text)
        self.key("Return")

    def clip(self, text=None):
        if text is None:
            return self.cmd("wl-paste", "--no-newline")
        subprocess.run(["wl-copy"], env=self.env, input=text, text=True, timeout=10, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(0.15)

    def paste(self, spec):
        """a spec pasted on the canvas; what the editor then has"""
        self.clip(spec)
        self.empty()
        self.key("ctrl", "v")
        return self.until(lambda s: s["text"] == spec, "the pasted spec")

    def empty(self):
        # a corner of the canvas with nothing in it, for the keyboard
        self.click(12, 60)

    def pixels(self, x, y, w, h):
        """that part of the screen, as (r, g, b)"""
        r = subprocess.run(["grim", "-t", "ppm", "-g", "%d,%d %dx%d" % (x, y, w, h), "-"], env=self.env, capture_output=True, timeout=30, check=True).stdout
        data = r[-w * h * 3:]
        return [tuple(data[i:i + 3]) for i in range(0, len(data), 3)]

    def shot(self, name):
        if self.out:
            self.mouse.move(6, SIZE[1] - 4)
            time.sleep(0.4)
            self.cmd("grim", "-o", "HEADLESS-1", os.path.join(self.out, name + ".png"))

    def file(self, name, text):
        p = os.path.join(self.work, name)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p + ".new", "w") as f:
            f.write(text)
        os.replace(p + ".new", p)
        return p

    def load(self, path):
        loads = self.state()["guest"]["loads"]
        self.empty()
        self.key("ctrl", "o")
        self.key("ctrl", "a")
        self.type(path)
        true(self.state()["guest"]["loads"] == loads and self.state()["guest"]["path"] != path, "nothing is loaded before its button")
        self.press("openGo")
        return self.until(lambda s: s["guest"]["path"] == path and not s["guest"]["busy"] and (s["guest"]["shown"] or s["guest"]["error"]), "the widget", 20)


# ---- the checks -------------------------------------------------------------

@check
def opens(r):
    same(r.windows(), ["hyprshapes editor"], "windows")
    s = r.state()
    same((s["text"], s["error"], s["past"]), ("rect cut:14", "", 0), "what it opens with")
    r.shot("opens")


@check
def points_by_mouse(r):
    s = r.paste("poly:100 40,300 40,-40 80%,20 200")
    z = s["zoom"]
    r.click(*r.at("handle", "point 1") if r.ipc("handle", "point 1") != "none" else (s["origin"][0] + 200 * z, s["origin"][1] + 100 * z))
    r.press("grid")
    r.press("snap")
    r.drag(r.at("handle", "point 1"), 40 * z, 25 * z)
    s = r.until(lambda s: s["text"].startswith("poly:100 40,340 65,"), "the point to move")
    same(s["text"], "poly:100 40,340 65,-40 80%,20 200", "only that point moved")
    # one written from the right edge and in per cent stays so
    r.drag(r.at("handle", "point 2"), -30 * z, -30 * z)
    s = r.state()
    true(re.fullmatch(r"poly:100 40,340 65,-70 (70|70\.0\d|69\.9\d)%,20 200", s["text"]), "a point from the far edge, in per cent: " + s["text"])
    r.empty()
    r.key("ctrl", "z")
    r.until(lambda s: "-40 80%" in s["text"], "undo")
    r.key("ctrl", "z")
    r.until(lambda s: "300 40" in s["text"], "undo again")
    r.key("ctrl", "shift", "z")
    r.until(lambda s: "340 65" in s["text"], "redo")
    # a point added at the middle of an edge, taken away with Delete
    r.click(s["origin"][0] + 200 * z, s["origin"][1] + 100 * z)
    r.drag(r.at("handle", "mid 0"), 0, -20 * z)
    s = r.until(lambda s: s["text"].count(",") == 4, "a point more")
    same(s["sel"], {"part": 0, "item": 1}, "the new point is selected")
    r.shot("points")
    r.key("Delete")
    r.until(lambda s: s["text"].count(",") == 3, "a point less")
    # with the grid on it lands on it
    r.press("grid")
    r.press("snap")
    r.drag(r.at("handle", "point 0"), 13 * z, 5 * z)
    x, y = re.match(r"poly:(\d+) (\d+)", r.state()["text"]).groups()
    same((int(x) % 4, int(y) % 4), (0, 0), "on the grid")
    # but not with Alt held
    alt = r.start("alt", ["wtype", "-M", "alt", "-s", "1200", "-m", "alt"])
    time.sleep(0.3)
    r.drag(r.at("handle", "point 0"), 6 * z, 6 * z)
    r.until(lambda s: s["text"].startswith("poly:%d %d," % (int(x) + 6, int(y) + 6)), "off the grid with Alt")
    alt.wait(5)
    r.procs.remove(alt)


@check
def boxes_and_numbers(r):
    s = r.paste("rects:40,40,200,120;-120,-100,100,80 cut:10")
    z, (ox, oy) = s["zoom"], s["origin"]
    r.click(ox + 100 * z, oy + 80 * z)
    r.until(lambda s: s["sel"] == {"part": 0, "item": 0}, "the box to be selected")
    r.drag(r.at("handle", "box se"), 40 * z, 20 * z)
    r.until(lambda s: s["text"].startswith("rects:40,40,240,140;"), "the box to grow")
    r.drag((ox + 100 * z, oy + 80 * z), 20 * z, 0)
    r.until(lambda s: s["text"].startswith("rects:60,40,240,140;"), "the box to move")
    r.press("box1")
    r.fill("numW.value", "72")
    r.until(lambda s: ";-120,-100,72,80" in s["text"], "a typed width")
    r.press("numX.edge")
    s = r.until(lambda s: ";%d,-100,72,80" % (s["w"] - 120) in s["text"], "the same place from the left")
    r.press("numY.unit")
    r.until(lambda s: re.search(r";\d+,-[\d.]+%,72,80", s["text"]), "a position in per cent")
    r.fill("numX.value", "-5%")
    r.until(lambda s: re.search(r";-5%,-", s["text"]), "unit and edge typed with the number")
    r.shot("boxes")


@check
def fields_and_keys(r):
    # one step back for a number typed with its unit and edge
    r.paste("rects:40,40,200,120;300,200,50,50")
    r.press("box0")
    n = r.state()["past"]
    r.fill("numX.value", "-5%")
    s = r.until(lambda s: s["text"].startswith("rects:-5%,40,"), "unit, edge and value")
    same(s["past"], n + 1, "steps in the history")
    r.fill("numH.value", "50px")
    r.until(lambda s: s["text"].startswith("rects:-5%,40,200,50;"), "a value with px on it")
    # Ctrl+Z in the field is the shape's
    r.key("ctrl", "z")
    r.until(lambda s: s["text"].startswith("rects:-5%,40,200,120;"), "undo with the field still focused")
    r.key("ctrl", "z")
    r.until(lambda s: s["text"].startswith("rects:40,40,200,120;"), "and once more")
    r.key("ctrl", "shift", "z")
    r.until(lambda s: s["text"].startswith("rects:-5%,40,200,120;"), "redo there")
    r.key("ctrl", "z")
    # a typed number counts when something else is pressed, without Enter
    r.press("numW.value")
    r.key("ctrl", "a")
    r.type("72")
    r.press("copySpec")
    same(r.clip(), "rects:40,40,72,120;300,200,50,50", "copied with the number just typed")
    # and Delete is the shape's again then
    r.fill("numW.value", "80")
    r.press("box1")
    r.key("Delete")
    r.until(lambda s: s["text"] == "rects:40,40,80,120", "the second box deleted")
    # Escape in a field gives up the typing, not the selection nor the keyboard
    r.press("numW.value")
    r.type("5")
    r.key("Escape")
    r.key("Right")
    r.until(lambda s: s["text"] == "rects:41,40,80,120", "an arrow after Escape in a field")
    r.press("spec")
    r.key("Escape")
    r.key("Right")
    r.until(lambda s: s["text"] == "rects:42,40,80,120", "an arrow after Escape in the spec")
    # no unit and no edge where there are none
    r.fill("size.w.value", "50%")
    same(r.state()["w"], 420, "a width of 50%")
    r.press("mods.cut")
    r.fill("convex.value", "-30")
    same(r.state()["text"], "rects:42,40,80,120 cut:14", "a cut of -30")
    # a menu by keyboard
    r.press("kind")
    for k in ("Down", "Down", "Down", "Return"):
        r.key(k)
    r.until(lambda s: s["text"].startswith("poly:42 40,122 40,"), "the third kind of the menu")


@check
def drag_given_up(r):
    s = r.paste("rects:40,40,200,120;300,200,50,50")
    z, (ox, oy), n = s["zoom"], s["origin"], s["past"]
    for key in ("Escape", "Delete"):
        # its keyboard is there from before the press: one that comes and goes
        # in a drag ends the drag
        keys = r.start("keys", ["wtype", "-s", "1000", "-k", key, "-s", "1000"])
        time.sleep(0.3)
        r.mouse.move(ox + 100 * z, oy + 80 * z)
        r.mouse.button(True)
        time.sleep(0.05)
        r.mouse.move(ox + 120 * z, oy + 100 * z)
        r.until(lambda s: s["text"].startswith("rects:60,60,"), "a drag under way")
        time.sleep(1)
        r.mouse.move(ox + 140 * z, oy + 100 * z)
        time.sleep(0.1)
        r.mouse.button(False)
        time.sleep(0.1)
        s = r.state()
        if key == "Escape":
            same((s["text"], s["past"]), ("rects:40,40,200,120;300,200,50,50", n), "after Escape in a drag")
        else:
            same((s["text"], s["past"]), ("rects:80,60,200,120;300,200,50,50", n + 1), "Delete in a drag")
        keys.wait(5)
        r.procs.remove(keys)


@check
def limits(r):
    # edited past what the plugin takes, it says so
    spec = " | ".join("poly:" + ",".join("%d.%02d1%% %d.%02d1%%" % (at + (i if i < 32 else 63 - i) // 2, i, 10 + (0 if i < 32 else 9), i) for i in range(64)) for at in (1, 26, 51, 76))
    r.paste(spec)
    for _ in range(4):
        r.press("addPart")
        r.press("menu.hole")
    s = r.state()
    true(len(s["text"]) > 4096, "a spec that long: %d" % len(s["text"]))
    same(s["error"], "spec longer than 4096 characters", "what is wrong with it")
    # a lone part made a hole still has something to be cut from
    r.paste("rects:20,20,200,100")
    r.press("kind")
    r.press("menu.hole")
    s = r.until(lambda s: "hole" in s["text"], "a hole")
    same((s["text"], s["error"], s["sel"]), ("rect | hole:20,20,200,100", "", {"part": 1, "item": -1}), "the window with a hole")


@check
def long_list(r):
    # the point picked on the canvas is brought into view in the panel, and
    # what is below the list stays on screen
    r.paste("ellipse")
    r.press("kind")
    r.press("menu.poly")
    r.press("part0")
    r.click(*r.at("handle", "point 20"))
    time.sleep(0.2)
    true(r.at("spot", "pointY.value")[1] < SIZE[1] - 150, "its fields are in view: %s" % (r.at("spot", "pointY.value"),))
    true(r.at("spot", "size.w")[1] < SIZE[1] - 20, "the sample window's too")
    r.shot("long-list")


@check
def corners(r):
    r.paste("cross:40%,40%")
    r.press("mods.round")
    s = r.until(lambda s: " round:" in s["text"], "round corners")
    r.fill("concave.value", "9")
    s = r.until(lambda s: s["text"].endswith("/9"), "inner corners")
    n = int(re.search(r"round:(\d+)", s["text"]).group(1))
    r.drag(r.at("handle", "mod convex"), 10 * s["zoom"], 10 * s["zoom"])
    s = r.until(lambda s: int(re.search(r"round:(\d+)", s["text"]).group(1)) > n + 8, "the rounding dragged")
    r.shot("corners")
    r.press("mods.none")
    r.until(lambda s: s["text"] == "cross:40%,40%", "sharp again")
    # one corner alone
    r.paste("rect")
    r.click(*[v + 60 for v in r.state()["origin"]])
    r.press("asPoly")
    r.until(lambda s: s["text"] == "poly:0 0,-0 0,-0 -0,0 -0", "the window as a polygon")
    r.press("point1")
    r.fill("bakeBy.value", "30")
    r.press("bakeCut")
    r.until(lambda s: s["text"] == "poly:0 0,-30 0,-0 30,-0 -0,0 -0", "one corner cut")


@check
def sizes(r):
    s = r.paste("rects:0,0,50%,-0 | ellipse:-120,0,100,100")
    w, h = s["w"], s["h"]
    r.drag(r.at("handle", "frame se"), 40 * s["zoom"], 30 * s["zoom"])
    s = r.until(lambda s: s["w"] > w + 60 and s["h"] > h + 40, "the window to grow")
    r.empty()
    r.key("ctrl", "z")
    r.until(lambda s: (s["w"], s["h"]) == (w, h), "and undo")
    r.press("go.min")
    s = r.until(lambda s: s["w"] == s["minW"], "its smallest size")
    true(s["error"].startswith("poly: and ellipse parts may not overlap"), "the error is the plugin's: " + s["error"])
    true(s["troubles"], "the sizes with no shape are told")
    r.shot("no-shape")
    r.press("go.max")
    r.until(lambda s: s["w"] == s["maxW"] and not s["error"], "its largest size")
    r.fill("size.w.value", "444")
    s = r.until(lambda s: s["w"] == 444, "a typed size")
    # run through its sizes, and back
    r.press("play")
    r.until(lambda t: t["w"] != 444 and t["h"] != s["h"], "the sizes to run")
    r.press("play")
    s = r.until(lambda t: not t["playing"], "them to stop")
    same((s["w"], s["past"] > 0), (444, True), "its own size again")


@check
def text_and_clipboard(r):
    good = "rects:0,40,-0,-0;24,0,150,40 cut:14"
    r.paste(good)
    r.fill("matchName.value" if r.ipc("spot", "matchName.value") != "none" else "matchName", "org.example.Plate")
    rule = 'hyprshapes.rule({ class = "^(org\\\\.example\\\\.Plate)$" }, "%s")' % good
    r.until(lambda s: s["lua"] == rule, "the rule")
    r.press("copyLua")
    same(r.clip(), rule, "the rule in the clipboard")
    r.press("sized")
    r.press("copyLua")
    s = r.state()
    same(r.clip().split("\n")[0], 'hl.window_rule({ match = { class = "^(org\\\\.example\\\\.Plate)$" }, float = true, size = "%d %d" })' % (s["w"], s["h"]), "with its size")
    r.press("sized")
    r.press("form.set")
    r.press("copyLua")
    same(r.clip(), 'hl.plugin.hyprshapes.set("class:^(org\\\\.example\\\\.Plate)$", "%s")' % good, "set()")
    r.press("form.rule")
    r.press("copySpec")
    same(r.clip(), good, "the spec")
    # a whole rule pasted back is its spec
    r.clip(rule.replace(good, "ellipse round:3"))
    r.empty()
    r.key("ctrl", "v")
    r.until(lambda s: s["text"] == "ellipse round:3", "the spec out of a pasted rule")
    # what is no spec changes nothing and says why
    r.clip("circle")
    r.key("ctrl", "v")
    r.wait(lambda: 'unknown part: "circle"' in r.ipc("text", "toast"), "the reason")
    same(r.state()["text"], "ellipse round:3", "the shape stays")
    # typed: the shape follows, and an unfinished spec keeps the last one
    # nor is it markup: a pasted picture's address is only text
    r.clip("<b>bold</b><img src=\"file:///x.png\" width=9 height=300>")
    r.key("ctrl", "v")
    r.wait(lambda: "<b>" in r.ipc("text", "toast"), "the reason")
    true(r.at("spot", "toast")[1] > r.at("spot", "copySpec")[1] - 70, "the message is one line of text")
    # Lua written another way, and a spec over several lines
    r.clip("-- hyprshapes.rule(match, spec)\nhyprshapes.rule({ class = '^(a{2})$' }, 'rect\n   cut:9')")
    r.key("ctrl", "v")
    r.until(lambda s: s["text"] == "rect cut:9", "the spec of Lua in single quotes")
    r.press("spec")
    r.key("ctrl", "a")
    r.type("cross:30%,30")
    r.until(lambda s: s["text"] == "cross:30%,30", "the typed spec")
    r.type("x")
    s = r.until(lambda s: s["parseError"], "the typing error")
    same((s["text"], s["parseError"]), ("cross:30%,30", 'not a number: "30x"'), "the last good spec")
    r.shot("typing-error")
    r.key("ctrl", "z")


@check
def presets(r):
    r.press("presets")
    time.sleep(0.2)
    r.shot("presets")
    r.press("preset.Triangle player")
    s = r.until(lambda s: s["text"] == "poly:210 8,412 372,8 372 round:22", "the preset")
    same((s["w"], s["h"]), (420, 380), "its size")


ITEM = """import QtQuick
Item {
    implicitWidth: 300
    implicitHeight: 200
    Rectangle { anchors.fill: parent; color: "%s"; radius: 40 }
    Text { anchors.centerIn: parent; text: width; color: "white" }
}
"""
PANEL = """// a bar with two plates, as a panel { of its own
import QtQuick
import Quickshell // the shell
import Quickshell.Wayland

ShellRoot {
    id: root
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "a-bar"
            visible: true
            anchors { top: true; left: true; right: true }
            implicitWidth: 500
            implicitHeight: 120
            color: "transparent"
            mask: Region {
                item: one
                Region { item: two }
            }
            Rectangle { id: one; width: 200; height: 60; color: "#335" }
            Plate { id: two; x: 300; y: 20; width: panel.width - 300; height: 100 }
            Timer { running: true; interval: 200; onTriggered: { Qt.quit(); } }
        }
    }
}
"""


@check
def widgets(r):
    # an Item, live
    path = r.file("item.qml", ITEM % "#246")
    s = r.load(path)
    same((s["guest"]["error"], s["w"], s["h"]), ("", 300, 200), "an Item at its size")
    n = s["guest"]["loads"]
    r.file("item.qml", ITEM % "#824")
    s = r.until(lambda s: s["guest"]["loads"] > n and not s["guest"]["busy"], "a changed file to load again")
    r.paste("rect round:40")
    r.shot("item")
    # an error is shown, and gone when the file is put right
    r.file("item.qml", ITEM % "#246" + "}")
    s = r.until(lambda s: s["guest"]["error"], "the error")
    true(path + ":" in s["guest"]["error"], "it names the user's file: " + s["guest"]["error"])
    r.shot("broken-widget")
    r.file("item.qml", "import QtQuick\nItem { Nonsense {} }\n")
    r.until(lambda s: "Nonsense is not a type" in s["guest"]["error"], "another error")
    r.file("item.qml", ITEM % "#246")
    r.until(lambda s: s["guest"]["shown"] and not s["guest"]["error"], "the widget again")
    # it follows the sample window
    r.fill("size.w.value", "444")
    r.until(lambda s: s["guest"]["width"] == 444, "the widget at the new width")


@check
def window_widgets(r):
    # panel windows in a ShellRoot, a type of their own beside them, a mask,
    # and a Qt.quit()
    r.file("bar/Plate.qml", "import QtQuick\nRectangle { color: Look.colour }\n")
    r.file("bar/Look.qml", "pragma Singleton\nimport QtQuick\nQtObject { property color colour: \"#533\" }\n")
    path = r.file("bar/shell.qml", PANEL)
    s = r.load(path)
    same((s["guest"]["error"], s["guest"]["windows"], s["w"], s["h"]), ("", 1, 500, 120), "a panel's content at its size")
    same(r.windows(), ["hyprshapes editor"], "no window of the widget's own")
    s = r.paste("input cut:8")
    same(s["region"], [{"x": 0, "y": 0, "w": 200, "h": 60}, {"x": 300, "y": 20, "w": 200, "h": 100}], "its mask is the input region")
    same(s["error"], "", "and a shape")
    r.shot("panel")
    r.fill("size.w.value", "600")
    s = r.until(lambda s: s["guest"]["width"] == 600 and s["region"][1]["w"] == 300, "its bindings follow the size")
    # a type of the widget's changing loads it again
    n = s["guest"]["loads"]
    r.file("bar/Look.qml", "pragma Singleton\nimport QtQuick\nQtObject { property color colour: \"#353\" }\n")
    r.until(lambda s: s["guest"]["loads"] > n, "its other files are watched")
    # a config with links in it, spaces in its path, "qs." imports, Quickshell
    # under another name and a "../" import
    r.file("a conf/real/Plate.qml", "import QtQuick\nRectangle { color: \"#246\" }\n")
    r.file("a conf/lib/Tint.qml", "import QtQuick\nItem {}\n")
    r.file("a conf/modules/bar/Bar.qml", "import QtQuick\nimport qs.linked as L\nimport \"../../lib\"\nL.Plate { Tint {} }\n")
    os.symlink("real", os.path.join(r.work, "a conf", "linked"))
    os.symlink("nowhere", os.path.join(r.work, "a conf", "dangling"))
    r.file("elsewhere.qml", "import QtQuick\nimport Quickshell as QS\nimport qs.modules.bar\nQS.FloatingWindow { implicitWidth: 210; implicitHeight: 90; Bar { anchors.fill: parent } }\n")
    os.symlink("../elsewhere.qml", os.path.join(r.work, "a conf", "shell.qml"))
    s = r.load(os.path.join(r.work, "a conf", "shell.qml"))
    same((s["guest"]["error"], s["guest"]["windows"], s["w"], s["h"]), ("", 1, 210, 90), "a config with links")
    same(r.windows(), ["hyprshapes editor"], "still no window of a widget's own")
    # QtQuick's own Window, which would show itself
    s = r.load(r.file("plain/window.qml", "import QtQuick\nWindow {\n    visible: true\n    width: 220\n    height: 130\n    Rectangle { anchors.fill: parent; color: \"teal\" }\n}\n"))
    same((s["guest"]["error"], s["guest"]["windows"], s["w"], s["h"]), ("", 1, 220, 130), "a QtQuick Window")
    same(r.windows(), ["hyprshapes editor"], "it is not shown either")
    # a picture, at its own size
    r.cmd("grim", "-g", "0,0 160x80", os.path.join(r.work, "picture.png"))
    s = r.load(os.path.join(r.work, "picture.png"))
    same((s["guest"]["kind"], s["w"], s["h"]), ("image", 160, 80), "a picture")
    # a window that comes later
    s = r.load(r.file("plain/late.qml", "import QtQuick\nimport Quickshell\nShellRoot {\n    LazyLoader {\n        loading: true\n        FloatingWindow { implicitWidth: 230; implicitHeight: 95; Rectangle { anchors.fill: parent; color: \"teal\" } }\n    }\n}\n"))
    s = r.until(lambda s: s["guest"]["shown"], "the window of a LazyLoader")
    same((s["guest"]["error"], s["guest"]["windows"], s["w"], s["h"]), ("", 1, 230, 95), "it")
    same(r.windows(), ["hyprshapes editor"], "not opened either")
    # files that are not there, or not to be read, in plain words
    same(r.load(os.path.join(r.work, "plain/nothing.qml"))["guest"]["error"], "There is no such file.", "a missing file")
    os.makedirs(os.path.join(r.work, "plain/folder.qml"))
    same(r.load(os.path.join(r.work, "plain/folder.qml"))["guest"]["error"], "That is not a file.", "a directory")
    # what has no window says so
    s = r.load(r.file("plain/none.qml", "import QtQml\nQtObject {}\n"))
    true("no window in it" in s["guest"]["error"], "a file with nothing to show: " + s["guest"]["error"])
    r.press("unload")
    r.until(lambda s: s["guest"]["kind"] == "" and not s["guest"]["error"], "it taken out")


@check
def example_widget(r):
    # every example's window, with the spec out of its own hyprland.lua
    sizes = {"orb-clock": (360, 360), "triad-player": (420, 380), "cross-dpad": (320, 320), "morph-blob": (480, 480), "hex-hive": (400, 380), "speech-bubble": (440, 220), "cut-plate": (760, 480), "lens": (320, 320)}
    for name, size in sizes.items():
        s = r.load(os.path.join(REPO, "examples", name, "shell.qml"))
        same((s["guest"]["error"], s["guest"]["windows"], (s["w"], s["h"])), ("", 1, size), name)
        with open(os.path.join(REPO, "examples", name, "hyprland.lua")) as f:
            r.clip(f.read())
        r.empty()
        r.key("ctrl", "v")
        r.wait(lambda: "Spec pasted" in r.ipc("text", "toast"), "the spec of " + name)
        same(r.state()["error"], "", "the shape of " + name)
        r.shot(name)
    same(r.windows(), ["hyprshapes editor"], "no window of theirs")


@check
def saving(r):
    r.paste("ellipse:10,10,-10,-10")
    lua = r.state()["lua"]

    def save(path):
        r.empty()
        r.key("ctrl", "s")
        r.key("ctrl", "a")
        r.type(path)
        r.press("saveGo")
    target = os.path.join(r.work, "shape.lua")
    save(target)
    r.wait(lambda: os.path.exists(target) and lua in open(target).read(), "the file")
    # a file that is there asks again
    r.file("shape.lua", "mine\n")
    save(target)
    r.wait(lambda: "there already" in r.ipc("text", "saveNote"), "the question")
    same(open(target).read(), "mine\n", "not replaced yet")
    r.shot("save")
    r.press("saveGo")
    r.wait(lambda: lua in open(target).read(), "replaced when asked twice")
    # from the home directory, as one types it
    save("~/mine.lua")
    r.wait(lambda: os.path.exists(os.path.join(r.env["HOME"], "mine.lua")), "a file in ~")
    # Hyprland's config is never written
    conf = r.file("hypr/hyprland.lua", "mine\n")
    save(conf)
    r.key("Return")
    time.sleep(0.3)
    same(open(conf).read(), "mine\n", "hyprland.lua")
    r.key("Escape")


@check
def light(r):
    r.paste("rects:0,40,-0,-0;24,0,120,40 | hole:35%,45%,30%,30% round:18/8")
    was = r.state()["dark"]
    r.press("theme")
    r.until(lambda s: s["dark"] != was, "the other theme")
    r.shot("light" if was else "dark")
    # the one main button: white on blue in the light, dark on light blue in the dark
    r.empty()
    r.key("ctrl", "s")
    x, y = r.at("spot", "saveGo")
    seen = r.pixels(int(x) - 16, int(y) - 8, 32, 16)
    true(any(min(p) > 235 for p in seen) if was else any(max(p) < 90 for p in seen), "its text can be read")
    r.key("Escape")
    r.press("theme")
    # a small window: nothing of the bottom bar under the side panel
    r.cmd("swaymsg", "output HEADLESS-1 resolution 900x600")
    r.mouse.size = (900, 600)
    r.wait(lambda: r.at("spot", "theme")[0] < 900, "the small window")
    true(r.at("spot", "save")[0] < 900 - 292 - 14, "the last button of the bar is in it")
    r.shot("small")


@check
def try_it(r):
    # no Hyprland: says so, does nothing
    r.press("try")
    r.wait(lambda: "needs Hyprland" in r.ipc("text", "toast"), "why not")
    true(not os.path.exists(r.asked), "hyprctl was not asked")
    # with one (a stand-in): its own window, only ever that one
    r.quit()
    r.open("--spec", "ellipse", env={"HYPRLAND_INSTANCE_SIGNATURE": "none"})
    true(not os.path.exists(r.asked), "off until it is pressed")
    r.press("try")
    s = r.until(lambda s: s["tryit"]["on"], "it on")
    title = s["tryit"]["title"]
    r.wait(lambda: title in r.windows(), "its window")
    want = 'hl.plugin.hyprshapes.set("title:^(%s)$", "ellipse")' % title
    r.wait(lambda: want in open(r.asked).read(), "the shape set on it")
    r.cmd("swaymsg", '[title="^hyprshapes editor$"]', "focus")
    r.press("try")
    r.wait(lambda: r.windows() == ["hyprshapes editor"], "its window gone")
    r.wait(lambda: "set_enabled(false)" in open(r.asked).read().splitlines()[-1], "its rule off")


@check
def comes_back(r):
    r.paste("cross:33%,44% cut:5")
    time.sleep(0.8)
    r.quit()
    r.open()
    same(r.state()["text"], "cross:33%,44% cut:5", "the shape of last time")
    r.quit()
    r.open("--spec", "ellipse", "--size", "500x200", os.path.join(r.work, "item.qml"))
    s = r.state()
    same((s["text"], s["w"], s["h"], s["guest"]["kind"]), ("ellipse", 500, 200, ""), "started with a shape and a file, which is only offered")
    r.shot("open-dialog")
    r.key("Escape")


BAD = re.compile(r"TypeError|ReferenceError|SyntaxError|is not a type|Unable to assign|Cannot assign|Binding loop|non-existent property|is not a function|is not defined|Possible anchor loop|is not installed|Error: ")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--editor", default=os.path.join(REPO, "editor"), help="the directory with hyprshapes-editor in it")
    ap.add_argument("--out", help="where the pictures go")
    ap.add_argument("--gl", action="store_true", help="draw with OpenGL in software instead of Qt's own renderer")
    ap.add_argument("checks", nargs="*")
    a = ap.parse_args()
    if a.out:
        os.makedirs(a.out, exist_ok=True)
        a.out = os.path.abspath(a.out)
    chosen = [c for c in CHECKS if not a.checks or c.__name__ in a.checks]
    bad = 0
    for c in chosen:
        # each on an editor of its own
        r = None
        t = time.time()
        try:
            r = Rig(os.path.abspath(a.editor), a.out, a.gl)
            r.open("--spec", "rect cut:14")
            c(r)
            wrong = [w for w in r.log().splitlines() if "wl_keyboard.leave" not in w and BAD.search(w) and "/work/item.qml" not in w]
            if wrong:
                raise Failed("the editor's log has:\n    " + "\n    ".join(wrong[:12]))
            print("PASS  %-20s %.1f s" % (c.__name__, time.time() - t), flush=True)
        except Exception as e:
            bad += 1
            print("FAIL  %-20s %s: %s" % (c.__name__, type(e).__name__, e), flush=True)
            if r and r.app:
                try:
                    r.shot("FAILED-" + c.__name__)
                    print("      state: " + json.dumps(r.state())[:1500])
                except Exception:
                    pass
                print("      log: " + "\n".join(w for w in r.log().splitlines() if "most likely a compositor bug" not in w)[-1500:])
        finally:
            if r:
                r.close()
    print("editor: %d checks, %d failed" % (len(chosen), bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
