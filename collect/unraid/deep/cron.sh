#!/bin/sh
# deep/cron.sh (Unraid, deep look): cron jobs added by hand outside Unraid's screens. Unraid builds root's crontab
# from the plugins' .cron files (the normal look reads those); anything else in it, or in /etc/cron.d, was added
# another way. Needs the two optional read-only mounts (/etc/cron.d -> /host/cron/cron.d, /var/spool/cron/crontabs ->
# /host/cron/crontabs); without them it says so.
# Reads: $HOST/cron/cron.d/* and $HOST/cron/crontabs/*: schedule and command; a command with anything secret-looking
# keeps only its first word.
# Checked on: Unraid 7 (dcron, crontab rebuilt from /boot/config/plugins/*/*.cron by update_cron), 2026-12-24.
. "$COLLECT/lib.sh"
sec cron-folders
if [ ! -d "$HOST/cron/cron.d" ] && [ ! -d "$HOST/cron/crontabs" ]; then kv mounted no; exit 0; fi
kv mounted yes
# the lines Unraid itself writes from the plugins' .cron files, so only the others are listed
known=$(cat "$HOST"/boot/config/plugins/*/*.cron 2>/dev/null | tr -d '\r' | grep -v '^[[:space:]]*\(#\|$\)')
for f in "$HOST"/cron/cron.d/* "$HOST"/cron/crontabs/*; do
    [ -f "$f" ] && [ -r "$f" ] || continue
    sec "cron-file ${f#"$HOST"/}"
    tr -d '\r' < "$f" | grep -v '^[[:space:]]*\(#\|$\)' | grep -v '^[A-Za-z_]*=' | head -n 100 | while IFS= read -r l; do
        printf '%s\n' "$known" | grep -qxF "$l" && continue
        # the schedule (5 fields, or @daily and the like) stays; the command goes through hideargs
        case $l in @*) n=1 ;; *) n=5 ;; esac
        sched=$(printf '%s\n' "$l" | awk -v n="$n" '{ o = $1; for (i = 2; i <= n; i++) o = o " " $i; print o }')
        cmd=$(printf '%s\n' "$l" | awk -v n="$n" '{ for (i = 1; i <= n; i++) $i = ""; sub(/^ +/, ""); print }')
        kv job "$sched | $(printf '%s\n' "$cmd" | hideargs)"
    done
done
