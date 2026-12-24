#!/bin/sh
# Start the hive; the rules in hyprland.lua must be loaded already.
exec quickshell -p "$(dirname "$0")/shell.qml"
