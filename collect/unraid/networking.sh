#!/bin/sh
# networking.sh (Unraid): network settings as saved on the flash drive: interfaces, bonds, bridges, VLANs,
# addresses, gateway, DNS; which network port has which hardware address; Docker's network settings (custom
# networks, their subnets, gateways and ranges); WireGuard tunnel names (never their files: they hold private keys).
# Reads: $HOST/boot/config/network.cfg, network-extra.cfg, network-rules.cfg (udev rules), docker.cfg;
# lists $HOST/boot/config/wireguard/.
# Checked on: Unraid 7 (network.cfg KEY[n]= and KEY[n,m]= VLAN lines, rc.inet1), 2026-12-23.
. "$COLLECT/lib.sh"
for f in network.cfg network-extra.cfg; do
    [ -r "$HOST/boot/config/$f" ] || continue
    sec "${f%.cfg}"
    inirows "$HOST/boot/config/$f" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
done
# network-rules.cfg is udev rules: NAME="eth0" for the port with ATTR{address}=="..."
if [ -r "$HOST/boot/config/network-rules.cfg" ]; then
    sec network-ports
    tr -d '\r' < "$HOST/boot/config/network-rules.cfg" | awk '
        /^[[:space:]]*#/ { c = $0; sub(/^[[:space:]]*#[[:space:]]*/, "", c); next }
        { a = ""; n = ""
          if (match($0, /ATTR\{address\}=="[^"]*"/)) { a = substr($0, RSTART + 16, RLENGTH - 17) }
          if (match($0, /NAME="[^"]*"/)) { n = substr($0, RSTART + 6, RLENGTH - 7) }
          if (a != "" && n != "") { print "port = " n " | " a; if (c != "") print "port-card = " n " | " c }; c = "" }'
fi
# docker.cfg in full: a rebuild needs the custom networks (DOCKER_CUSTOM_NETWORKS, DOCKER_SUBNET_*, DOCKER_GATEWAY_*,
# DOCKER_RANGE_*), the image file type and where it lives
if [ -r "$HOST/boot/config/docker.cfg" ]; then
    sec docker-settings
    inirows "$HOST/boot/config/docker.cfg" | while IFS="$(printf '\t')" read -r s k v; do kv "$k" "$(value "$k" "$v")"; done
fi
sec wireguard
for w in "$HOST"/boot/config/wireguard/*.conf; do
    [ -e "$w" ] && kv tunnel "$(basename "$w" .conf)"
done
exit 0
