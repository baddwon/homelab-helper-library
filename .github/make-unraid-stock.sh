#!/bin/bash
# make-unraid-stock.sh <webgui checkout> <tag>...: writes platform/unraid/stock/<tag>.conf from Unraid's public
# web interface source (https://github.com/unraid/webgui), one file per release.
# The stock values come from the source's default settings files; the known file list from Unraid's own
# diagnostics script (which files it treats as Unraid's). Not yet checked against a fresh install.
set -eu
W=$1; shift
out=$(cd "$(dirname "$0")/.." && pwd)/platform/unraid/stock
mkdir -p "$out"
ini2kv() { # sectioned or plain KEY="value" lines -> "key = value" (section.key when in a section)
    awk '{ gsub(/\r/, "") } /^\[/ { s = $0; gsub(/^\[|\].*$/, "", s); next }
        /^[A-Za-z0-9_.:-]+=/ { i = index($0, "="); k = substr($0, 1, i - 1); v = substr($0, i + 1); gsub(/^"|"$/, "", v); print (s == "" ? k : s "." k) " = " v }'
}
for t in "$@"; do
    g() { git -C "$W" show "$t:$1"; }
    {
        echo "# Unraid $t stock baseline: what a fresh install has. Built by .github/make-unraid-stock.sh."
        echo "version = $t"
        echo "source  = https://github.com/unraid/webgui/tree/$t (emhttp/plugins/dynamix/default.cfg, emhttp/plugins/dynamix.docker.manager/default.cfg, emhttp/plugins/dynamix.apcupsd/default.cfg, emhttp/plugins/dynamix.vm.manager/scripts/libvirtconfig, emhttp/plugins/dynamix/scripts/diagnostics)"
        echo "checked = from Unraid's source, not yet checked on a fresh install"
        echo "# Files and folders in /boot/config that Unraid itself makes or keeps (shell patterns)."
        for k in go go.safemode ident.cfg network.cfg network-extra.cfg network-rules.cfg share.cfg disk.cfg docker.cfg domain.cfg \
            flash.cfg smart-one.cfg smart-all.cfg rsyslog.cfg rsyslog.conf nginx.cfg super.dat '*.key' passwd shadow smbpasswd \
            secrets.tdb machine-id random-seed drift forcesync parity-checks.log ssh ssl shares pools plugins plugins-removed \
            plugins-error wireguard modprobe.d firmware; do echo "known-file = $k"; done
        echo "stock-plugin = unRAIDServer.plg"
        echo "go-line = /usr/local/sbin/emhttp"
        echo "go-line = /usr/local/sbin/emhttp &"
        echo; echo "[/boot/config/plugins/dynamix/dynamix.cfg]"; g emhttp/plugins/dynamix/default.cfg | ini2kv
        echo; echo "[/boot/config/docker.cfg]"; g emhttp/plugins/dynamix.docker.manager/default.cfg | ini2kv
        echo; echo "[/boot/config/plugins/dynamix.apcupsd/dynamix.apcupsd.cfg]"; g emhttp/plugins/dynamix.apcupsd/default.cfg | ini2kv
        echo; echo "[/boot/config/domain.cfg]"
        g emhttp/plugins/dynamix.vm.manager/scripts/libvirtconfig | sed -n '/\$cfg_defaults = \[/,/\];/p' |
            sed -n 's/^ *"\([A-Z_]*\)" *=> *"\([^"]*\)".*/\1 = \2/p'
    } > "$out/$t.conf"
    echo "wrote $out/$t.conf ($(grep -c ' = ' "$out/$t.conf") lines)"
done
