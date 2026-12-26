#!/bin/sh
# storage.sh (Unraid): the array and pools: which disk sits in which slot, sizes, file systems, disk health.
# Reads: $HOST/emhttp/disks.ini, $HOST/emhttp/smart/<disk>, $HOST/boot/config/disk.cfg, $HOST/boot/config/pools/*.cfg.
# Disk serial numbers appear only as a short fingerprint (the "id" Unraid shows is model_serial).
# Temperatures are left out on purpose: they change all the time.
# Checked on: Unraid 7 (disks.ini as Unraid's diagnostics and monitor read it), 2026-12-22.
. "$COLLECT/lib.sh"
E=$HOST/emhttp
inirows "$E/disks.ini" | awk -F'\t' '
    $1 != last { last = $1; print "\n[disk-slot " $1 "]" }
    $2 == "type" || $2 == "device" || $2 == "fsType" || $2 == "fsProfile" || $2 == "luksState" || $2 == "spindownDelay" || $2 == "rotational" || $2 == "transport" || $2 == "status" || $2 == "color" { if ($3 != "") print tolower($2) " = " $3 }
    $2 == "size" && $3 ~ /^[0-9]+$/ && $3 > 0 { printf "size = %.0f GB\n", $3 * 1024 / 1000000000 }
    $2 == "id" && $3 != "" {
        # the id is MODEL_SERIAL, and SAS disks add _WWN after the serial: neither may stay in the model
        m = $3; n = split(m, part, "_"); tail = part[n]
        sub(/_[^_]*$/, "", m)
        if (n >= 3 && tail ~ /^3[0-9a-fA-F]+$/ && length(tail) >= 16) sub(/_[^_]*$/, "", m)
        print "model = " m; print "id = " $3 }' |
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
    # ATA disks have an attribute table; SAS disks a "SMART Health Status" line; NVMe a "Critical Warning" line
    tr -d '\r' < "$f" | awk '
        /SMART overall-health self-assessment test result:/ { h = $NF }
        /^SMART Health Status:/ { h = $0; sub(/^SMART Health Status: */, "", h) }
        /^Critical Warning:/ { cw = $NF; h = (cw ~ /^0x0+$/) ? "OK" : "warning " cw }
        /^Elements in grown defect list:/ { print "grown-defects = " $NF }
        /^Media and Data Integrity Errors:/ { print "media-errors = " $NF }
        /^Percentage Used:/ { print "worn = " $NF }
        NR > 7 && $1 ~ /^[0-9]+$/ && NF >= 10 { ata = 1
            if ($1 == 5) print "reallocated = " $10
            if ($1 == 187) print "uncorrectable-reported = " $10
            if ($1 == 197) print "pending = " $10
            if ($1 == 198) print "offline-uncorrectable = " $10
            if ($9 ~ /FAILING_NOW/) f++ }
        END {
            if (h != "") print "health = " h
            if (ata) print "failing-now = " (f + 0)
            else if (h == "") print "failing-now = not known" }' "$f"
done
# disk.cfg: array settings (start on boot, spin-down, write method, each disk's file system and spin-down)
if [ -r "$HOST/boot/config/disk.cfg" ]; then
    sec array-settings
    inirows "$HOST/boot/config/disk.cfg" | while IFS="$(printf '\t')" read -r s k v; do
        case $k in diskId*|*Serial*|*serial*) continue ;; esac
        kv "$k" "$(value "$k" "$v")"
    done
fi
# smart-one.cfg: per-disk health-check settings the owner changed (warning levels, which attributes to watch)
if [ -r "$HOST/boot/config/smart-one.cfg" ]; then
    sec smart-settings
    # sections are named by the disk id, which holds the serial: a fingerprint stands in for it
    inirows "$HOST/boot/config/smart-one.cfg" | while IFS="$(printf '\t')" read -r s k v; do kv "disk-$(fp "$s").$k" "$v"; done
fi
for f in "$HOST"/boot/config/pools/*.cfg; do
    [ -r "$f" ] || continue
    n=${f##*/}; sec "pool ${n%.cfg}"
    inirows "$f" | while IFS="$(printf '\t')" read -r s k v; do
        case $k in diskId*|*Serial*|*serial*|*UUID*|*uuid*) [ -n "$v" ] && kv "$k" "fp:$(fp "$v")" ;; *) kv "$k" "$(value "$k" "$v")" ;; esac
    done
done
exit 0
