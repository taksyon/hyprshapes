#!/bin/sh
# Run the triad-player; if no hyprshapes rule from hyprland.lua matches it, its
# shape is set live once the window has mapped.
cd "$(dirname "$0")" || exit 1
../set-shape.sh "hyprshapes-demo:triad-player" "poly:210 8,412 372,8 372 round:22" &
exec quickshell -p ./shell.qml
