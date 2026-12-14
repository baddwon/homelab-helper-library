#!/usr/bin/env bash
# syncthing-status.sh: are Syncthing's folders and the other devices in sync, and how long since each last changed.
# Read-only: only GET requests to Syncthing's own REST API.
# Variables:
#   URL             Syncthing's address, e.g. http://192.0.2.10:8384 (the helper fills it from the container)
#   KEY_FILE        Syncthing's config.xml (or a file holding only the API key). Syncthing has no read-only key:
#                   this key could change settings, so the script only ever sends GET requests with it.
#   STUCK_MINUTES   a folder busy syncing, or a device behind while this side is idle, for longer than this = warn (60)
#   AWAY_MINUTES    another device not seen for longer than this = fail (30)
#   DRY_RUN=1       show what would run
# Output: one line per folder and per device, "ok|warn|fail <check> <message>". Exit 1 when any check fails.
set -u
for v in URL KEY_FILE; do
    [[ -n "${!v:-}" ]] || { echo "fail syncthing $v is not set"; exit 2; }
done
STUCK_MINUTES=${STUCK_MINUTES:-60}; AWAY_MINUTES=${AWAY_MINUTES:-30}
[[ "$STUCK_MINUTES" =~ ^[0-9]+$ && "$AWAY_MINUTES" =~ ^[0-9]+$ ]] || { echo "fail syncthing STUCK_MINUTES and AWAY_MINUTES are whole minutes"; exit 2; }
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "fail syncthing URL must look like http://<address>:8384"; exit 2; }
URL=${URL%/}

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok syncthing dry run: would read the API key from $KEY_FILE"
    echo "ok syncthing dry run: would GET $URL/rest/config/folders, /rest/config/devices, /rest/system/connections"
    echo "ok syncthing dry run: would GET /rest/db/status and /rest/db/completion for each folder, /rest/stats/folder and /rest/stats/device"
    exit 0
fi
command -v jq >/dev/null || { echo "fail syncthing jq is needed"; exit 2; }
[[ -r "$KEY_FILE" ]] || { echo "fail syncthing cannot read KEY_FILE"; exit 2; }
key=$(sed -n 's:.*<apikey>\([^<]*\)</apikey>.*:\1:p' "$KEY_FILE" | head -1)
[[ -n "$key" ]] || key=$(head -c 200 "$KEY_FILE" | tr -d ' \r\n')
[[ "$key" =~ ^[A-Za-z0-9_-]{8,}$ ]] || { echo "fail syncthing no API key found in KEY_FILE"; exit 2; }
hdr=$(mktemp); trap 'rm -f "$hdr"' EXIT
printf 'X-API-Key: %s\n' "$key" > "$hdr"   # the key goes in a header file, never on a command line
get() { curl -s --max-time 15 -H @"$hdr" "$URL$1"; }

now=$(date +%s)
age() { # minutes since an RFC 3339 time (Syncthing's), or "" when unknown
    local t; [[ -z "$1" || "$1" == 0001-* ]] && return
    t=$(date -d "$1" +%s 2>/dev/null) || return
    echo $(( (now - t) / 60 ))
}
words() { # minutes -> "5 min" / "3 h" / "2 days"
    local m=$1
    if (( m < 120 )); then echo "$m min"; elif (( m < 2880 )); then echo "$((m / 60)) h"; else echo "$((m / 1440)) days"; fi
}
slug() { printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9' '-' | tr -s '-' | sed 's/^-//; s/-$//' | cut -c1-40; }

folders=$(get /rest/config/folders)
jq -e 'type == "array"' <<<"$folders" >/dev/null 2>&1 || { echo "fail syncthing-api no answer from $URL with that key"; exit 1; }
devices=$(get /rest/config/devices); conns=$(get /rest/system/connections)
fstats=$(get /rest/stats/folder); dstats=$(get /rest/stats/device)
myid=$(get /rest/system/status | jq -r '.myID // ""')
bad=0

# Other devices: connected, and when last seen.
while IFS=$'\t' read -r id name paused; do
    [[ "$id" == "$myid" ]] && continue
    c="syncthing-device-$(slug "$name")"
    if [[ "$paused" == true ]]; then echo "ok $c $name is paused on purpose"; continue; fi
    if [[ "$(jq -r --arg d "$id" '.connections[$d].connected // false' <<<"$conns")" == true ]]; then
        echo "ok $c $name is connected"
    else
        m=$(age "$(jq -r --arg d "$id" '.[$d].lastSeen // ""' <<<"$dstats")")
        if [[ -z "$m" ]]; then echo "fail $c $name has never connected"; bad=1
        elif (( m > AWAY_MINUTES )); then echo "fail $c $name not connected, last seen $(words "$m") ago"; bad=1
        else echo "warn $c $name not connected right now (last seen $(words "$m") ago)"; fi
    fi
done < <(jq -r '.[] | [.deviceID, (.name // .deviceID[0:7]), (.paused // false)] | @tsv' <<<"$devices")

# Folders: state, errors, how long since the last change, and how far behind each other device is.
while IFS=$'\t' read -r id label paused; do
    c="syncthing-folder-$(slug "$label")"
    if [[ "$paused" == true ]]; then echo "ok $c $label is paused on purpose"; continue; fi
    st=$(get "/rest/db/status?folder=$(jq -rn --arg v "$id" '$v|@uri')")
    state=$(jq -r '.state // "unknown"' <<<"$st"); errs=$(jq -r '((.errors // 0) + (.pullErrors // 0))' <<<"$st")
    need=$(jq -r '.needBytes // 0' <<<"$st"); since=$(age "$(jq -r '.stateChanged // ""' <<<"$st")")
    last=$(age "$(jq -r --arg f "$id" '.[$f].lastFile.at // ""' <<<"$fstats")")
    lastw=${last:+, last change $(words "$last") ago}
    behind=""
    while IFS= read -r d; do
        [[ "$d" == "$myid" || -z "$d" ]] && continue
        [[ "$(jq -r --arg d "$d" '.connections[$d].connected // false' <<<"$conns")" == true ]] || continue
        pct=$(get "/rest/db/completion?folder=$(jq -rn --arg v "$id" '$v|@uri')&device=$d" | jq -r '(.completion // 100) | floor')
        dn=$(jq -r --arg d "$d" '.[] | select(.deviceID == $d) | (.name // .deviceID[0:7])' <<<"$devices")
        [[ "$pct" =~ ^[0-9]+$ ]] && (( pct < 100 )) && behind="${behind:+$behind, }$dn at $pct%"
    done < <(jq -r --arg f "$id" '.[] | select(.id == $f) | .devices[]?.deviceID' <<<"$folders")
    if [[ "$state" == error || "$errs" != 0 ]]; then
        echo "fail $c $label: $errs file errors (state $state)$lastw"; bad=1
    elif [[ "$state" == syncing* && -n "$since" ]] && (( since > STUCK_MINUTES )); then
        echo "warn $c $label has been syncing for $(words "$since"), $(( need / 1048576 )) MB still to get$lastw"
    elif [[ -n "$behind" && "$state" == idle && -n "$since" ]] && (( since > STUCK_MINUTES )); then
        echo "warn $c $label: other side behind for over $(words "$since"): $behind$lastw"
    else
        echo "ok $c $label is $state${behind:+, catching up: $behind}$lastw"
    fi
done < <(jq -r '.[] | [.id, (.label // .id), (.paused // false)] | @tsv' <<<"$folders")
exit $bad
