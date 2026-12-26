# tests/vm/examples-test.py
# The test script of examples-test.nix, which sets STRICT, EXAMPLES and
# NONCE above it. Runs each example in a Hyprland with hyprshapes and
# records PASS/FAIL, status text and pictures in machine.out_dir.
import base64
import json
import shlex
import time
import traceback
from pathlib import Path

from PIL import Image

OUT = Path(machine.out_dir)
(OUT / "crops").mkdir(parents=True, exist_ok=True)
(OUT / "status").mkdir(parents=True, exist_ok=True)
RESULTS = []
SIG = None
_n = [0]

# name: (command, window title); commands as the examples' run.sh run them
# (morph-blob at a lower rate: the VM renders in software)
EX = {
    "orb-clock": "run.sh",
    "triad-player": "run.sh",
    "cross-dpad": "run.sh",
    "morph-blob": "run.sh --hz 10",
    "hex-hive": "run.sh",
    "speech-bubble": "run.sh",
    "cut-plate": "run.sh",
    "lens": "run.sh",
}


def log(msg):
    print(f"### {msg}", flush=True)


def rec(name, ok, detail=""):
    st = "PASS" if ok else "FAIL"
    RESULTS.append({"id": name, "status": st, "detail": detail})
    print(f"CHECK {name}: {st} -- {detail}", flush=True)


def alice(cmd, check=True, timeout=60):
    pre = f"export HYPRLAND_INSTANCE_SIGNATURE={SIG}; " if SIG else ""
    full = "su - alice -c " + shlex.quote(pre + cmd)
    if check:
        return machine.succeed(full, timeout=timeout)
    return machine.execute(full, timeout=timeout)


def lq(s):
    return json.dumps(s, ensure_ascii=False)


def lua(code):
    _n[0] += 1
    path = f"/tmp/q/c{_n[0]}.lua"
    b = base64.b64encode(code.encode()).decode()
    machine.succeed(f"mkdir -p /tmp/q; chmod 777 /tmp/q; echo {b} | base64 -d > {path}; chmod 644 {path}")
    _, out = alice(f"hev {path}", check=False)
    return out.strip()


def dsp(expr):
    return lua(f"hl.dispatch({expr})")


def status_text():
    # eval prints the error text: the status, whole
    _, out = alice("hyprctl eval 'error(hl.plugin.hyprshapes.status())'", check=False)
    return out


def clients():
    try:
        return json.loads(alice("hyprctl -j clients"))
    except Exception:
        return []


def wait_title(title, timeout=40):
    end = time.time() + timeout
    while time.time() < end:
        for c in clients():
            if c.get("title") == title and c.get("mapped", True):
                return c
        time.sleep(0.5)
    return None


def start_hypr():
    global SIG
    machine.execute("su - alice -c 'Hyprland --config /etc/examples.lua >>/tmp/hyprland.out 2>&1 &' >/dev/null 2>&1")
    end = time.time() + 90
    while time.time() < end:
        d = machine.succeed("ls -t /tmp/hypr 2>/dev/null || true").split()
        if d and machine.execute(f"test -S /tmp/hypr/{d[0]}/.socket.sock")[0] == 0:
            SIG = d[0]
            break
        time.sleep(0.5)
    if not SIG:
        raise Exception("Hyprland did not start")
    machine.wait_until_succeeds(f"su - alice -c 'HYPRLAND_INSTANCE_SIGNATURE={SIG} hyprctl -j monitors' | jq -e 'length > 0'", timeout=30)
    for _ in range(40):
        if lua("assert(hl.plugin.hyprshapes.version() == 1)") == "ok":
            break
        time.sleep(0.25)
    else:
        raise Exception("hyprshapes API did not come up: " + lua("assert(hl.plugin.hyprshapes.version() == 1)"))
    time.sleep(1.0)
    log(f"Hyprland up, instance {SIG}")


def run(name, args, logname=None):
    logname = logname or name
    cmd = f"cd {EXAMPLES}/{name} && exec sh ./{args} >/tmp/ex-{logname}.log 2>&1"
    dsp(f"hl.dsp.exec_cmd({lq('sh -c ' + shlex.quote(cmd))})")


def stop(name):
    # the example's processes: quickshell -p <dir>/shell.qml, morph.py, set-shape.sh
    # (bracketed first characters: the patterns must not match this shell's own command line)
    pat = "[" + EXAMPLES[0] + "]" + EXAMPLES[1:] + "/" + name
    machine.execute(f"pkill -f {shlex.quote(pat)}; pkill -f '[s]hell.qml$'; pkill -f '[m]orph.py'; pkill -f '[s]et-shape.sh'; true")
    # on NixOS the process is .quickshell-wrapped, which a pattern on the
    # command line can miss: kill each demo window's own pid as well
    for c in clients():
        if c.get("title", "").startswith("hyprshapes-demo:" + name) and c.get("pid", 0) > 0:
            machine.execute(f"kill {int(c['pid'])}; true")
    for _ in range(20):
        if not any(c.get("title", "").startswith("hyprshapes-demo:" + name) for c in clients()):
            break
        time.sleep(0.25)
    time.sleep(0.5)


def grim(name):
    # QEMU's own framebuffer capture, as shapes-test.py does (grim needs
    # WAYLAND_DISPLAY, which su - alice doesn't carry)
    machine.screenshot(f"shot-{name}")
    return Image.open(OUT / f"shot-{name}.png").convert("RGB")


def crop(img, c, name, pad=48):
    x, y = c["at"]
    w, h = c["size"]
    box = (max(0, x - pad), max(0, y - pad), min(img.size[0], x + w + pad), min(img.size[1], y + h + pad))
    img.crop(box).save(OUT / "crops" / f"{name}.png")


def line_for(st, title):
    for l in st.splitlines():
        if f'"{title}"' in l:
            return l
    return None


# where an example is put for its own picture (else where Hyprland floats it)
PLACE = {"lens": (70, 590)}  # over the terminal's text, to magnify it


def one(name, args):
    title = f"hyprshapes-demo:{name}"
    log(f"example {name}")
    run(name, args)
    c = wait_title(title)
    if not c:
        _, lg = machine.execute(f"tail -n 40 /tmp/ex-{name}.log")
        (OUT / "status" / f"{name}.log").write_text(lg)
        rec(name, False, "no window titled " + title + "; log: " + lg[-600:])
        stop(name)
        return
    if name in PLACE:
        dsp(f"hl.dsp.window.move({{ x = {PLACE[name][0]}, y = {PLACE[name][1]}, window = {lq('address:' + c['address'])} }})")
    time.sleep(3)
    c = wait_title(title, timeout=5) or c
    st = status_text()
    (OUT / "status" / f"{name}.txt").write_text(st)
    _, lg = machine.execute(f"tail -n 80 /tmp/ex-{name}.log")
    (OUT / "status" / f"{name}.log").write_text(lg)
    img = grim(name)
    img.save(OUT / f"{name}.png")
    (OUT / f"shot-{name}.png").unlink(missing_ok=True)
    crop(img, c, name)
    l = line_for(st, title)
    if l is None:
        rec(name, False, "no status line for the window (no rule or set() reached it)")
    elif " error: " in l or " shaped," not in l:
        rec(name, False, l.strip())
    else:
        rec(name, True, l.strip())
    stop(name)


def composed():
    # several examples at once, arranged; the shapes' rules give their sizes
    log("composed")
    layout = {
        "cut-plate": (60, 60),
        "orb-clock": (900, 70),
        "hex-hive": (1440, 50),
        "morph-blob": (880, 470),
        "triad-player": (1440, 470),
        "cross-dpad": (1500, 850),
        "speech-bubble": (950, 960),
        "lens": (70, 590),  # centred on the terminal's text, to magnify it
    }
    seen = {}
    # one at a time: eight Quickshells starting at once on software
    # rendering can take longer than the wait
    for name, (x, y) in layout.items():
        run(name, EX[name], logname=name + "-composed")
        c = wait_title(f"hyprshapes-demo:{name}", timeout=60)
        _, lg = machine.execute(f"tail -n 40 /tmp/ex-{name}-composed.log")
        (OUT / "status" / f"{name}-composed.log").write_text(lg)
        if not c:
            continue
        sel = f"address:{c['address']}"
        dsp(f"hl.dsp.window.move({{ x = {x}, y = {y}, window = {lq(sel)} }})")
        seen[name] = c
    time.sleep(3)
    st = status_text()
    (OUT / "status" / "composed.txt").write_text(st)
    img = grim("composed")
    img.save(OUT / "composed.png")
    (OUT / "shot-composed.png").unlink(missing_ok=True)
    rec("composed", len(seen) == len(layout), f"{len(seen)}/{len(layout)} windows: {sorted(seen)}")
    for name in layout:
        stop(name)


def editor():
    # the shape editor's "Try it": Ctrl+T opens a window of its own that the
    # plugin gives the shape, and takes it away again
    log("editor")
    run_cmd = 'hyprshapes-editor --spec "cross:40%,40% cut:12" --size 420x300 >/tmp/ex-editor.log 2>&1'
    dsp(f"hl.dsp.exec_cmd({lq('sh -c ' + shlex.quote(run_cmd))})")
    c = wait_title("hyprshapes editor", timeout=60)
    if not c:
        _, lg = machine.execute("tail -n 40 /tmp/ex-editor.log")
        rec("editor-try", False, "no editor window; log: " + lg[-600:])
        return
    dsp(f"hl.dsp.focus({{ window = {lq('address:' + c['address'])} }})")
    time.sleep(3)
    machine.send_key("ctrl-t")
    title = f"hyprshapes-editor preview {c['pid']}"
    p = wait_title(title, timeout=20)
    time.sleep(2)
    st = status_text()
    (OUT / "status" / "editor.txt").write_text(st)
    grim("editor").save(OUT / "editor-try.png")
    (OUT / "shot-editor.png").unlink(missing_ok=True)
    l = line_for(st, title) or ""
    ok = bool(p) and " error: " not in l and " shaped," in l
    if ok:
        dsp(f"hl.dsp.focus({{ window = {lq('address:' + c['address'])} }})")
        time.sleep(1)
        machine.send_key("ctrl-t")
        time.sleep(3)
        ok = not any(x.get("title") == title for x in clients())
        l += "" if ok else "; its window stayed open"
    rec("editor-try", ok, l.strip() or "no status line for the preview window")
    machine.execute(f"kill {int(c['pid'])}; true")


crashed = None
try:
    machine.wait_for_unit("multi-user.target")
    start_hypr()
    # backdrop: gradient wallpaper and a terminal for context
    dsp(f"hl.dsp.exec_cmd({lq('quickshell -p /etc/wall/shell.qml')})")
    dsp(f"hl.dsp.exec_cmd({lq('foot -c /etc/show/foot.ini -T backdrop -W 90x24 sh /etc/show/term.sh')})")
    f = wait_title("backdrop", timeout=30)
    if f:
        dsp(f"hl.dsp.window.move({{ x = 60, y = 640, window = {lq('address:' + f['address'])} }})")
    time.sleep(2)
    grim("backdrop").save(OUT / "backdrop.png")
    (OUT / "shot-backdrop.png").unlink(missing_ok=True)
    for name, args in EX.items():
        try:
            one(name, args)
        except Exception:
            rec(name, False, "test error: " + traceback.format_exc()[-800:])
            stop(name)
    try:
        composed()
    except Exception:
        rec("composed", False, "test error: " + traceback.format_exc()[-800:])
    try:
        editor()
    except Exception:
        rec("editor-try", False, "test error: " + traceback.format_exc()[-800:])
    _, hl_log = machine.execute("cat /tmp/hypr/*/hyprland.log 2>/dev/null | grep -i hyprshapes | tail -n 300")
    (OUT / "hyprland-hyprshapes.log").write_text(hl_log)
except Exception:
    crashed = traceback.format_exc()
    print(crashed, flush=True)

fails = [r for r in RESULTS if r["status"] != "PASS"]
(OUT / "results.json").write_text(json.dumps({"strict": STRICT, "nonce": NONCE, "results": RESULTS, "script_error": crashed}, indent=1))
summary = f"SUMMARY: {len(RESULTS) - len(fails)} pass, {len(fails)} fail" + ("; the script crashed" if crashed else "")
(OUT / "results-summary.txt").write_text(summary + "\n" + "".join(f"{r['status']} {r['id']}: {r['detail']}\n" for r in RESULTS))
print(summary, flush=True)
if crashed:
    raise Exception("examples test script crashed:\n" + crashed)
if STRICT and fails:
    raise Exception(f"{len(fails)} example(s) failed: " + ", ".join(r["id"] for r in fails))
