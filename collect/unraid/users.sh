#!/bin/sh
# users.sh (Unraid): the server's user accounts (names and descriptions only) and how many SSH keys root has.
# Reads: $HOST/emhttp/users.ini, counts lines in $HOST/boot/config/ssh/root/authorized_keys.
# Never reads passwd, shadow or smbpasswd.
# Checked on: Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
inirows "$HOST/emhttp/users.ini" | awk -F'\t' '
    $1 != last { last = $1; print "\n[user " $1 "]" }
    $2 == "desc" && $3 != "" { print "description = " $3 }
    $2 == "idx" { print "number = " $3 }'
k=$HOST/boot/config/ssh/root/authorized_keys
sec ssh-keys
[ -r "$k" ] && kv root-keys "$(grep -c '^ssh-\|^ecdsa-' "$k")"
exit 0
