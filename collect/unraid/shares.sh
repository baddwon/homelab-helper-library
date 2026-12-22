#!/bin/sh
# shares.sh (Unraid): user shares and how they are shared (SMB, NFS), from the flash drive's settings.
# Reads: $HOST/boot/config/shares/*.cfg, $HOST/boot/config/share.cfg. Share settings hold no passwords;
# any setting whose name says it holds a secret is hidden anyway.
# Checked on: Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
sec shares-overall
inirows "$HOST/boot/config/share.cfg" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
for f in "$HOST"/boot/config/shares/*.cfg; do
    [ -r "$f" ] || continue
    n=${f##*/}; sec "share ${n%.cfg}"
    inirows "$f" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
done
exit 0
