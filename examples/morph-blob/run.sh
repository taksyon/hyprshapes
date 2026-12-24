#!/bin/sh
# Start the blob window and the shape animator; Ctrl-C stops both.
cd "$(dirname "$0")" || exit 1
quickshell -p ./shell.qml &
qs=$!
trap 'kill $qs 2>/dev/null' EXIT INT TERM
python3 ./morph.py "$@"
