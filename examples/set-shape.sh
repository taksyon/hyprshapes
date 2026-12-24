#!/bin/sh
# examples/set-shape.sh TITLE SPEC: give the window titled TITLE the shape
# SPEC at runtime, retrying for up to 10 s while the window maps. hyprctl
# eval prints only "ok" or an error, so a false from set() is raised as one.
title=$1 spec=$2
for _ in $(seq 20); do
    out=$(hyprctl eval "local ok, e = hl.plugin.hyprshapes.set(\"title:^($title)\$\", \"$spec\"); if not ok then error(tostring(e)) end" 2>&1)
    [ "$out" = ok ] && exit 0
    sleep 0.5
done
echo "set-shape: $title: $out" >&2
exit 1
