#!/bin/sh
# Pop a speech bubble with a message, e.g.
#   ./say.sh "build finished in 42s"
#   ./say.sh --think --timeout 0 "remember to rebuild the plugin"
#   make && ./say.sh "done" || ./say.sh "failed"
# --timeout N : seconds until it closes itself (0 = stays); default 9
# --think     : start with the thought-bubble shape (a union)
mode=say
timeout=9
while [ $# -gt 0 ]; do
    case "$1" in
        --think) mode=think; shift ;;
        --say) mode=say; shift ;;
        --timeout) [ $# -ge 2 ] || { echo "say.sh: --timeout needs a value" >&2; exit 2; }
                   timeout="$2"; shift 2 ;;
        --) shift; break ;;
        *) break ;;
    esac
done
dir=$(cd "$(dirname "$0")" && pwd) || exit 1
HSB_MESSAGE="$*" HSB_MODE="$mode" HSB_TIMEOUT="$timeout" \
    exec quickshell -p "$dir/shell.qml" >/dev/null 2>&1
