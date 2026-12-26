# nix/editor.nix: the shape editor (editor/), which runs in quickshell. A
# package of its own: the plugin needs neither it nor quickshell. A
# quickshell already on the user's PATH is used before the one given here.
{
  lib,
  stdenvNoCC,
  makeWrapper,
  quickshell,
  coreutils,
  findutils,
  gawk,
  gnugrep,
}:

stdenvNoCC.mkDerivation {
  pname = "hyprshapes-editor";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../Makefile
      ../editor
    ];
  };

  nativeBuildInputs = [ makeWrapper ];
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    make install-editor PREFIX=$out
    wrapProgram $out/bin/hyprshapes-editor --suffix PATH : ${
      lib.makeBinPath [
        quickshell
        coreutils
        findutils
        gawk
        gnugrep
      ]
    }
    runHook postInstall
  '';

  meta = {
    description = "Graphical editor for hyprshapes window shapes";
    homepage = "https://github.com/taksyon/hyprshapes";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
    mainProgram = "hyprshapes-editor";
  };
}
