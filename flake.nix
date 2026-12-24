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
        default = hyprshapes;
      });

      checks = forAll (pkgs: {
        unit = pkgs.runCommandCC "hyprshapes-unit" { src = self; } ''
          cp -r $src/src $src/tests $src/Makefile . && chmod -R u+w .
          make test CXX=c++ && touch $out
        '';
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
