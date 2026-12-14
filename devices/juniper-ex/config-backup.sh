#!/usr/bin/env bash
# config-backup.sh: keep a copy of a Juniper switch's configuration (set format) when it changes.
# Read-only: it only runs "show configuration". Variables (no defaults for where or who):
#   HOST, USER        the switch and the read-only user
#   KEY_FILE          that user's private SSH key
#   KNOWN_HOSTS       the switch's host key, pinned (the first run with an empty file prints how to add it)
#   OUT_DIR           where copies go: config_<date>.set, plus latest.set
#   KEEP              how many dated copies to keep (default 10)
#   DRY_RUN=1         show what would run, change nothing
# Output: one line "ok|fail config-backup <message>". Exit 0 when ok. Running it twice makes no second copy.
set -u
for v in HOST USER KEY_FILE KNOWN_HOSTS OUT_DIR; do
    [[ -n "${!v:-}" ]] || { echo "fail config-backup $v is not set"; exit 2; }
done
KEEP=${KEEP:-10}
[[ "$KEEP" =~ ^[0-9]+$ && $KEEP -ge 1 ]] || { echo "fail config-backup KEEP must be a number, 1 or more"; exit 2; }
ssh_cmd=(ssh -i "$KEY_FILE" -o BatchMode=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$KNOWN_HOSTS"
         -o ConnectTimeout=10 "$USER@$HOST" "show configuration | display set | no-more")

if [[ "${DRY_RUN:-0}" == 1 ]]; then
    echo "ok config-backup dry run: would run: ${ssh_cmd[*]}"
    echo "ok config-backup dry run: would save to $OUT_DIR/config_<date>.set when it differs from latest.set, keeping $KEEP"
    exit 0
fi

mkdir -p "$OUT_DIR" || { echo "fail config-backup cannot make $OUT_DIR"; exit 1; }
tmp=$(mktemp "$OUT_DIR/.incoming.XXXXXX")
trap 'rm -f "$tmp"' EXIT
if ! "${ssh_cmd[@]}" > "$tmp" 2>"$tmp.err"; then
    msg=$(head -c 200 "$tmp.err" | tr '\n' ' '); rm -f "$tmp.err"
    echo "fail config-backup could not read the configuration from $HOST: $msg"; exit 1
fi
rm -f "$tmp.err"
# A real configuration has many "set" lines; anything else is an error page or an empty answer.
if [[ $(grep -c '^set ' "$tmp") -lt 5 ]]; then
    echo "fail config-backup $HOST answered, but not with a configuration"; exit 1
fi
if [[ -f "$OUT_DIR/latest.set" ]] && cmp -s "$tmp" "$OUT_DIR/latest.set"; then
    echo "ok config-backup unchanged since $(date -r "$OUT_DIR/latest.set" '+%Y-%m-%d %H:%M')"; exit 0
fi
name="config_$(date '+%Y-%m-%d_%H%M').set"
cp "$tmp" "$OUT_DIR/$name" && mv "$tmp" "$OUT_DIR/latest.set" || { echo "fail config-backup could not save"; exit 1; }
# Keep the newest KEEP dated copies.
ls -1 "$OUT_DIR"/config_*.set 2>/dev/null | sort -r | tail -n +$((KEEP + 1)) | while read -r old; do rm -f "$old"; done
echo "ok config-backup saved $name ($(grep -c '^set ' "$OUT_DIR/latest.set") lines)"
