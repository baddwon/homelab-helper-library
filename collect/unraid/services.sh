#!/bin/sh
# services.sh (Unraid): server-wide settings: identification, web page ports and SSL, SSH, SMB, NFS, NTP, syslog.
# Reads: $HOST/boot/config/ident.cfg, $HOST/boot/config/rsyslog.cfg. Values whose names say they hold a
# secret are hidden.
# Checked on: Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
for f in ident.cfg rsyslog.cfg; do
    [ -r "$HOST/boot/config/$f" ] || continue
    sec "${f%.cfg}"
    inirows "$HOST/boot/config/$f" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
done
exit 0
