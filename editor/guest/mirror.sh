#!/bin/sh
# editor/guest/mirror.sh FILE DEST SHIM
# Makes DEST a copy of the tree FILE lives in, for the editor to load FILE
# from: Qt keeps a .qml it has read by its path, so a changed file is only
# read again under a new one. Everything is a link to the original but the
# .qml files, which are copied with these changes:
#   - import "SHIM" after their last import: their windows stay hidden
#     (shim/FloatingWindow.qml says how)
#   - Qt.quit() and Qt.exit() do nothing: they would end the editor
#   - "import qs.a.b" and Quickshell.shellDir mean the tree's own root
# Line numbers stay the same. The root is the nearest directory above FILE
# with a shell.qml, else FILE's own, or as far up as its "../" imports go.
# Prints the root, then every .qml copied. FILE itself is never changed.
set -eu
# links are left as they are: a config may be links to files all over
file=$(realpath -s -- "$1")
dest=$2
shim=$3
max=4000

# said to the user as it stands
[ -e "$file" ] || { echo "There is no such file." >&2; exit 3; }
[ -f "$file" ] || { echo "That is not a file." >&2; exit 3; }
[ -r "$file" ] || { echo "The file may not be read." >&2; exit 3; }

dir=$(dirname -- "$file")

# BASE may be in /tmp, where anyone can make it first: only one of our own
# is used, and links in it are not followed
base=$(dirname -- "$(dirname -- "$dest")")
(umask 077 && mkdir -p -- "$base")
if [ -L "$base" ] || [ ! -O "$base" ]; then
    echo "$base belongs to someone else." >&2
    exit 3
fi

# leftovers of editors that are gone (DEST is BASE/PID/N)
for d in "$base"/*; do
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    pid=$(basename -- "$d")
    case $pid in *[!0-9]*) continue ;; esac
    [ -d "/proc/$pid" ] || rm -rf -- "$d"
done

root=
d=$dir
while [ "$d" != / ] && [ "$d" != "${HOME:-/}" ]; do
    [ -e "$d/shell.qml" ] && { root=$d; break; }
    d=$(dirname -- "$d")
done
qs=$root
if [ -z "$root" ]; then
    root=$dir
    up=$(cat -- "$dir"/*.qml 2>/dev/null | grep -oE '"(\.\./)+' | tr -dc './"\n' | awk '{ n = gsub(/\.\.\//, ""); if (n > m) m = n } END { print m + 0 }')
    while [ "$up" -gt 0 ] && [ "$root" != / ]; do
        root=$(dirname -- "$root")
        up=$((up - 1))
    done
fi

# too much to copy (a widget lying in a home directory, say): only the
# directory it is in
deep=
n=$(find -H "$root" -name '.?*' -prune -o -print 2>/dev/null | head -n $((max + 1)) | wc -l)
if [ "$n" -gt "$max" ]; then
    root=$dir
    qs=
    deep="-maxdepth 1"
fi

mkdir -p -- "$dest"
# shellcheck disable=SC2086
find -H "$root" $deep -mindepth 1 -name '.?*' -prune -o -type f -print0 2>/dev/null \
    | xargs -0 -r cp -s --parents -t "$dest" --
# shellcheck disable=SC2086
find -H "$root" $deep -mindepth 1 -name '.?*' -prune -o -type l -print 2>/dev/null | while IFS= read -r l; do
    mkdir -p -- "$dest$(dirname -- "$l")"
    ln -s -- "$l" "$dest$l"
done
[ -e "$dest$file" ] || { mkdir -p -- "$dest$dir"; cp -s -- "$file" "$dest$file"; }
printf '%s\n' "$root"

find "$dest" -name '*.qml' | while IFS= read -r f; do
    src=${f#"$dest"}
    # (one beside it that cannot be read is no reason to stop)
    [ -f "$src" ] && [ -r "$src" ] || continue
    rm -f -- "$f"
    awk -v shim="$shim" -v qs="$qs" -v base="$dest" -v root="$root" '
        { line[NR] = $0 }
        !body && /^[ \t]*import[ \t]/ { last = NR; if (match($0, /Quickshell([ \t]+[0-9.]+)?[ \t]+as[ \t]+[A-Za-z_0-9]+/)) { alias = substr($0, RSTART, RLENGTH); sub(/.*[ \t]/, "", alias) } }
        !body && /\{/ && !/^[ \t]*(\/\/|\/?\*|import[ \t])/ { body = NR }
        END {
            for (i = 1; i <= NR; ++i) {
                s = line[i]
                if (i < body || !body) {
                    if (qs != "" && match(s, /^[ \t]*import[ \t]+qs(\.[A-Za-z_0-9.]+)?/)) {
                        rest = substr(s, RSTART + RLENGTH)
                        path = substr(s, RSTART, RLENGTH)
                        sub(/^[ \t]*import[ \t]+qs/, "", path)
                        gsub(/\./, "/", path)
                        s = "import \"file://" base qs path "\"" rest
                    }
                    if (i == last && match(s, /^[ \t]*import[ \t]+("[^"]*"|[A-Za-z_0-9.]+)([ \t]+[0-9][0-9.]*)?([ \t]+as[ \t]+[A-Za-z_0-9]+)?/))
                        s = substr(s, 1, RLENGTH) "; import \"file://" shim "\"" substr(s, RLENGTH + 1)
                } else {
                    gsub(/Qt\.(quit|exit)[ \t]*\(/, "(function() {})(", s)
                    gsub(/Quickshell\.(shellDir|configDir|shellRoot)/, "\"" root "\"", s)
                    gsub(/Quickshell\.(shellPath|configPath)\(/, "(\"" root "/\" + ", s)
                    if (alias != "") {
                        gsub(alias "\\.FloatingWindow", "FloatingWindow", s)
                        gsub(alias "\\.PanelWindow", "PanelWindow", s)
                    }
                }
                print s
            }
        }' "$src" >"$f"
    printf '%s\n' "$src"
done

# a directory with singletons needs a qmldir that names them (Quickshell
# makes one up as it starts a config, Qt does not)
grep -rlE '^[[:space:]]*pragma[[:space:]]+Singleton' --include='*.qml' "$dest" 2>/dev/null | while IFS= read -r f; do dirname -- "$f"; done | sort -u | while IFS= read -r d; do
    [ -e "$d/qmldir" ] && continue
    for f in "$d"/[A-Z]*.qml; do
        name=$(basename -- "$f" .qml)
        if grep -qE '^[[:space:]]*pragma[[:space:]]+Singleton' "$f"; then
            printf 'singleton %s 1.0 %s.qml\n' "$name" "$name"
        else
            printf '%s 1.0 %s.qml\n' "$name" "$name"
        fi
    done >"$d/qmldir"
done
