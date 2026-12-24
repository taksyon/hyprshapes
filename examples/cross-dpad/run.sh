#!/bin/sh
# Run the cross d-pad demo. Needs quickshell; uses wpctl (PipeWire) and
# brightnessctl if present.
cd "$(dirname "$0")" || exit 1
exec quickshell -p ./shell.qml
