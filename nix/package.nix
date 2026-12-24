# nix/package.nix: hyprshapes built against the `hyprland` it is given. A
# plugin only loads into the exact Hyprland it was built for, so pass the
# one your session runs: pkgs.callPackage ./nix/package.nix { hyprland = ...; }
{
  lib,
  hyprlandPlugins,
  hyprland,
}:

hyprlandPlugins.mkHyprlandPlugin {
  pluginName = "hyprshapes";
  inherit hyprland;
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../Makefile
      ../src
      ../lua
    ];
  };

  installPhase = ''
    runHook preInstall
    install -Dm755 hyprshapes.so $out/lib/libhyprshapes.so
    install -Dm644 lua/hyprshapes.lua $out/share/hyprshapes/hyprshapes.lua
    runHook postInstall
  '';

  meta = {
    description = "Hyprland plugin: shaped windows, with borders, shadows and pointer pass-through along any outline";
    homepage = "https://github.com/taksyon/hyprshapes";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
