#!/usr/bin/env bash
# tautulli-activity.sh: who is watching Plex right now, from Tautulli's own "current activity" (get_activity).
# Read-only: one GET request. Tautulli has NO read-only key: its one API key can change settings and erase history.
# The helper already reads that key from Tautulli's config.ini for its status checks; this asks only for the
# current activity with the same key, sent in a header on standard input (never on a command line, never printed).
# Variables:
#   URL           Tautulli's web address, e.g. http://192.0.2.10:8181 (the helper fills it from the container)
#   KEY_FILE      Tautulli's config.ini (api_key = ...), or a file holding only the key
#   STATE_DIR     where the list for the monitor page goes: activity.txt (the helper gives each check its own folder)
#   DRY_RUN=1     show what would run
# Output: "ok watching <n> streams". The list in STATE_DIR/activity.txt has one line per stream:
#   who | what | player | state | stream (direct play, transcode ...). No addresses are written.
# Exit 1 when Tautulli does not answer, 2 when it cannot run.
set -u
[[ -n "${URL:-}" ]] || { echo "cant watching URL is not set"; exit 2; }
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "cant watching URL must look like http://<address>:<port>"; exit 2; }
URL=${URL%/}
if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok watching dry run: would read the API key from ${KEY_FILE:-KEY_FILE} and GET $URL/api/v2?cmd=get_activity"
    exit 0
fi
for v in KEY_FILE STATE_DIR; do [[ -n "${!v:-}" ]] || { echo "cant watching $v is not set"; exit 2; }; done
for t in jq curl; do command -v "$t" >/dev/null || { echo "cant watching $t is needed"; exit 2; }; done
[[ -r "$KEY_FILE" ]] || { echo "cant watching cannot read KEY_FILE"; exit 2; }
key=$(sed -n 's/^[[:space:]]*api_key[[:space:]]*=[[:space:]]*\([A-Za-z0-9]*\).*/\1/p' "$KEY_FILE" | head -1)
[[ -n "$key" ]] || key=$(head -c 200 "$KEY_FILE" | tr -d ' \r\n')
[[ "$key" =~ ^[A-Za-z0-9]{8,}$ ]] || { echo "cant watching no API key found in KEY_FILE"; exit 2; }
body=$(printf 'url = "%s/api/v2?cmd=get_activity"\nheader = "X-Api-Key: %s"\n' "$URL" "$key" | curl -s --connect-timeout 5 --max-time 15 -w '\n%{http_code}' --config - 2>/dev/null)
unset key
code=${body##*$'\n'}; body=${body%$'\n'*}
case "$code" in
    200) ;;
    401|403) echo "fail watching Tautulli refused the key from its own settings"; exit 1 ;;
    000|"") echo "fail watching Tautulli is not answering"; exit 1 ;;
    *) echo "fail watching Tautulli answered with an error ($code)"; exit 1 ;;
esac
[[ "$(jq -r '.response.result // empty' <<< "$body" 2>/dev/null)" == success ]] || { echo "fail watching Tautulli's answer was not a success"; exit 1; }
mkdir -p "$STATE_DIR" || { echo "cant watching cannot write STATE_DIR"; exit 2; }
tmp="$STATE_DIR/.activity.$$"
{
    echo "# Who is watching, from Tautulli. Written $(date -d "@${NOW:-$(date +%s)}" '+%Y-%m-%d %H:%M'). who | what | player | state | stream"
    jq -r '.response.data.sessions[]? | [(.friendly_name // .user // "someone"), (.full_title // .title // "-"), (.player // .product // "-"), (.state // "-"), (.transcode_decision // "-")] | map(gsub("[|\r\n]"; " ")) | join(" | ")' <<< "$body"
} > "$tmp" && mv -f "$tmp" "$STATE_DIR/activity.txt"
n=$(jq -r '.response.data.stream_count // 0' <<< "$body")
[[ "$n" =~ ^[0-9]+$ ]] || n=0
echo "ok watching $n stream$([[ "$n" == 1 ]] || echo s)"
