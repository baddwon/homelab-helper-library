#!/bin/sh
# storage.sh (Unraid): the array and pools: which disk sits in which slot, sizes, file systems, disk health.
# Reads: $HOST/emhttp/disks.ini, $HOST/emhttp/smart/<disk>, $HOST/boot/config/pools/*.cfg.
# Disk serial numbers appear only as a short fingerprint (the "id" Unraid shows is model_serial).
# Temperatures are left out on purpose: they change all the time.
# Checked on: Unraid 7 (disks.ini as Unraid's diagnostics and monitor read it), 2026-12-22.
. "$COLLECT/lib.sh"
E=$HOST/emhttp
inirows "$E/disks.ini" | awk -F'\t' '
    $1 != last { last = $1; print "\n[disk-slot " $1 "]" }
    $2 == "type" || $2 == "device" || $2 == "fsType" || $2 == "rotational" || $2 == "transport" || $2 == "status" || $2 == "color" { if ($3 != "") print tolower($2) " = " $3 }
    $2 == "size" && $3 ~ /^[0-9]+$/ && $3 > 0 { printf "size = %.0f GB\n", $3 * 1024 / 1000000000 }
    $2 == "id" && $3 != "" { m = $3; sub(/_[^_]*$/, "", m); print "model = " m; print "id = " $3 }' |
while IFS= read -r line; do
    case $line in
        "id = "*) kv disk-fingerprint "$(fp "${line#id = }")" ;;
        *) printf '%s\n' "$line" ;;
    esac
done
# Disk health from the SMART results Unraid already keeps (attributes 5, 187, 197, 198 and any failing now).
for f in "$E"/smart/*; do
    [ -r "$f" ] || continue
    n=${f##*/}; case $n in *.*) continue ;; esac
    sec "smart $n"
    awk 'NR > 7 && $1 ~ /^[0-9]+$/ {
            if ($1 == 5) print "reallocated = " $10
            if ($1 == 187) print "uncorrectable-reported = " $10
            if ($1 == 197) print "pending = " $10
            if ($1 == 198) print "offline-uncorrectable = " $10
            if ($9 ~ /FAILING_NOW/) f++ }
        END { print "failing-now = " (f + 0) }' "$f"
done
for f in "$HOST"/boot/config/pools/*.cfg; do
    [ -r "$f" ] || continue
    n=${f##*/}; sec "pool ${n%.cfg}"
    inirows "$f" | while IFS="$(printf '\t')" read -r s k v; do
        case $k in diskId*|*Serial*) [ -n "$v" ] && kv "$k" "fp:$(fp "$v")" ;; *) kv "$k" "$(value "$k" "$v")" ;; esac
    done
done
exit 0
