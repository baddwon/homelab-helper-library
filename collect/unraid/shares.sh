#!/bin/sh
# shares.sh (Unraid): user shares and how they are shared (SMB, NFS), from the flash drive's settings.
# Reads: $HOST/boot/config/shares/*.cfg, $HOST/boot/config/share.cfg, $HOST/boot/config/smb-extra.conf,
# $HOST/emhttp/shares.ini, sec.ini, sec_nfs.ini (every share, also those at default settings). Share settings hold no passwords;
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
# Unraid's live view of every share, also those left at default settings (they have no .cfg file): how files are
# spread and cached, and how each is offered over SMB and NFS, with who may read and write. Sizes are left out.
E=$HOST/emhttp
for f in shares.ini sec.ini sec_nfs.ini; do
    [ -r "$E/$f" ] || continue
    inirows "$E/$f" | awk -F'\t' -v w="${f%.ini}" '
        BEGIN { split("allocator floor splitLevel include exclude useCache cachePool cachePool2 cow comment export security readList writeList hostList caseSensitive volsizelimit fruit", k, " "); for (i in k) want[k[i]] = 1 }
        $1 != "-" && want[$2] && $3 != "" { if ($1 != last) { last = $1; print "\n[share-" w " " $1 "]" } print $2 " = " $3 }'
done
# smb-extra.conf: the owner's own Samba lines (extra shares, options). A secret-looking value is hidden.
if [ -r "$HOST/boot/config/smb-extra.conf" ]; then
    sec smb-extra
    tr -d '\r' < "$HOST/boot/config/smb-extra.conf" | grep -v '^[[:space:]]*[#;]' | grep . | head -n 200 | while IFS= read -r line; do
        case $line in
            *=*) k=$(printf '%s' "${line%%=*}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'); v=$(printf '%s' "${line#*=}" | sed 's/^[[:space:]]*//')
                 kv line "$k = $(value "$k" "$v")" ;;
            *) kv line "$(printf '%s\n' "$line" | sed 's/^[[:space:]]*//' | hideargs)" ;;
        esac
    done
fi
exit 0
