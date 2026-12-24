#!/bin/sh
# Open the bubble as an empty, sticky scratch note.
# (The shell sets its own shape with hyprctl eval at start, so the rule is
# optional; the float/size/move rule from hyprland.lua is still wanted.)
cd "$(dirname "$0")" || exit 1
exec quickshell -p ./shell.qml
