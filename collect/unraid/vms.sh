#!/bin/sh
# vms.sh (Unraid, libvirt): each VM's settings: memory, CPUs, disks, passed-through devices, networks, autostart.
# Reads: $HOST/libvirt/qemu/*.xml and autostart/ (the optional read-only mount of /etc/libvirt), and whether
# $HOST/libvirt-run/<name>.pid exists (the optional mount of /var/run/libvirt/qemu: running or stopped). Never prints
# a display password (the passwd setting) and never opens the libvirt socket.
# Checked on: libvirt domain XML format (https://libvirt.org/formatdomain.html), Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
for x in "$HOST"/libvirt/qemu/*.xml; do
    [ -r "$x" ] || continue
    n=${x##*/}; n=${n%.xml}
    sec "vm $n"
    # libvirt names the pid file after the VM's own name, which can differ from the file's
    vn=$(tr '\n' ' ' < "$x" | grep -o '<name>[^<]*</name>' | head -n 1 | sed 's:</*name>::g')
    if [ -d "$HOST/libvirt-run" ]; then
        if [ -n "$vn" ] && [ -e "$HOST/libvirt-run/$vn.pid" ]; then kv state running; else kv state stopped; fi
    fi
    [ -e "$HOST/libvirt/qemu/autostart/${vn:-$n}.xml" ] && kv autostart yes
    # One tag per line is enough for libvirt's own files; attributes are read by name.
    tr '\n' ' ' < "$x" | sed 's/</\n</g' | awk '
        function attr(a,   r) { r = ""; if (match($0, " " a "=\"[^\"]*")) { r = substr($0, RSTART + length(a) + 3, RLENGTH - length(a) - 3) } return r }
        /^<name>/ && !named { v = $0; sub(/^<name>/, "", v); sub(/ *$/, "", v); print "name = " v; named = 1 }
        /^<memory/ { u = attr("unit"); v = $0; sub(/^<memory[^>]*>/, "", v); sub(/ .*/, "", v); print "memory = " v " " (u == "" ? "KiB" : u) }
        /^<vcpu/ { v = $0; sub(/^<vcpu[^>]*>/, "", v); sub(/ .*/, "", v); print "cpus = " v }
        /^<type / { print "machine = " attr("machine") }
        /^<disk / { indisk = 1; dev = attr("device") }
        indisk && /^<source / { s = attr("file"); if (s == "") s = attr("dev"); if (s != "") print "disk = " dev " " s }
        /^<\/disk/ { indisk = 0 }
        /^<hostdev / { inhd = 1; hd++ }
        inhd && /^<address / && attr("bus") != "" { p = sprintf("%s:%s:%s.%s", attr("domain"), attr("bus"), attr("slot"), attr("function")); gsub(/0x/, "", p); print "host-device = " p; inhd = 0 }
        /^<\/hostdev/ { inhd = 0 }
        /^<interface / { innet = 1; kind = attr("type") }
        innet && /^<source / { print "network = " kind " " attr("bridge") attr("network") }
        innet && /^<mac / { print "mac = " attr("address") }
        innet && /^<model / { print "network-model = " attr("type") }
        /^<\/interface/ { innet = 0 }
        /^<graphics / { print "display = " attr("type") }
        END { if (hd > 0) print "host-devices = " hd }
    '
done
exit 0
