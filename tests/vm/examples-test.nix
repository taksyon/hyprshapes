# tests/vm/examples-test.nix
#
# Every example in examples/ run inside a Hyprland with hyprshapes, in a
# NixOS test VM (QEMU, in the Nix build sandbox). For each one: started as
# its run.sh would, waited for, its line of hl.plugin.hyprshapes.status()
# checked (shaped, no parse error), a full grim screenshot and a crop
# around the window taken, then closed. At the end one composed picture
# with several examples on screen together, and the shape editor's "Try it"
# against the real plugin (editor-try.png; the rest of the editor is tested
# by the flake check `editor`). $out: <name>.png,
# crops/<name>.png, status/<name>.txt, composed.png, results.json,
# results-summary.txt. The flake exposes it as checks.<system>.examples.
# By hand, from the repository root:
#   nix build -L --impure --expr 'import ./tests/vm/examples-test.nix {
#     pkgs = import <nixpkgs> { }; }'
#
# pkgs, plugin, src  as in shapes-test.nix
# editor    the shape editor's package
# strict    true: the build fails when an example does. false (default):
#           PASS/FAIL per example is recorded in results.json and the build
#           succeeds; it still fails if the test script itself crashes.
# nonce     any string: a different one makes Nix run it again.
{
  pkgs,
  plugin ? pkgs.callPackage ../../nix/package.nix { },
  editor ? pkgs.callPackage ../../nix/editor.nix { },
  src ? ../..,
  strict ? false,
  nonce ? "",
}:
let
  inherit (pkgs) lib;
  hyprland = plugin.hyprland or pkgs.hyprland;
  pluginSo = "${plugin}/lib/libhyprshapes.so";

  # the examples as a user has them: examples/ beside lua/ (examples/hyprland.lua
  # puts ../lua on package.path)
  tree = pkgs.runCommand "hyprshapes-examples-tree" { } ''
    mkdir -p $out
    cp -r ${src}/examples ${src}/lua $out/
    chmod -R u+w $out
    patchShebangs $out/examples
  '';
  examplesDir = "${tree}/examples";

  config = pkgs.writeText "examples.lua" ''
    package.path = "${tree}/lua/?.lua;" .. package.path
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "1" })
    hl.config({
        animations = { enabled = false },
        xwayland = { enabled = false },
        cursor = { no_hardware_cursors = true, invisible = true },
        misc = { disable_hyprland_logo = true, disable_splash_rendering = true, background_color = "rgb(141826)" },
        general = {
            border_size = 2,
            gaps_in = 0,
            gaps_out = 0,
            col = { active_border = "rgba(8ab4ffee)", inactive_border = "rgba(39415aaa)" },
        },
        decoration = {
            rounding = 10,
            blur = { enabled = false },
            shadow = { enabled = true, range = 28, render_power = 3, color = "rgba(000000aa)" },
        },
        input = { follow_mouse = 1 },
        debug = { disable_logs = false },
    })

    local hyprshapes = require("hyprshapes")
    hyprshapes.load("${pluginSo}")

    hl.window_rule({ match = { class = "^(foot)$" }, float = true })
    HYPRSHAPES_EXAMPLES = "${examplesDir}"
    dofile(HYPRSHAPES_EXAMPLES .. "/hyprland.lua")
    hyprshapes.config({ input = 1 })
  '';

  # a gradient wallpaper on the background layer
  wallQml = pkgs.writeText "shell.qml" ''
    import QtQuick
    import Quickshell
    import Quickshell.Wayland
    ShellRoot {
        PanelWindow {
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "wallpaper"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "#141826"
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#1d2240" }
                    GradientStop { position: 0.55; color: "#141826" }
                    GradientStop { position: 1.0; color: "#2a1636" }
                }
            }
            Rectangle {
                x: parent.width * 0.62; y: -parent.height * 0.25
                width: parent.width * 0.7; height: width; radius: width / 2
                color: "#3a2f7a"; opacity: 0.25
            }
        }
    }
  '';

  footIni = pkgs.writeText "foot.ini" ''
    [main]
    font=Hack Nerd Font Mono:size=11
    pad=12x12
    [colors-dark]
    alpha=0.92
    background=11131c
  '';
  term = pkgs.writeText "term.sh" ''
    printf '\033[?25l'
    printf '\033[1;36malice@hyprshapes\033[0m:\033[1;34m~\033[0m$ hyprctl eval "error(hl.plugin.hyprshapes.status())"\n'
    printf 'shaped windows, live in Hyprland\n\n'
    printf '\033[1;36malice@hyprshapes\033[0m:\033[1;34m~\033[0m$ ls examples\n'
    ls --color=always ${examplesDir}
    printf '\n\033[1;36malice@hyprshapes\033[0m:\033[1;34m~\033[0m$ '
    exec sleep 100000
  '';

  hev = pkgs.writeShellScriptBin "hev" ''
    exec hyprctl eval "dofile('$1')"
  '';
in
pkgs.testers.runNixOSTest {
  name = "hyprshapes-examples";

  skipTypeCheck = true;
  skipLint = true;
  extraPythonPackages = p: [ p.pillow ];

  nodes.machine =
    { pkgs, ... }:
    {
      environment.systemPackages = [
        pkgs.foot
        pkgs.grim
        pkgs.jq
        pkgs.quickshell
        editor
        pkgs.qt6.qtdeclarative # QtQuick.Shapes, QtQuick.Effects
        pkgs.qt6.qtsvg
        pkgs.python3
        pkgs.procps
        pkgs.wl-clipboard
        pkgs.wireplumber # wpctl for cross-dpad
        pkgs.brightnessctl
        hev
      ];

      environment.variables = {
        XDG_RUNTIME_DIR = "/tmp";
        XDG_CACHE_HOME = "/tmp";
        QT_QUICK_BACKEND = "software";
        QML_IMPORT_PATH = "${pkgs.qt6.qtdeclarative}/${pkgs.qt6.qtbase.qtQmlPrefix}";
      };

      environment.etc."examples.lua".source = config;
      environment.etc."examples-dir".text = examplesDir;
      environment.etc."wall/shell.qml".source = wallQml;
      environment.etc."show/foot.ini".source = footIni;
      environment.etc."show/term.sh".source = term;
      fonts.packages = [
        pkgs.nerd-fonts.hack
        pkgs.dejavu_fonts
        pkgs.noto-fonts
        pkgs.inter
      ];
      programs.hyprland = {
        enable = true;
        package = hyprland;
      };

      xdg.portal.enable = lib.mkForce false;
      services.speechd.enable = false;
      services.getty.autologinUser = "alice";
      users.users.alice.isNormalUser = true;
      system.stateVersion = "24.11";

      virtualisation = {
        cores = 2;
        memorySize = 4096;
        diskSize = 4096;
        qemu.options = [ "-vga none -device virtio-gpu-pci,xres=1920,yres=1200" ];
      };
    };

  testScript = ''
    STRICT = ${if strict then "True" else "False"}
    EXAMPLES = "${examplesDir}"
    NONCE = "${nonce}"
  ''
  + builtins.readFile "${src}/tests/vm/examples-test.py";
}
