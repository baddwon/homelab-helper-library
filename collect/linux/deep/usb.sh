#!/bin/sh
# deep/usb.sh (deep look): USB devices plugged into the server, such as Zigbee or Z-Wave sticks, UPS units and TV
# tuners, so a container or service that needs one is not missed and a rebuild knows to plug it back in.
# Reads: $SYS/bus/usb/devices/*/idVendor, idProduct, manufacturer, product, bDeviceClass. Hubs are left out. The
# serial file is never read.
# Checked on: Linux sysfs USB layout (Documentation/ABI/stable/sysfs-bus-usb), 2026-12-24.
. "$COLLECT/lib.sh"
sec usb-devices
for d in "$SYS"/bus/usb/devices/*; do
    [ -r "$d/idVendor" ] || continue
    [ "$(first "$d/bDeviceClass")" = 09 ] && continue
    kv device "$(first "$d/idVendor"):$(first "$d/idProduct") | $(first "$d/manufacturer" | grep . || echo unknown maker) | $(first "$d/product" | grep . || echo unknown product)"
done
