#!/usr/bin/env bash
# qbittorrent-status.sh: is qBittorrent really connected? Uses its own status (the bar at the bottom of its web
# page): not "disconnected", and, when DHT is on, it has DHT nodes, which it only finds while it can really reach
# the internet. This catches a dead VPN tunnel that apps talking to its web page cannot see.
# Read-only: GET requests only. Needs qBittorrent's "Bypass authentication for clients on localhost" or for the
# helper's address (Options, Web UI); no password is used or stored.
# Variables:
#   URL           qBittorrent's web address, e.g. http://192.0.2.10:8080 (the helper fills it from the container)
#   DRY_RUN=1     show what would run
# Output: "ok|fail status <message>". Firewalled (no incoming connections) is shown but is not a problem.
# Exit 1 when it is not connected, 2 when it cannot run.
set -u
[[ -n "${URL:-}" ]] || { echo "fail status URL is not set"; exit 2; }
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "fail status URL must look like http://<address>:<port>"; exit 2; }
URL=${URL%/}
if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok status dry run: would GET $URL/api/v2/transfer/info and $URL/api/v2/app/preferences"
    exit 0
fi
for t in jq curl; do command -v "$t" >/dev/null || { echo "fail status $t is needed"; exit 2; }; done
body=$(curl -s --connect-timeout 5 --max-time 10 -w '\n%{http_code}' "$URL/api/v2/transfer/info" 2>/dev/null)
code=${body##*$'\n'}; body=${body%$'\n'*}
case "$code" in
    200) ;;
    401|403) echo "fail status its status could not be read: turn on Options, Web UI, Bypass authentication for clients on localhost (or for this helper's address)"; exit 1 ;;
    000|"") echo "fail status qBittorrent is not answering"; exit 1 ;;
    *) echo "fail status qBittorrent answered with an error ($code)"; exit 1 ;;
esac
st=$(jq -r '.connection_status // empty' <<< "$body" 2>/dev/null)
[[ -n "$st" ]] || { echo "fail status the answer had no connection status"; exit 1; }
dht=$(jq -r '.dht_nodes // 0' <<< "$body")
dhton=$(curl -s --connect-timeout 5 --max-time 10 "$URL/api/v2/app/preferences" 2>/dev/null | jq -r 'if .dht == false then "off" else "on" end' 2>/dev/null)
[[ "$dhton" == off ]] || dhton=on
if [[ "$st" == disconnected ]]; then echo "fail status qBittorrent says it is disconnected (no network)"; exit 1; fi
if [[ "$dhton" == on && ! "$dht" =~ ^[1-9][0-9]*$ ]]; then echo "fail status qBittorrent has no DHT nodes, so it cannot reach the internet (dead VPN tunnel?)"; exit 1; fi
echo "ok status $st$( [[ "$dhton" == on ]] && echo ", $dht DHT nodes")"
