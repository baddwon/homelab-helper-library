#!/bin/sh
# hardware.sh (any Linux): what the machine is made of. Board, BIOS, CPU, memory, PCIe devices, disks, USB.
# Reads: $SYS (/sys), $PROC (/proc), and $DMI (the host's /sys/firmware/dmi/tables, an optional read-only mount).
# Never prints serial numbers, UUIDs or asset tags. Checked on: Unraid 7 (kernel 6.x), 2026-12-22.
. "$COLLECT/lib.sh"
SYS=${SYS:-/sys}; PROC=${PROC:-/proc}
D=$SYS/class/dmi/id

sec system
kv maker "$(first "$D/sys_vendor")"
kv model "$(first "$D/product_name")"
kv version "$(first "$D/product_version")"
kv family "$(first "$D/product_family")"
kv chassis-type "$(first "$D/chassis_type")"

sec board
kv maker "$(first "$D/board_vendor")"
kv model "$(first "$D/board_name")"
kv version "$(first "$D/board_version")"

sec bios
kv maker "$(first "$D/bios_vendor")"
kv version "$(first "$D/bios_version")"
kv date "$(first "$D/bios_date")"

sec cpu
if [ -r "$PROC/cpuinfo" ]; then
    kv model "$(awk -F': ' '/^model name/ { print $2; exit }' "$PROC/cpuinfo")"
    kv sockets "$(awk -F': ' '/^physical id/ { s[$2] = 1 } END { n = 0; for (i in s) n++; if (n == 0) n = 1; print n }' "$PROC/cpuinfo")"
    kv cores "$(awk -F': ' '/^physical id/ { p = $2 } /^core id/ { c[p "-" $2] = 1 } END { n = 0; for (i in c) n++; print n }' "$PROC/cpuinfo")"
    kv threads "$(grep -c '^processor' "$PROC/cpuinfo")"
fi

sec memory
# Rounded to a tenth of a GiB: the exact figure moves by a few kB between kernels.
kv total "$(awk '/^MemTotal:/ { printf "%.1f GiB", $2 / 1048576 }' "$PROC/meminfo" 2>/dev/null)"

# Memory sticks, slots and chassis come only from the DMI tables (needs the optional mount).
if [ -n "${DMI:-}" ] && [ -r "$DMI/DMI" ] && [ -n "${HH_LOOK:-}" ]; then
    "$HH_LOOK" smbios "$DMI"
fi

# PCIe and other PCI devices: address, class, maker and device numbers, driver, link in use, physical slot.
for p in "$SYS"/bus/pci/devices/*; do
    [ -e "$p/class" ] || continue
    a=${p##*/}
    sec "pci $a"
    kv class "$(first "$p/class")"
    kv vendor-id "$(first "$p/vendor")"
    kv device-id "$(first "$p/device")"
    sv=$(first "$p/subsystem_vendor"); [ -n "$sv" ] && kv subsystem "$sv:$(first "$p/subsystem_device")"
    [ -e "$p/driver" ] && kv driver "$(basename "$(readlink "$p/driver")")"
    kv link-speed "$(first "$p/current_link_speed")"
    kv link-width "$(first "$p/current_link_width")"
    kv max-link-speed "$(first "$p/max_link_speed")"
    kv max-link-width "$(first "$p/max_link_width")"
    # the bridge ports above it, nearest last: a slot in the DMI tables often names the port, not the card
    up=$(readlink -f "$p" 2>/dev/null | tr '/' '\n' | grep -E '^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$' | grep -vx "$a" | tr '\n' ' ')
    [ -n "$up" ] && kv upstream "${up% }"
    for s in "$SYS"/bus/pci/slots/*; do
        [ -r "$s/address" ] || continue
        case $a in "$(first "$s/address")".*) kv slot "${s##*/}" ;; esac
    done
done

# Disks the kernel sees (not partitions, not virtual devices).
for b in "$SYS"/block/*; do
    n=${b##*/}
    case $n in loop*|ram*|zram*|dm-*|md*|nbd*|sr*) continue ;; esac
    [ -e "$b/device" ] || continue
    sec "disk $n"
    kv model "$(first "$b/device/model" | sed 's/ *$//')"
    kv maker "$(first "$b/device/vendor" | sed 's/ *$//')"
    s=$(first "$b/size"); [ -n "$s" ] && kv size "$(awk -v s="$s" 'BEGIN { printf "%.0f GB", s * 512 / 1000000000 }')"
    r=$(first "$b/queue/rotational"); case $r in 1) kv kind spinning ;; 0) kv kind solid-state ;; esac
    case $n in nvme*) kv bus nvme ;; esac
done

# USB devices (hubs left out).
for u in "$SYS"/bus/usb/devices/*; do
    [ -r "$u/idVendor" ] || continue
    [ "$(first "$u/bDeviceClass")" = 09 ] && continue
    sec "usb ${u##*/}"
    kv vendor-id "$(first "$u/idVendor")"
    kv product-id "$(first "$u/idProduct")"
    kv maker "$(first "$u/manufacturer")"
    kv product "$(first "$u/product")"
done
exit 0
