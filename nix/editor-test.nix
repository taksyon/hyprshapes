# nix/editor-test.nix: tests/editor/run.py in the build sandbox, the editor
# as installed, in a headless sway. $out has its pictures. The sandbox has
# no GPU: Qt draws in software.
{
  runCommand,
  python3,
  sway,
  quickshell,
  grim,
  wtype,
  wl-clipboard,
  makeFontsConf,
  inter,
  dejavu_fonts,
  editor,
  src,
}:

runCommand "hyprshapes-editor-test"
  {
    nativeBuildInputs = [
      python3
      sway
      quickshell
      grim
      wtype
      wl-clipboard
    ];
    FONTCONFIG_FILE = makeFontsConf {
      fontDirectories = [
        inter
        dejavu_fonts
      ];
    };
  }
  ''
    cp -r ${src}/tests ${src}/examples . && chmod -R u+w tests examples
    mkdir -p $out
    python3 tests/editor/run.py --editor ${editor}/bin --out $out
  ''
