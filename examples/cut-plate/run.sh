#!/bin/sh
# Run the cut-plate demo. Load the rules from hyprland.lua first, or apply the
# shape at runtime once the window is up (see README.md).
exec quickshell -p "$(dirname "$0")/shell.qml"
