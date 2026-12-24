#!/bin/sh
# deep/files.sh (Unraid, deep look): files that show a tool or a job the normal look can miss, found by name:
# backup and sync tool settings, scripts kept in shares, remote shares mounted by Unassigned Devices, how many keys
# may log in as root, and disks outside the array and pools.
# Reads: file NAMES in $HOST/appdata (5 levels), $HOST/boot/config (4 levels) and, only with DEEP_SHARES=yes (it can
# wake sleeping disks), the top 3 levels of $HOST/shares; Unassigned Devices' samba_mount.cfg (server, share and
# where it is mounted, never the user or password); the number of lines in $HOST/boot/config/ssh/root/authorized_keys
# (never the keys); $HOST/emhttp/devs.ini (disks not assigned anywhere; serials become fingerprints).
# Checked on: Unassigned Devices plugin settings format, Unraid 7 devs.ini, 2026-12-24.
. "$COLLECT/lib.sh"
look_in() { # look_in <folder> <depth> <host folder it stands for>
    find "$1" -maxdepth "$2" \( -path "$HOST/shares/appdata" -prune \) -o -type f \( \
        -name rclone.conf -o -name 'restic*.env' -o -name '.restic*' -o -name 'kopia.config' -o -name '*.kopia' -o -name 'borgmatic*.y*ml' \
        -o -name 'Duplicati-server.sqlite' -o -name 'duplicacy.json' -o -name '.duplicacy' -o -name 'rsnapshot.conf' -o -name 'urbackup*.conf' \
        -o -name 'resticprofile.*' -o -name 'autorestic.y*ml' -o -name 'backrest*.json' \) -print 2>/dev/null | sort | head -n 100 |
    while IFS= read -r f; do
        b=${f##*/}
        case $b in
            rclone.conf) t=rclone ;; *restic*) t=restic ;; *kopia*) t=Kopia ;; borgmatic*) t=borgmatic ;; Duplicati*) t=Duplicati ;;
            *duplicacy*) t=Duplicacy ;; rsnapshot.conf) t=rsnapshot ;; urbackup*) t=UrBackup ;; backrest*) t=Backrest ;; *) t=other ;;
        esac
        kv tool "$t | $3${f#"$1"}"
    done
}
sec backup-tool-files
look_in "$HOST/appdata" 5 /mnt/user/appdata
look_in "$HOST/boot/config" 4 /boot/config
[ "${DEEP_SHARES:-no}" = yes ] && look_in "$HOST/shares" 3 /mnt/user
# scripts kept in shares: listed by name, never read
sec scripts-in-shares
if [ "${DEEP_SHARES:-no}" = yes ]; then
    find "$HOST/shares" -maxdepth 3 \( -path "$HOST/shares/appdata" -prune \) -o -type f \( -name '*.sh' -o -name '*.py' -o -name '*.ps1' \) -print 2>/dev/null |
        sort | head -n 200 | while IFS= read -r f; do kv script "/mnt/user${f#"$HOST/shares"}"; done
else
    kv skipped "array shares not ticked"
fi
# Unassigned Devices: remote shares mounted on this server (SMB and NFS)
sec remote-mounts
u=$HOST/boot/config/plugins/unassigned.devices/samba_mount.cfg
if [ -r "$u" ]; then
    tr -d '\r' < "$u" | awk '
        /^\[/ { if (s != "" && p != "") print "mount = " s " | " p " | " m; s = $0; gsub(/^\[|\]$/, "", s); gsub(/"/, "", s); p = ""; m = ""; next }
        /^protocol *=/ { p = $0; sub(/^[^=]*= */, "", p); gsub(/"/, "", p) }
        /^mountpoint *=/ { m = $0; sub(/^[^=]*= */, "", m); gsub(/"/, "", m) }
        END { if (s != "" && p != "") print "mount = " s " | " p " | " m }'
fi
sec root-login
k=$HOST/boot/config/ssh/root/authorized_keys
[ -r "$k" ] && kv root-login-keys "$(grep -cv '^[[:space:]]*\(#\|$\)' "$k")"
# disks not in the array or a pool (Unassigned Devices, or a new disk)
sec unassigned-disks
inirows "$HOST/emhttp/devs.ini" | awk -F '\t' '$2 == "device" || $2 == "id" || $2 == "size" { v[$1, $2] = $3; s[$1] = 1 }
    END { for (k in s) print k "\t" v[k, "device"] "\t" v[k, "id"] "\t" v[k, "size"] }' | sort | while IFS="$(printf '\t')" read -r n dev id size; do
    m=$(printf '%s' "$id" | sed 's/_[^_]*$//')
    kv disk "$dev | ${m:-unknown model} | disk-$(fp "$id") | ${size:-?} KB"
done
