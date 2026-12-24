#!/bin/sh
# Run the orb-clock; if no hyprshapes rule from hyprland.lua matches it, its
# shape is set live once the window has mapped.
cd "$(dirname "$0")" || exit 1
../set-shape.sh "hyprshapes-demo:orb-clock" "ellipse" &
exec quickshell -p ./shell.qml
