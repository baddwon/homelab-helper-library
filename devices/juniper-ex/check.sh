#!/usr/bin/env bash
# check.sh: read-only health of a Juniper switch: chassis alarms, a recent reboot, and chosen interfaces up.
# Variables: HOST, USER, KEY_FILE, KNOWN_HOSTS (as in config-backup.sh); INTERFACES (optional, space or
# comma separated, e.g. "xe-0/2/0, ge-0/0/1"); DRY_RUN=1 shows what would run.
# Output: one line per check, "ok|warn|fail <check> <message>". Exit 1 when any check fails.
set -u
for v in HOST USER KEY_FILE KNOWN_HOSTS; do
    [[ -n "${!v:-}" ]] || { echo "fail switch $v is not set"; exit 2; }
done
ifs=$(printf '%s' "${INTERFACES:-}" | tr ',' ' ')
for i in $ifs; do
    [[ "$i" =~ ^[a-z]{2,4}-[0-9]+/[0-9]+/[0-9]+(\.[0-9]+)?$|^(ae|irb|vlan|me|em)[0-9.]*$ ]] || { echo "fail switch interface name not understood: $i"; exit 2; }
done
run() { ssh -i "$KEY_FILE" -o BatchMode=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$KNOWN_HOSTS" \
            -o ConnectTimeout=10 "$USER@$HOST" "$1 | no-more"; }

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok switch dry run: would run on $HOST: show chassis alarms; show system uptime"
    for i in $ifs; do echo "ok switch dry run: would run on $HOST: show interfaces terse $i"; done
    exit 0
fi

bad=0
if ! out=$(run "show chassis alarms" 2>&1); then
    echo "fail switch-reach cannot log in to $HOST: $(printf '%s' "$out" | head -c 150 | tr '\n' ' ')"; exit 1
fi
if grep -qi 'No alarms currently active' <<<"$out"; then echo "ok switch-alarms no alarms"
else
    n=$(grep -ciE 'major|minor' <<<"$out")
    if grep -qi major <<<"$out"; then echo "fail switch-alarms $n alarm(s): $(grep -iE 'major|minor' <<<"$out" | head -2 | tr -s ' ' | tr '\n' ';')"; bad=1
    else echo "warn switch-alarms $n minor alarm(s): $(grep -i minor <<<"$out" | head -2 | tr -s ' ' | tr '\n' ';')"; fi
fi

# Junos: "System booted: 2026-11-01 10:00:00 UTC (6w0d 02:13 ago)" or "(00:12:30 ago)".
ago=$(run "show system uptime" 2>/dev/null | grep -m1 -i 'System booted' | sed -n 's/.*(\(.*\) ago).*/\1/p')
if [[ -z "$ago" ]]; then echo "warn switch-uptime could not read the uptime"
elif [[ "$ago" =~ [wd] ]]; then echo "ok switch-uptime up $ago"
elif [[ "$ago" =~ ^0*([0-9]*): ]] && (( ${BASH_REMATCH[1]:-0} < 1 )); then echo "warn switch-uptime rebooted $ago ago"
else echo "ok switch-uptime up $ago"; fi

for i in $ifs; do
    line=$(run "show interfaces terse $i" 2>/dev/null | awk -v i="$i" '$1 == i {print $2, $3; exit}')
    case "$line" in
        "up up") echo "ok switch-if-$i up" ;;
        "") echo "fail switch-if-$i not found on $HOST"; bad=1 ;;
        *) echo "fail switch-if-$i is ${line/ / (admin), link }"; bad=1 ;;
    esac
done
exit $bad
