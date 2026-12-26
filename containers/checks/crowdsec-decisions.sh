#!/usr/bin/env bash
# needs-key = yes
# (The check runner runs it only once the owner has added a bouncer key; until then it shows "no key added yet", no alert.)
# crowdsec-decisions.sh: which addresses CrowdSec is blocking right now, for the monitor page.
# Read-only: one GET to CrowdSec's local API, /v1/decisions, with a BOUNCER key. A bouncer key can only read
# decisions; it cannot add or remove a ban, and the helper never bans or unbans (do that in CrowdSec itself).
# The owner makes the key with: cscli bouncers add homelab-helper   and pastes it on the setup page, which keeps it
# in the helper's secrets store. The check runner hands it to this script, and only this script, on standard input.
# Variables:
#   URL           CrowdSec's local API, e.g. http://192.0.2.10:8080 (the helper fills it from the container)
#   STATE_DIR     where the list for the monitor page goes: decisions.txt (the helper gives each check its own folder)
#   DRY_RUN=1     show what would run
# Standard input: the bouncer key, one line. Without it: "cant blocked no bouncer key added".
# Output: "ok blocked <n> addresses (<n> by your CrowdSec, <n> from community lists)".
# decisions.txt: "address | for | why | from" for this CrowdSec's own decisions (at most 200, longest left first),
# then "community | <n>" for the community and list blocks (counted, not listed).
# Exit 1 when the local API does not answer or refuses the key, 2 when it cannot run.
set -u
[[ -n "${URL:-}" ]] || { echo "cant blocked URL is not set"; exit 2; }
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "cant blocked URL must look like http://<address>:<port>"; exit 2; }
URL=${URL%/}
if [[ "${DRY_RUN:-0}" == 1 ]]; then echo "ok blocked dry run: would GET $URL/v1/decisions with the bouncer key"; exit 0; fi
for v in STATE_DIR; do [[ -n "${!v:-}" ]] || { echo "cant blocked $v is not set"; exit 2; }; done
key=""
[[ -t 0 ]] || IFS= read -r key || true
[[ -n "$key" ]] || { echo "cant blocked no bouncer key added (setup page, Settings, CrowdSec)"; exit 2; }
[[ "$key" =~ ^[A-Za-z0-9+/=_-]{8,200}$ ]] || { echo "cant blocked the bouncer key does not look right"; exit 2; }
for t in jq curl; do command -v "$t" >/dev/null || { echo "cant blocked $t is needed"; exit 2; }; done
body=$(printf 'url = "%s/v1/decisions"\nheader = "X-Api-Key: %s"\n' "$URL" "$key" | curl -s --connect-timeout 5 --max-time 20 -w '\n%{http_code}' --config - 2>/dev/null)
unset key
code=${body##*$'\n'}; body=${body%$'\n'*}
case "$code" in
    200) ;;
    401|403) echo "fail blocked CrowdSec refused the bouncer key (made again? cscli bouncers list)"; exit 1 ;;
    000|"") echo "fail blocked CrowdSec's local API is not answering"; exit 1 ;;
    *) echo "fail blocked CrowdSec answered with an error ($code)"; exit 1 ;;
esac
[[ -z "$body" || "$body" == null ]] && body='[]'
jq -e 'type == "array"' <<< "$body" >/dev/null 2>&1 || { echo "fail blocked CrowdSec's answer was not a list"; exit 1; }
mkdir -p "$STATE_DIR" || { echo "cant blocked cannot write STATE_DIR"; exit 2; }
own='[.[] | select((.origin // "") | test("^(crowdsec|cscli|appsec)"; "i"))]'
tmp="$STATE_DIR/.decisions.$$"
{
    echo "# What CrowdSec is blocking. Written $(date -d "@${NOW:-$(date +%s)}" '+%Y-%m-%d %H:%M'). address | for | why | from"
    jq -r "$own | sort_by(.duration) | reverse | .[:200][] | [(.value // \"-\"), (.duration // \"-\"), (.scenario // \"-\"), (.origin // \"-\")] | map(tostring | gsub(\"[|\\r\\n]\"; \" \")) | join(\" | \")" <<< "$body"
    echo "community | $(jq -r "length - ($own | length)" <<< "$body")"
} > "$tmp" && mv -f "$tmp" "$STATE_DIR/decisions.txt"
n=$(jq -r 'length' <<< "$body"); o=$(jq -r "$own | length" <<< "$body")
echo "ok blocked $n addresses ($o by your CrowdSec, $((n - o)) from community lists)"
