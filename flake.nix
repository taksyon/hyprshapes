{
  description = "hyprshapes: shaped windows for Hyprland";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in
    {
      # Built against nixpkgs' Hyprland. For another Hyprland (its own
      # flake, say): hyprshapes.packages.${system}.hyprshapes.override { hyprland = ...; }
      packages = forAll (pkgs: rec {
        hyprshapes = pkgs.callPackage ./nix/package.nix { };
        # the graphical shape editor: nix run .#hyprshapes-editor
        hyprshapes-editor = pkgs.callPackage ./nix/editor.nix { };
        default = hyprshapes;
      });

      checks = forAll (pkgs: {
        # the editor's half (its JavaScript against the plugin's C++) runs
        # in Qt's JavaScript engine too, the one the editor has
        unit =
          pkgs.runCommandCC "hyprshapes-unit"
            {
              src = self;
              nativeBuildInputs = [
                pkgs.nodejs-slim
                pkgs.qt6.qtdeclarative
              ];
              QML_IMPORT_PATH = "${pkgs.qt6.qtdeclarative}/${pkgs.qt6.qtbase.qtQmlPrefix}";
              QT_PLUGIN_PATH = "${pkgs.qt6.qtbase}/${pkgs.qt6.qtbase.qtPluginPrefix}";
            }
            ''
              cp -r $src/src $src/tests $src/editor $src/examples $src/Makefile . && chmod -R u+w .
              export HOME=$PWD
              make test test-engine CXX=c++ && touch $out
            '';
        # the editor used with mouse and keyboard in a headless sway; $out
        # has pictures of it
        editor = pkgs.callPackage ./nix/editor-test.nix {
          editor = self.packages.${pkgs.stdenv.hostPlatform.system}.hyprshapes-editor;
          src = self;
        };
        # the plugin live in a Hyprland inside a NixOS VM (tests/vm/README.md);
        # strict: a failed check fails the build
        vm = import ./tests/vm/shapes-test.nix {
          inherit pkgs;
          plugin = self.packages.${pkgs.stdenv.hostPlatform.system}.hyprshapes;
          src = self;
          strict = true;
        };
        # every example in examples/ run and photographed (tests/vm/examples-test.nix);
        # not strict: results.json in $out has PASS/FAIL per example, the
        # build fails only if the test script itself does
        examples = import ./tests/vm/examples-test.nix {
          inherit pkgs;
          editor = self.packages.${pkgs.stdenv.hostPlatform.system}.hyprshapes-editor;
          plugin = self.packages.${pkgs.stdenv.hostPlatform.system}.hyprshapes;
          src = self;
        };
      });

      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.system}.hyprshapes ];
        };
      });
    };
}
