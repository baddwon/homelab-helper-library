#!/usr/bin/env bash
# check.sh: read-only health of a UniFi OS gateway (UDM family): WAN up, every UniFi device online, VPN up.
# Variables:
#   HOST            the gateway's address
#   USER            a local, read-only (View Only) account
#   PASSWORD_FILE   a file holding only that account's password
#   SITE            the UniFi site name (default: default)
#   CA_FILE         optional: the gateway's certificate, to check it; without it the self-signed cert is not checked
#   CHECK_VPN       yes = also report the VPN section of the gateway's health
#   DRY_RUN=1       show what would run
# Output: one line per check, "ok|warn|fail <check> <message>". Exit 1 when any check fails.
# The password is sent only to HOST, over HTTPS, in a request body (never on a command line or in a log).
set -u
for v in HOST USER PASSWORD_FILE; do
    [[ -n "${!v:-}" ]] || { echo "fail udm $v is not set"; exit 2; }
done
SITE=${SITE:-default}
[[ "$SITE" =~ ^[A-Za-z0-9_-]{1,32}$ ]] || { echo "fail udm SITE must be a plain name"; exit 2; }
command -v jq >/dev/null || { echo "fail udm jq is needed"; exit 2; }
base="https://$HOST"
if [[ -n "${CA_FILE:-}" ]]; then tls=(--cacert "$CA_FILE"); else tls=(--insecure); fi

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok udm dry run: would log in to $base/api/auth/login as $USER (password from $PASSWORD_FILE)"
    echo "ok udm dry run: would read $base/proxy/network/api/s/$SITE/stat/health and .../stat/device, then log out"
    exit 0
fi

[[ -r "$PASSWORD_FILE" ]] || { echo "fail udm cannot read PASSWORD_FILE"; exit 2; }
jar=$(mktemp); body=$(mktemp)
trap 'curl -s "${tls[@]}" -b "$jar" -X POST "$base/api/auth/logout" -o /dev/null --max-time 5; rm -f "$jar" "$body"' EXIT
jq -n --arg u "$USER" --rawfile p "$PASSWORD_FILE" '{username: $u, password: ($p | rtrimstr("\n"))}' > "$body"
code=$(curl -s "${tls[@]}" --max-time 15 -c "$jar" -H 'Content-Type: application/json' --data-binary @"$body" \
       -o /dev/null -w '%{http_code}' "$base/api/auth/login")
: > "$body"
[[ "$code" == 200 ]] || { echo "fail udm-reach cannot log in to $HOST (HTTP $code)"; exit 1; }

get() { curl -s "${tls[@]}" --max-time 15 -b "$jar" "$base/proxy/network/api/s/$SITE/$1"; }
bad=0
health=$(get stat/health)
wan=$(jq -r '.data[]? | select(.subsystem == "wan") | .status' <<<"$health" 2>/dev/null)
case "$wan" in
    ok) echo "ok udm-wan internet is up" ;;
    "") echo "warn udm-wan could not read the WAN status" ;;
    *) echo "fail udm-wan WAN status is $wan"; bad=1 ;;
esac
if [[ "${CHECK_VPN:-no}" == yes ]]; then
    vpn=$(jq -r '.data[]? | select(.subsystem == "vpn") | .status' <<<"$health" 2>/dev/null)
    case "$vpn" in
        ok) echo "ok udm-vpn VPN reports ok" ;;
        ""|unknown) echo "warn udm-vpn the gateway reports no VPN status" ;;
        *) echo "fail udm-vpn VPN status is $vpn"; bad=1 ;;
    esac
fi
devs=$(get stat/device)
total=$(jq '[.data[]?] | length' <<<"$devs" 2>/dev/null)
off=$(jq -r '[.data[]? | select(.state != 1) | (.name // .mac)] | join(", ")' <<<"$devs" 2>/dev/null)
if [[ -z "$total" || "$total" == 0 ]]; then echo "warn udm-devices could not read the device list"
elif [[ -n "$off" ]]; then echo "fail udm-devices offline: $off"; bad=1
else echo "ok udm-devices all $total UniFi devices online"; fi
exit $bad
