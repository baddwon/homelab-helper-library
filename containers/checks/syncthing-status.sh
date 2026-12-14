#!/usr/bin/env bash
# syncthing-status.sh: are Syncthing's folders in sync with every device they are shared with?
# Read-only: only GET requests to Syncthing's own REST API. It learns what is normal, then only complains about what
# stays abnormal (the rules come from an earlier, field-tested observer):
#  * For every folder and every device it is shared with (and this server itself), it counts how long that pair has
#    been behind, but only while the device is CONNECTED: a switched-off laptop is not behind, it is off.
#  * Each time a pair catches up, that time is added to the pair's log (the last KEEP_SAMPLES). Its normal is the
#    longest 9 in 10 (90th percentile). A pair is a problem when behind longer than FACTOR x normal, and never
#    sooner than FLOOR_HOURS. Until a pair has MIN_SAMPLES catch-ups logged, the limit is START_HOURS.
#  * Offline stretches are learned the same way per device, and only count past max(FACTOR x normal, OFFLINE_DAYS).
#  * Hard failures: file errors that last ERROR_HOURS, no scan for twice the folder's rescan interval plus an hour,
#    Syncthing not answering for DOWN_HOURS.
# Variables:
#   URL           Syncthing's address, e.g. http://192.0.2.10:8384 (the helper fills it from the container)
#   KEY_FILE      Syncthing's config.xml, or a file holding only the API key. Syncthing has no read-only key: this
#                 key could change settings, so the script only ever sends GET requests, with the key in a header file.
#   STATE_DIR     a folder only this check writes to: what it has learned (learned.json). Without it, nothing is
#                 learned and every pair gets START_HOURS.
#   FACTOR (2) FLOOR_HOURS (6) START_HOURS (72) MIN_SAMPLES (5) KEEP_SAMPLES (30) ERROR_HOURS (6) DOWN_HOURS (1)
#   OFFLINE_DAYS (7)
#   DRY_RUN=1     show what would run
# Output: one line per folder, "ok|warn|fail <check> <message>". Exit 1 when any check fails, 2 when it cannot run.
set -u
for v in URL KEY_FILE; do
    [[ -n "${!v:-}" ]] || { echo "fail syncthing $v is not set"; exit 2; }
done
[[ "$URL" =~ ^https?://[A-Za-z0-9.:_-]+(/[A-Za-z0-9._/-]*)?$ ]] || { echo "fail syncthing URL must look like http://<address>:8384"; exit 2; }
URL=${URL%/}
whole() { local v=${!1:-$2}; [[ "$v" =~ ^[0-9]+$ ]] || { echo "fail syncthing $1 must be a whole number"; exit 2; }; printf '%s' "$v"; }
FACTOR=$(whole FACTOR 2) || exit 2; FLOOR=$(( $(whole FLOOR_HOURS 6) * 3600 )); START=$(( $(whole START_HOURS 72) * 3600 ))
MIN_SAMPLES=$(whole MIN_SAMPLES 5) || exit 2; KEEP=$(whole KEEP_SAMPLES 30) || exit 2
ERROR_AFTER=$(( $(whole ERROR_HOURS 6) * 3600 )); DOWN_AFTER=$(( $(whole DOWN_HOURS 1) * 3600 ))
OFFLINE_FLOOR=$(( $(whole OFFLINE_DAYS 7) * 86400 ))

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok syncthing dry run: would read the API key from $KEY_FILE"
    echo "ok syncthing dry run: would GET $URL/rest/system/status, /rest/config, /rest/stats/folder, /rest/system/connections"
    echo "ok syncthing dry run: would GET /rest/db/status and /rest/db/completion for each folder and device"
    echo "ok syncthing dry run: would keep what it learns in ${STATE_DIR:-nowhere (STATE_DIR not set)}"
    exit 0
fi
for t in jq curl date awk; do command -v "$t" >/dev/null || { echo "fail syncthing $t is needed"; exit 2; }; done
[[ -r "$KEY_FILE" ]] || { echo "fail syncthing cannot read KEY_FILE"; exit 2; }
key=$(sed -n 's:.*<apikey>\([^<]*\)</apikey>.*:\1:p' "$KEY_FILE" | head -1)
[[ -n "$key" ]] || key=$(head -c 200 "$KEY_FILE" | tr -d ' \r\n')
[[ "$key" =~ ^[A-Za-z0-9_-]{8,}$ ]] || { echo "fail syncthing no API key found in KEY_FILE"; exit 2; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
umask 077
printf 'X-API-Key: %s\n' "$key" > "$TMP/hdr"; unset key
api() { curl -s --fail --connect-timeout 3 --max-time 15 -H @"$TMP/hdr" "$URL/rest/$1"; }
NOW=${NOW:-$(date +%s)}
LEARN=""
if [[ -n "${STATE_DIR:-}" ]]; then
    mkdir -p "$STATE_DIR" || { echo "fail syncthing cannot write STATE_DIR"; exit 2; }
    LEARN="$STATE_DIR/learned.json"
fi
if [[ -n "$LEARN" && -f "$LEARN" ]] && jq -e '.version == 1' "$LEARN" >/dev/null 2>&1; then cp "$LEARN" "$TMP/s"
else echo '{"version":1,"pairs":{},"errors":{}}' > "$TMP/s"; fi
PREV=$(jq -r '.last_run // 0' "$TMP/s"); DT=0
[[ "$PREV" =~ ^[0-9]+$ ]] && (( PREV > 0 && NOW > PREV )) && DT=$(( NOW - PREV ))
js() { jq "$@" "$TMP/s" > "$TMP/n" && mv "$TMP/n" "$TMP/s"; }
save() { js --argjson now "$NOW" '.last_run = $now'; [[ -n "$LEARN" ]] && cp "$TMP/s" "$LEARN"; }
human() { awk -v s="$1" 'BEGIN{s=int(s); if (s>=86400) printf "%dd %dh", s/86400, (s%86400)/3600; else if (s>=3600) printf "%dh %dm", s/3600, (s%3600)/60; else printf "%dm", s/60}'; }
slug() { printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9' '-' | tr -s '-' | sed 's/^-//; s/-$//' | cut -c1-40; }
limit_for() { # limit_for <samples-json> <floor> <start>: the learned allowance, in seconds
    jq -rn --argjson s "$1" --argjson f "$FACTOR" --argjson floor "$2" --argjson start "$3" --argjson min "$MIN_SAMPLES" '
        if ($s|length) < $min then $start
        else ($s|sort) as $x | ($x[((($x|length)*0.9)|ceil)-1]) as $p90 | ([($p90*$f|floor), $floor]|max) end'
}
# pair <key> <caught-up true|false|unknown> <connected true|false|unknown>: update it; sets PAIR_AGE/LIMIT/N, OFF_AGE/LIMIT
pair() {
    js --arg k "$1" --arg c "$2" --arg conn "${3:-true}" --argjson now "$NOW" --argjson dt "$DT" --argjson keep "$KEEP" '
        .pairs[$k] //= {behind:false, online_behind:0, samples:[]} |
        if $c == "true" then
            (if .pairs[$k].behind then .pairs[$k].samples = ((.pairs[$k].samples + [.pairs[$k].online_behind]) | .[-$keep:]) else . end)
            | .pairs[$k].behind = false | .pairs[$k].online_behind = 0
        elif $c == "false" then .pairs[$k].behind = true | (if $conn == "true" then .pairs[$k].online_behind += $dt else . end)
        else . end
        | if $conn == "true" then
            (if .pairs[$k].off_since then .pairs[$k].off_samples = (((.pairs[$k].off_samples // []) + [$now - .pairs[$k].off_since]) | .[-$keep:]) else . end)
            | .pairs[$k].off_since = null
          elif $conn == "false" then .pairs[$k].off_since //= $now
          else . end'
    PAIR_N=$(jq -r --arg k "$1" '.pairs[$k].samples|length' "$TMP/s")
    PAIR_AGE=$(jq -r --arg k "$1" 'if .pairs[$k].behind then .pairs[$k].online_behind else 0 end' "$TMP/s")
    PAIR_LIMIT=$(limit_for "$(jq -c --arg k "$1" '.pairs[$k].samples' "$TMP/s")" "$FLOOR" "$START")
    OFF_AGE=$(jq -r --arg k "$1" --argjson now "$NOW" 'if .pairs[$k].off_since then $now - .pairs[$k].off_since else 0 end' "$TMP/s")
    OFF_LIMIT=$(limit_for "$(jq -c --arg k "$1" '.pairs[$k].off_samples // []' "$TMP/s")" "$OFFLINE_FLOOR" "$OFFLINE_FLOOR")
}

# ---- Syncthing itself
if ! { api system/status > "$TMP/system" && api config > "$TMP/config" && api stats/folder > "$TMP/stats" \
       && api system/connections > "$TMP/connections"; }; then
    js --argjson now "$NOW" '.down_since //= $now'
    down=$(( NOW - $(jq -r '.down_since' "$TMP/s") )); save
    if (( down > DOWN_AFTER )); then echo "fail syncthing-api Syncthing has not answered for $(human "$down")"; exit 1; fi
    echo "warn syncthing-api Syncthing not answering right now ($(human "$down")); folders not checked this time"; exit 0
fi
js 'del(.down_since)'
SELF=$(jq -r .myID "$TMP/system")
bad=0

while IFS= read -r F; do
    ID=$(jq -r .id <<<"$F"); [[ -n "$ID" && "$ID" != null ]] || continue
    LABEL=$(jq -r '.label // .id' <<<"$F"); [[ -n "$LABEL" ]] || LABEL=$ID
    C="syncthing-folder-$(slug "$LABEL")"
    INTERVAL=$(jq -r '.rescanIntervalS // 0' <<<"$F"); ENC=$(jq -nr --arg v "$ID" '$v|@uri')
    if [[ "$(jq -r '.paused // false' <<<"$F")" == true ]]; then echo "ok $C $LABEL is paused on purpose; not checked"; continue; fi
    problems=(); notes=()
    if api "db/status?folder=$ENC" > "$TMP/status"; then
        STATUS=$(jq -r '.state // "unknown"' "$TMP/status")
        NEED=$(jq '.needTotalItems // ((.needFiles//0)+(.needDirectories//0)+(.needDeletes//0)+(.needSymlinks//0))' "$TMP/status")
        ERRS=$(jq '.pullErrors // 0' "$TMP/status")
        if (( NEED == 0 && ERRS == 0 )) && [[ "$STATUS" != error ]]; then c=true; else c=false; fi
        pair "$ID|local" "$c"
        if (( PAIR_AGE > PAIR_LIMIT )); then problems+=("this server not caught up for $(human "$PAIR_AGE") (normal up to $(human "$PAIR_LIMIT"))")
        elif (( PAIR_AGE > 0 )); then notes+=("this server catching up ($(human "$PAIR_AGE"))"); fi
        if (( ERRS > 0 )) || [[ "$STATUS" == error ]]; then
            js --arg id "$ID" --argjson now "$NOW" '.errors[$id] //= $now'
            e=$(( NOW - $(jq -r --arg id "$ID" '.errors[$id]' "$TMP/s") ))
            if (( e > ERROR_AFTER )); then problems+=("$ERRS file error(s) for $(human "$e")")
            else notes+=("$ERRS file error(s) for $(human "$e"), alerts after $(human "$ERROR_AFTER")"); fi
        else js --arg id "$ID" 'del(.errors[$id])'; fi
    else
        STATUS=unknown; pair "$ID|local" unknown; notes+=("folder status not available this time")
    fi
    while IFS= read -r DEV; do
        [[ -z "$DEV" || "$DEV" == "$SELF" ]] && continue
        DNAME=$(jq -r --arg id "$DEV" '[.devices[]|select(.deviceID==$id)|.name][0] // $id' "$TMP/config")
        CONN=$(jq -r --arg id "$DEV" '.connections[$id].connected // false' "$TMP/connections")
        if api "db/completion?folder=$ENC&device=$(jq -nr --arg v "$DEV" '$v|@uri')" > "$TMP/completion"; then
            P=$(jq '(.needItems//0)+(.needDeletes//0)' "$TMP/completion"); V=$(jq -r '.remoteState // "unknown"' "$TMP/completion")
            PCT=$(jq -r '(.completion // 100) | floor' "$TMP/completion")
            if [[ "$CONN" == true && "$V" == valid ]] && (( P == 0 )); then c=true; else c=false; fi
        elif [[ "$CONN" == true ]]; then c=unknown; PCT=""; else c=false; PCT=""; fi
        pair "$ID|$DEV" "$c" "$CONN"
        if (( OFF_AGE > OFF_LIMIT )); then
            problems+=("$DNAME offline for $(human "$OFF_AGE") (normal up to $(human "$OFF_LIMIT"))")
        elif (( PAIR_AGE > PAIR_LIMIT )); then
            problems+=("$DNAME connected but not caught up for $(human "$PAIR_AGE") of online time (normal up to $(human "$PAIR_LIMIT"), from $PAIR_N catch-ups)")
        elif [[ "$CONN" != true ]]; then notes+=("$DNAME offline ($(human "$OFF_AGE"))")
        elif [[ "$c" == false ]]; then notes+=("$DNAME catching up${PCT:+ at $PCT%} ($(human "$PAIR_AGE"))"); fi
    done < <(jq -r '.devices[]?.deviceID' <<<"$F")
    LS=$(jq -r --arg id "$ID" '.[$id].lastScan // ""' "$TMP/stats"); ST=0
    [[ -n "$LS" && "$LS" != 0001-* ]] && ST=$(date -d "$LS" +%s 2>/dev/null || echo 0)
    if (( INTERVAL > 0 && ST > 0 && NOW - ST > 2*INTERVAL + 3600 )) && [[ "$STATUS" != scanning && "$STATUS" != scan-waiting ]]; then
        problems+=("no scan for $(human $((NOW - ST))) (rescan every $(human "$INTERVAL"))")
    fi
    LF=$(jq -r --arg id "$ID" '.[$id].lastFile.at // ""' "$TMP/stats"); LT=0
    [[ -n "$LF" && "$LF" != 0001-* ]] && LT=$(date -d "$LF" +%s 2>/dev/null || echo 0)
    last=""; (( LT > 0 && NOW >= LT )) && last="; last change $(human $((NOW - LT))) ago"
    if (( ${#problems[@]} )); then
        echo "fail $C $LABEL: $(IFS=';'; echo "${problems[*]}")$last"; bad=1
    else
        r="in sync"; (( ${#notes[@]} )) && r="within normal: $(IFS=','; echo "${notes[*]}")"
        echo "ok $C $LABEL $r$last"
    fi
done < <(jq -c '.folders[]? | select(.id != "")' "$TMP/config")
save
exit $bad
