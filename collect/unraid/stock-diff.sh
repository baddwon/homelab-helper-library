#!/bin/sh
# stock-diff.sh (Unraid): what differs from a fresh install of the same Unraid version.
# Unraid loads a fresh system into memory at every start, so what persists is on the flash drive
# (/boot/config, /boot/extra). This compares that with the stock baseline in $STOCK (platform/unraid/stock/).
# Reads: $HOST/emhttp/var.ini (version), the settings files named in the baseline, the go file; lists /boot/config.
# Never opens passwd, shadow, smbpasswd, secrets files, the licence key or WireGuard files: names only.
# Checked on: baselines built from Unraid's public source (see each baseline's checked line), 2026-12-22.
. "$COLLECT/lib.sh"
B=$HOST/boot/config
have=$(ini "$HOST/emhttp/var.ini" version)

# The baseline: this exact version, else the nearest older one, else the nearest newer one.
base=""; how=""
if [ -n "$have" ] && [ -d "${STOCK:-}" ]; then
    if [ -r "$STOCK/$have.conf" ]; then base=$STOCK/$have.conf; how=exact
    else
        vers=$(ls "$STOCK" | sed -n 's/\.conf$//p')
        older=$( (printf '%s\n' "$vers"; echo "$have") | sort -V -u | awk -v h="$have" '$0 == h { print p; exit } { p = $0 }')
        if [ -n "$older" ]; then base=$STOCK/$older.conf; how="guess: nearest older baseline"
        else n=$(ls "$STOCK" | grep '\.conf$' | sort -V | head -n 1); [ -n "$n" ] && base=$STOCK/$n && how="guess: nearest newer baseline"; fi
    fi
fi
sec baseline
kv running "$have"
if [ -z "$base" ]; then kv used none; kv note "no stock baseline for this system: differences can't be worked out"; exit 0; fi
kv used "$(sed -n 's/^version *= *//p' "$base" | head -n 1)"
kv how "$how"
kv checked "$(sed -n 's/^checked *= *//p' "$base" | head -n 1)"

# Settings files with known stock values: every key that differs, or that a fresh install doesn't have.
sed -n 's/^\[\(\/boot\/config\/[^]]*\)\]$/\1/p' "$base" | while IFS= read -r f; do
    live=$HOST${f}
    [ -r "$live" ] || continue
    sec "settings $f"
    stock=$(awk -v s="[$f]" '$0 == s { on = 1; next } /^\[/ { on = 0 } on && / = / { i = index($0, " = "); print substr($0, 1, i - 1) "\t" substr($0, i + 3) }' "$base")
    inirows "$live" | awk -F'\t' '{ k = ($1 == "-") ? $2 : $1 "." $2; print k "\t" $3 }' |
    while IFS="$(printf '\t')" read -r k v; do
        sv=$(printf '%s\n' "$stock" | awk -F'\t' -v k="$k" '$1 == k { print $2; f = 1; exit } END { if (!f) print "\001" }')
        if [ "$sv" = "$(printf '\001')" ]; then kv "$k" "(not in a fresh install) -> $(value "$k" "$v")"
        elif [ "$sv" != "$v" ]; then
            if secretish "$k"; then kv "$k" "changed (value hidden)"; else kv "$k" "$sv -> $v"; fi
        fi
    done
done

# Files and folders in /boot/config that a fresh install doesn't make (names only, nothing opened).
sec added-files
known=$(sed -n 's/^known-file *= *//p' "$base")
# isknown NAME: "y" when NAME matches a known-file pattern (shell patterns, such as *.key)
isknown() { printf '%s\n' "$known" | while IFS= read -r k; do [ -n "$k" ] && case $1 in $k) echo y; break ;; esac; done; }
for p in "$B"/* "$B"/.[!.]*; do
    [ -e "$p" ] || continue
    n=${p##*/}
    [ -n "$(isknown "$n")" ] && continue
    if [ -d "$p" ]; then kv folder "$n"; else kv file "$n"; fi
done

# Plugins a fresh install doesn't have (plugins.sh lists their versions).
sec added-plugins
splug=$(sed -n 's/^stock-plugin *= *//p' "$base")
for p in "$B"/plugins/*.plg; do
    [ -e "$p" ] || continue
    printf '%s\n' "$splug" | grep -qxF "${p##*/}" || kv plugin "${p##*/}"
done

# The go file runs at every start: any line beyond the stock ones is a change someone made.
sec go-file
if [ -r "$B/go" ]; then
    sgo=$(sed -n 's/^go-line *= *//p' "$base")
    tr -d '\r' < "$B/go" | grep -v '^[[:space:]]*#' | grep -v '^[[:space:]]*$' | while IFS= read -r line; do
        printf '%s\n' "$sgo" | grep -qxF "$line" || kv added-line "$(printf '%s\n' "$line" | hideargs)"
    done
fi

# Add-on packages and drivers placed on the flash drive.
sec added-packages
for x in "$HOST"/boot/extra/* "$B"/modprobe.d/*; do
    [ -e "$x" ] && kv file "${x#$HOST/boot/}"
done
exit 0
