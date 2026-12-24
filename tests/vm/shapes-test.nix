# tests/vm/shapes-test.nix
#
# hyprshapes live in a Hyprland inside a NixOS test VM (QEMU, in the Nix
# build sandbox; nothing runs on the host). Building this derivation IS
# running the suite. The flake exposes it as checks.<system>.vm (strict);
# run.sh builds it with other arguments and gathers the results; README.md
# has what it proves. By hand, from the repository root:
#   nix build -L --impure --expr 'import ./tests/vm/shapes-test.nix {
#     pkgs = import <nixpkgs> { }; sections = "load,outlines"; }'
#
# pkgs      the nixpkgs to take Hyprland and the VM from
# plugin    the hyprshapes package; default: ../../nix/package.nix built
#           against pkgs.hyprland (a plugin only loads into the Hyprland
#           it was built for, and the VM runs pkgs.hyprland)
# src       the repository the test scripts are read from (the flake
#           passes itself)
# strict    true: the build fails when a check does (nothing lands in the
#           store then; the log has every CHECK line). false (default): the
#           build succeeds whatever the checks say and results.json in $out
#           has them all.
# sections  which sections run: "all" or a comma list (selftest, load,
#           outlines, redraw, frac, curves, polyround, shadow, pass, life,
#           plates, show, fadelife, hostile).
# nonce     any string: a different one makes Nix run the suite again on
#           unchanged inputs.
{
  pkgs,
  plugin ? pkgs.callPackage ../../nix/package.nix { },
  src ? ../..,
  strict ? false,
  sections ? "all",
  nonce ? "",
}:
let
  inherit (pkgs) lib;
  here = "${src}/tests/vm";

  hyprland = plugin.hyprland or pkgs.hyprland;
  pluginSo = "${plugin}/lib/libhyprshapes.so";

  # the plugin's own Lua helper, as a user would put it beside hyprland.lua
  helperLua = "${plugin}/share/hyprshapes/hyprshapes.lua";

  # As a user's config: package.path to the helper, the plugin loaded with
  # hl.plugin.load (so the config is read once before and once after the
  # plugin is in), then hyprshapes.rule for foot. In two pieces: all of it
  # but the plugin (rigBase), and the plugin's lines (rigPlugin).
  rigBase = ''
    package.path = "/etc/hypr-shapes/?.lua;" .. package.path
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "1.6" })
    hl.config({
        animations = { enabled = false },
        xwayland = { enabled = false },
        cursor = { no_hardware_cursors = true, invisible = true },
        misc = { disable_hyprland_logo = true, disable_splash_rendering = true, background_color = "rgb(808080)" },
        general = {
            border_size = 3,
            gaps_in = 0,
            gaps_out = 0,
            col = { active_border = "rgb(00ff00)", inactive_border = "rgb(ff0000)" },
        },
        decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
        input = { follow_mouse = 1, accel_profile = "flat", sensitivity = 0 },
        debug = { disable_logs = false },
    })
    hl.curve("linear", { type = "bezier", points = { {0, 0}, {1, 1} } })
    hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "linear" })
    hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
  '';
  rigPlugin = ''

    local hyprshapes = require("hyprshapes")
    hyprshapes.load("${pluginSo}")

    hl.window_rule({ match = { class = "^(foot|wev)$" }, float = true })
    hyprshapes.rule({ class = "^(foot)$" }, "rect cut:14")
    hl.window_rule({ match = { title = "^(Region)$" }, float = true })
    hl.window_rule({ match = { title = "^(Glass [AB])$" }, float = true })
    hyprshapes.rule({ title = "^(Glass [AB])$" }, "rect")
    hl.window_rule({ match = { title = "^(Plates)$" }, float = true })
    hyprshapes.rule({ title = "^(Plates)$" }, "input nodraw")
  '';
  rigConfig = pkgs.writeText "rig.lua" (rigBase + rigPlugin);
  # the same Hyprland without the plugin: what Hyprland does by itself
  # (start_hypr("/etc/rig-stock.lua", plugin=False))
  stockConfig = pkgs.writeText "rig-stock.lua" (
    rigBase
    + ''

      hl.window_rule({ match = { class = "^(foot|wev)$" }, float = true })
    ''
  );
  # render:cm_enabled off before anything is drawn (Hyprland compiles its
  # shaders once, at start)
  noCmConfig = pkgs.writeText "rig-nocm.lua" (
    ''
      hl.config({ render = { cm_enabled = false } })
    ''
    + rigBase
    + rigPlugin
  );

  # the Lua side of the test: results written to files (eval prints only ok/error)
  shapeTestLua = pkgs.writeText "shapetest.lua" ''
    local T = {}
    local function w(path, s)
        local f = assert(io.open(path, "w"))
        f:write(s)
        f:close()
    end
    T.w = w
    function T.status(path)
        if not (hl.plugin and hl.plugin.hyprshapes) then return w(path, "NO API\n") end
        w(path, hl.plugin.hyprshapes.status())
    end
    function T.get(sel, path)
        if not (hl.plugin and hl.plugin.hyprshapes) then return w(path, "spec=NOAPI\n") end
        local spec, o, why = hl.plugin.hyprshapes.get(sel)
        local lines = { "spec=" .. tostring(spec), "why=" .. tostring(why) }
        if o then
            for _, c in ipairs(o) do
                local t = {}
                for i, v in ipairs(c) do t[i] = string.format("%.4f", v) end
                lines[#lines + 1] = "c=" .. table.concat(t, ",")
            end
        end
        w(path, table.concat(lines, "\n") .. "\n")
    end
    function T.set(sel, spec, path)
        local ok, err = hl.plugin.hyprshapes.set(sel, spec)
        w(path, tostring(ok) .. "\n" .. tostring(err) .. "\n")
    end
    function T.clear(sel, path)
        w(path, tostring(hl.plugin.hyprshapes.clear(sel)) .. "\n")
    end
    function T.notes(path)
        local out = {}
        for _, n in ipairs(hl.notification.get() or {}) do
            local ok, t = pcall(function() return n:get_text() end)
            out[#out + 1] = ok and tostring(t) or tostring(n)
        end
        w(path, table.concat(out, "\n") .. "\n")
    end
    function T.huge(sel, n, path)
        local t = {}
        for i = 0, n - 1 do t[#t + 1] = string.format("%d,%d,4,4", (i % 100) * 5, (i // 100) * 5) end
        local spec = "rects:" .. table.concat(t, ";")
        local ok, err = hl.plugin.hyprshapes.set(sel, spec)
        w(path, tostring(ok) .. "\n" .. tostring(err) .. "\nlen=" .. #spec .. "\n")
    end
    return T
  '';

  # Plates on a see-through tray: a Quickshell window titled Plates whose
  # input region (mask) is a cross of two bars (section "plates": an
  # `input nodraw` shape follows the mask).
  platesQml = pkgs.writeText "shell.qml" ''
    import QtQuick
    import Quickshell
    ShellRoot {
        FloatingWindow {
            title: "Plates"
            color: "transparent"
            implicitWidth: 400
            implicitHeight: 300
            Rectangle { id: vbar; x: 140; y: 0; width: 120; height: 300; color: "#c08000" }
            Rectangle { id: hbar; x: 0; y: 100; width: 400; height: 100; color: "#c08000" }
            mask: Region {
                Region { item: vbar }
                Region { item: hbar }
            }
        }
    }
  '';

  # an `input` shape whose region changes 15 s after it starts (input=0 test):
  # nothing visible changes, only the mask, so only the commit can redraw it
  regionQml = pkgs.writeText "shell.qml" ''
    import QtQuick
    import Quickshell
    ShellRoot {
        FloatingWindow {
            id: win
            title: "Region"
            color: "transparent"
            implicitWidth: 400
            implicitHeight: 300
            property bool narrow: false
            Item { id: vbar; x: win.narrow ? 170 : 140; y: 0; width: win.narrow ? 60 : 120; height: 300 }
            Item { id: hbar; x: 0; y: 100; width: 400; height: 100 }
            Rectangle { x: 0; y: 100; width: 400; height: 100; color: "#c08000" }
            mask: Region {
                Region { item: vbar }
                Region { item: hbar }
            }
            Timer { interval: 15000; running: true; onTriggered: win.narrow = true }
        }
    }
  '';

  # Two windows that draw nothing at all (see-through from edge to edge),
  # 300x200: what is on screen where they stand is the plugin's border and
  # shadow and nothing else, so a shadow can be looked at in full (section
  # "shadow").
  glassQml = pkgs.writeText "shell.qml" ''
    import QtQuick
    import Quickshell
    ShellRoot {
        FloatingWindow {
            title: "Glass A"
            color: "transparent"
            implicitWidth: 300
            implicitHeight: 200
        }
        FloatingWindow {
            title: "Glass B"
            color: "transparent"
            implicitWidth: 300
            implicitHeight: 200
        }
    }
  '';

  # the test script's parts: the helpers and the plugin's sections, then a
  # file a later section, then the order they run in and the end
  scriptParts = [
    "shapes-test.py"
    "fadelife.py"
    "hostile.py"
    "main.py"
  ];

  # pix.py and pix_selftest.py, importable by the test script
  pixDir = pkgs.runCommand "shapes-pix" { } ''
    mkdir -p $out
    cp ${here}/pix.py ${here}/pix_selftest.py $out/
  '';

  # plain pictures to look at (section "show"): foot terminals with some
  # text in them
  showFootIni = pkgs.writeText "foot.ini" ''
    [main]
    font=Hack Nerd Font Mono:size=10
    pad=10x10
  '';
  showTerm = pkgs.writeText "term.sh" ''
    printf '\033[?25l'
    printf '\033[1;36malice@hyprshapes\033[0m:\033[1;34m/etc\033[0m$ ls -la | head -n 22\n'
    ls -la --color=always /etc | head -n 22
    printf '\n\033[1;36malice@hyprshapes\033[0m:\033[1;34m/etc\033[0m$ uname -sr\n'
    uname -sr
    printf '\n\033[1;36malice@hyprshapes\033[0m:\033[1;34m/etc\033[0m$ '
    exec sleep 100000
  '';

  hev = pkgs.writeShellScriptBin "hev" ''
    # hev FILE: run a Lua file inside Hyprland (hyprctl eval prints ok or the error)
    exec hyprctl eval "dofile('$1')"
  '';
in
pkgs.testers.runNixOSTest {
  name = "hyprshapes-vm";

  skipTypeCheck = true;
  skipLint = true;
  extraPythonPackages = p: [
    p.pillow
    p.numpy
  ];

  nodes.machine =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.foot
        pkgs.wev
        pkgs.grim
        pkgs.jq
        pkgs.socat
        pkgs.quickshell
        pkgs.procps
        pkgs.gdb
        hev
      ];

      environment.variables = {
        AQ_TRACE = "1";
        HYPRLAND_TRACE = "1";
        XDG_RUNTIME_DIR = "/tmp";
        XDG_CACHE_HOME = "/tmp";
        QT_QUICK_BACKEND = "software";
      };

      environment.etc."rig.lua".source = rigConfig;
      environment.etc."rig-stock.lua".source = stockConfig;
      environment.etc."rig-nocm.lua".source = noCmConfig;
      environment.etc."hypr-shapes/hyprshapes.lua".source = helperLua;
      environment.etc."hypr-shapes/shapetest.lua".source = shapeTestLua;
      environment.etc."plates/shell.qml".source = platesQml;
      environment.etc."region/shell.qml".source = regionQml;
      environment.etc."glass/shell.qml".source = glassQml;
      environment.etc."plugin-path".text = pluginSo;
      environment.etc."show/foot.ini".source = showFootIni;
      environment.etc."show/term.sh".source = showTerm;
      fonts.packages = [ pkgs.nerd-fonts.hack ];
      programs.hyprland = {
        enable = true;
        package = hyprland;
      };
      programs.ydotool.enable = true;

      xdg.portal.enable = lib.mkForce false;
      services.speechd.enable = false;
      services.getty.autologinUser = "alice";
      users.users.alice = {
        isNormalUser = true;
        extraGroups = [ "ydotool" ];
      };
      system.stateVersion = "24.11";

      # Room for the core of a Hyprland that a case brings down on purpose
      # (section hostile): systemd-coredump writes it whole before it reads
      # the stack out of it, and on the default 1 GB disk that failed.
      systemd.coredump.settings.Coredump = {
        ProcessSizeMax = "6G";
        ExternalSizeMax = "6G";
        MaxUse = "6G";
        KeepFree = "512M";
      };

      virtualisation = {
        cores = 2;
        memorySize = 4096;
        diskSize = 8192;
        qemu.options = [ "-vga none -device virtio-gpu-pci,xres=1920,yres=1200" ];
      };
    };

  # One Python script out of the parts, in this order (a section's own
  # file goes before main.py). PART notes where each begins, so that a
  # traceback's line can be given as the file's.
  testScript = ''
    STRICT = ${if strict then "True" else "False"}
    SECTIONS = "${sections}"
    PLUGIN = "${pluginSo}"
    SOURCE = "${if src ? rev then "commit ${src.rev}" else if src ? dirtyRev then "working tree at ${src.dirtyRev}" else "source ${toString src}"}"
    NONCE = "${nonce}"
    import sys
    sys.path.insert(0, "${pixDir}")
    PARTS = []
    def PART(name):
        PARTS.append((sys._getframe(1).f_lineno, name))
  ''
  + lib.concatMapStrings (f: "PART(${builtins.toJSON f})\n" + builtins.readFile "${here}/${f}") scriptParts;
}
