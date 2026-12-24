#!/bin/sh
# vms.sh (Unraid, libvirt): each VM's settings: memory, CPUs, disks, passed-through devices, networks, autostart.
# Reads: $HOST/libvirt/qemu/*.xml and autostart/ (the optional read-only mount of /etc/libvirt), and whether
# $HOST/libvirt-run/<name>.pid exists (the optional mount of /var/run/libvirt/qemu: running or stopped). With only
# the run folder mounted, the running VMs' settings from $HOST/libvirt-run/<name>.xml. Never prints
# a display password (the passwd setting) and never opens the libvirt socket. Also $HOST/boot/config/vfio-pci.cfg
# $HOST/boot/syslinux/syslinux.cfg or $HOST/boot/grub/grub.cfg, $HOST/boot/config/modprobe.d/*.conf (devices bound
# for passthrough at boot, the kernel boot options, module options).
# Checked on: libvirt domain XML format (https://libvirt.org/formatdomain.html), Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
# Without the settings mount (Unraid keeps /etc/libvirt in its own image, mounted only while the VM manager runs,
# and private, so a "slave" mount of it can stop the container from starting), the run folder still has each
# RUNNING VM's whole settings: libvirt keeps <name>.xml there, the settings inside a <domstatus> wrapper.
fromrun=no
set -- "$HOST"/libvirt/qemu/*.xml
if [ ! -e "$1" ]; then fromrun=yes; set -- "$HOST"/libvirt-run/*.xml; fi
for x in "$@"; do
    [ -r "$x" ] || continue
    n=${x##*/}; n=${n%.xml}
    if [ "$fromrun" = yes ]; then
        xml=$(tr '\n' ' ' < "$x" | sed -n 's:.*\(<domain[ >].*</domain>\).*:\1:p')
        [ -n "$xml" ] || continue
    else
        xml=$(tr '\n' ' ' < "$x")
    fi
    sec "vm $n"
    # libvirt names the pid file after the VM's own name, which can differ from the file's
    vn=$(printf '%s\n' "$xml" | grep -o '<name>[^<]*</name>' | head -n 1 | sed 's:</*name>::g')
    if [ "$fromrun" = yes ]; then kv state running; kv settings-from "the run folder (running VMs only)"
    elif [ -d "$HOST/libvirt-run" ]; then
        if [ -n "$vn" ] && [ -e "$HOST/libvirt-run/$vn.pid" ]; then kv state running; else kv state stopped; fi
    fi
    # the autostart entry is a link to /etc/libvirt/..., which does not exist inside this container: the link is enough
    if [ "$fromrun" = no ]; then
        a=$HOST/libvirt/qemu/autostart/${vn:-$n}.xml
        if [ -e "$a" ] || [ -L "$a" ]; then kv autostart yes; else kv autostart no; fi
    fi
    # One tag per line is enough for libvirt's own files; attributes are read by name.
    # libvirt writes attributes in single quotes, other tools in double: one kind for the reader below
    printf '%s\n' "$xml" | tr "'" '"' | sed 's/</\n</g' | awk '
        function attr(a,   r) { r = ""; if (match($0, " " a "=\"[^\"]*")) { r = substr($0, RSTART + length(a) + 3, RLENGTH - length(a) - 3) } return r }
        /^<name>/ && !named { v = $0; sub(/^<name>/, "", v); sub(/ *$/, "", v); print "name = " v; named = 1 }
        /^<memory[ >]/ { u = attr("unit"); v = $0; sub(/^<memory[^>]*>/, "", v); sub(/ .*/, "", v); print "memory = " v " " (u == "" ? "KiB" : u) }
        /^<vcpu[ >]/ { v = $0; sub(/^<vcpu[^>]*>/, "", v); sub(/ .*/, "", v); print "cpus = " v }
        /^<type / { print "machine = " attr("machine") }
        /^<disk / { indisk = 1; dev = attr("device"); src = ""; fmt = ""; tgt = ""; bus = "" }
        indisk && /^<driver / { fmt = attr("type") }
        indisk && /^<source / { src = attr("file"); if (src == "") src = attr("dev") }
        indisk && /^<target / { tgt = attr("dev"); bus = attr("bus") }
        /^<\/disk/ { indisk = 0
            if (src != "" && dev == "cdrom") print "cd-image = " src
            else if (src != "") { print "disk = " dev " " src; print "disk-setup = " tgt " | " bus " | " fmt " | " src } }
        /^<cpu / { print "cpu-mode = " attr("mode") }
        /^<topology / { print "cpu-layout = " attr("sockets") " sockets, " attr("cores") " cores, " attr("threads") " threads" }
        /^<nvram/ { v = $0; sub(/^<nvram[^>]*>/, "", v); sub(/[ \t]*$/, "", v); print "uefi-settings-file = " (v == "" ? "yes" : v) }
        /^<description>/ { v = $0; sub(/^<description>/, "", v); sub(/[ \t]*$/, "", v); if (v != "") print "description = " v }
        /^<filesystem / { infs = 1; fsrc = ""; ftgt = "" }
        infs && /^<source / { fsrc = attr("dir") }
        infs && /^<target / { ftgt = attr("dir") }
        /^<\/filesystem/ { infs = 0; if (fsrc != "") print "shared-folder = " fsrc " -> " ftgt }
        /^<tpm / { print "tpm = " attr("model") }
        /^<rom / && attr("file") != "" { print "device-rom = " attr("file") }
        /^<vcpupin / { print "cpu-pin = " attr("vcpu") " -> " attr("cpuset") }
        /^<emulatorpin / { print "emulator-pin = " attr("cpuset") }
        /^<loader / { print "firmware = " (attr("type") == "pflash" ? "uefi" : attr("type")) }
        inhd && /^<vendor / { uv = attr("id") }
        inhd && /^<product / { u = uv ":" attr("id"); gsub(/0x/, "", u); print "host-usb = " u }
        /^<hostdev / { inhd = 1; hd++ }
        inhd && /^<address / && attr("bus") != "" && attr("slot") != "" { p = sprintf("%s:%s:%s.%s", attr("domain"), attr("bus"), attr("slot"), attr("function")); gsub(/0x/, "", p); print "host-device = " p; inhd = 0 }
        /^<\/hostdev/ { inhd = 0 }
        /^<interface / { innet = 1; kind = attr("type") }
        innet && /^<source / { print "network = " kind " " attr("bridge") attr("network") }
        innet && /^<mac / { print "mac = " attr("address") }
        innet && /^<model / { print "network-model = " attr("type") }
        /^<\/interface/ { innet = 0 }
        /^<graphics / { print "display = " attr("type") }
        END { if (hd > 0) print "host-devices = " hd }
    ' | while IFS= read -r line; do
        # a whole disk given to the VM is named by id, and the id holds its serial: a fingerprint stands in for it
        case $line in
            */dev/disk/by-id/*) pre=${line%%/dev/disk/by-id/*}; id=${line#*/dev/disk/by-id/}; rest=""
                case $id in *" "*) rest=" ${id#* }"; id=${id%% *} ;; esac
                printf '%s/dev/disk/by-id/disk-%s%s\n' "$pre" "$(fp "$id")" "$rest" ;;
            *) printf '%s\n' "$line" ;;
        esac
    done
done
# libvirt's own networks (for example the default NAT network virbr0)
for x in "$HOST"/libvirt/qemu/networks/*.xml; do
    [ -r "$x" ] || continue
    sec "vm-network ${x##*/}"
    tr '\n' ' ' < "$x" | tr "'" '"' | sed 's/</\n</g' | awk '
        function attr(a,   r) { r = ""; if (match($0, " " a "=\"[^\"]*")) { r = substr($0, RSTART + length(a) + 3, RLENGTH - length(a) - 3) } return r }
        /^<name>/ { v = $0; sub(/^<name>/, "", v); sub(/ *$/, "", v); print "name = " v }
        /^<bridge / { print "bridge = " attr("name") }
        /^<forward / { print "forward = " attr("mode") }
        /^<ip / { print "address = " attr("address") " " attr("netmask") }'
done
# Passthrough needs the host side too: devices bound to vfio at boot, the kernel's boot options (syslinux, or GRUB
# on newer flash layouts) and module options in modprobe.d.
sec boot-setup
if [ -r "$HOST/boot/config/vfio-pci.cfg" ]; then
    tr -d '\r' < "$HOST/boot/config/vfio-pci.cfg" | sed -n 's/^BIND=//p' | tr -d '"' | tr ' ' '\n' | grep . | while IFS= read -r b; do kv bound-to-vfio "${b%%|*} | ${b#*|}"; done
fi
if [ -r "$HOST/boot/syslinux/syslinux.cfg" ]; then
    tr -d '\r' < "$HOST/boot/syslinux/syslinux.cfg" | awk '/^ *label /{l=$0; sub(/^ *label */, "", l)} /^ *menu default/{d=l} /^ *append /{a[l]=$0} END { x = a[d]; if (x == "") for (k in a) { x = a[k]; break } sub(/^ *append */, "", x); if (x != "") print "boot-options = " x }'
fi
if [ -r "$HOST/boot/grub/grub.cfg" ]; then
    tr -d '\r' < "$HOST/boot/grub/grub.cfg" | awk '/^[[:space:]]*linux[[:space:]]/ { sub(/^[[:space:]]*linux[[:space:]]+[^[:space:]]+[[:space:]]*/, ""); print "grub-boot-options = " $0; exit }'
fi
for m in "$HOST"/boot/config/modprobe.d/*.conf; do
    [ -r "$m" ] || continue
    tr -d '\r' < "$m" | grep -v '^[[:space:]]*#' | grep . | head -n 20 | while IFS= read -r line; do kv module-option "${m##*/}: $(printf '%s\n' "$line" | hideargs)"; done
done
exit 0
