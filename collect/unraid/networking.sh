#!/bin/sh
# networking.sh (Unraid): network settings as saved on the flash drive: interfaces, bonds, bridges, VLANs,
# addresses, gateway, DNS; WireGuard tunnel names (never their files: they hold private keys).
# Reads: $HOST/boot/config/network.cfg, network-extra.cfg, network-rules.cfg; lists $HOST/boot/config/wireguard/.
# Checked on: Unraid 7 (network.cfg KEY[n]="value" lines), 2026-12-22.
. "$COLLECT/lib.sh"
for f in network.cfg network-extra.cfg network-rules.cfg; do
    [ -r "$HOST/boot/config/$f" ] || continue
    sec "${f%.cfg}"
    inirows "$HOST/boot/config/$f" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
done
sec wireguard
for w in "$HOST"/boot/config/wireguard/*.conf; do
    [ -e "$w" ] && kv tunnel "$(basename "$w" .conf)"
done
exit 0
