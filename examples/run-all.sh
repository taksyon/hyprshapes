#!/bin/sh
# Launch every hyprshapes example (quickshell instances plus the morph-blob
# driver), or stop them again.
#   ./run-all.sh          start all
#   ./run-all.sh stop     stop everything started by a previous run
# PIDs are kept in $XDG_RUNTIME_DIR/hyprshapes-examples.pids.
cd "$(dirname "$0")" || exit 1
# (no falling back to /tmp: others could write the file there)
: "${XDG_RUNTIME_DIR:?is not set}"
pidfile="$XDG_RUNTIME_DIR/hyprshapes-examples.pids"

stop() {
    [ -f "$pidfile" ] || { echo "nothing running"; return 0; }
    while read -r pid; do
        # (kill -- -1 would be every process of the user)
        case $pid in '' | *[!0-9]* | 0* | 1) continue ;; esac
        # kill the whole process group (run.sh and its children)
        kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
    done < "$pidfile"
    rm -f "$pidfile"
    hyprctl eval 'hl.plugin.hyprshapes.clear("title:hyprshapes-demo:morph-blob")' >/dev/null 2>&1
    echo "stopped"
}

case "${1:-start}" in
    stop) stop; exit 0 ;;
    start) ;;
    *) echo "usage: $0 [start|stop]" >&2; exit 2 ;;
esac

[ -f "$pidfile" ] && stop
: > "$pidfile"
for ex in orb-clock triad-player cross-dpad morph-blob hex-hive speech-bubble cut-plate lens; do
    # setsid gives each example its own process group so stop can kill it whole
    setsid sh "./$ex/run.sh" </dev/null >"$XDG_RUNTIME_DIR/hyprshapes-$ex.log" 2>&1 &
    echo $! >> "$pidfile"
    echo "started $ex (pid $!)"
done
echo "logs: $XDG_RUNTIME_DIR/hyprshapes-<name>.log; stop with: $0 stop"
