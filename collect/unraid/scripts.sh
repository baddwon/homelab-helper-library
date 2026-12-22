#!/bin/sh
# scripts.sh (Unraid): scheduled jobs: User Scripts (name and schedule, never the script text) and plugins' cron files.
# Reads: $HOST/boot/config/plugins/user.scripts/scripts/*/name, user.scripts/schedule.json, plugins/*/*.cron.
# Checked on: User Scripts plugin layout as found on Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
U=$HOST/boot/config/plugins/user.scripts
for d in "$U"/scripts/*/; do
    [ -d "$d" ] || continue
    n=${d%/}; n=${n##*/}
    sec "user-script $n"
    kv title "$(first "$d/name")"
    if [ -r "$U/schedule.json" ]; then
        jq -r --arg n "$n" 'to_entries[] | select(.key | test("/" + $n + "/script$")) | .value |
            "schedule = " + (.frequency // "-") + (if (.custom // "") != "" then " (" + .custom + ")" else "" end)' "$U/schedule.json" 2>/dev/null
    fi
done
for c in "$HOST"/boot/config/plugins/*/*.cron; do
    [ -r "$c" ] || continue
    p=${c%/*}; sec "cron ${p##*/}/${c##*/}"
    grep -v '^[[:space:]]*#' "$c" | grep . | awk '{ print "job = " $1 " " $2 " " $3 " " $4 " " $5 " " $6 }' | head -n 20
done
exit 0
