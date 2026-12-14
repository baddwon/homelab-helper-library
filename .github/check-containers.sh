#!/usr/bin/env bash
# check-containers.sh: every containers/*.conf uses only known keys and allowed values.
set -u
fail=0
keys=" name match publisher category watch health settings skip own-backups own-backups-when live-db encrypt restore key-file port other-folders data check key-power note source checked "
bad() { echo "FAIL $1: $2"; fail=1; }
for f in containers/generic.conf containers/apps/*.conf containers/publishers/*.conf; do
  get() { sed -n "s/^$1 *= *//p" "$f" | head -1; }
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    [[ "$line" =~ ^([a-z-]+)\ *=\ *(.*)$ ]] || { bad "$f" "not key = value: $line"; continue; }
    [[ "$keys" == *" ${BASH_REMATCH[1]} "* ]] || bad "$f" "unknown key ${BASH_REMATCH[1]}"
    [[ -n "${BASH_REMATCH[2]}" ]] || bad "$f" "empty value for ${BASH_REMATCH[1]}"
  done < "$f"
  [[ -n "$(get name)" ]] || bad "$f" "missing name"
  c=$(get category); w=$(get watch); e=$(get encrypt); p=$(get port)
  case "$f" in
    */apps/*)
      for k in match category watch restore source checked; do [[ -n "$(get $k)" ]] || bad "$f" "missing $k"; done ;;
    */publishers/*)
      for k in publisher source checked; do [[ -n "$(get $k)" ]] || bad "$f" "missing $k"; done ;;
  esac
  [[ -z "$c" || " keep-all settings-only rebuild-only skip " == *" $c "* ]] || bad "$f" "category $c"
  [[ -z "$w" || " off up service " == *" $w "* ]] || bad "$f" "watch $w"
  [[ "$w" != service || -n "$(get health)" ]] || bad "$f" "watch = service needs health"
  [[ -z "$e" || "$e" == always ]] || bad "$f" "encrypt must be always or left out"
  [[ -z "$p" || "$p" =~ ^[0-9]{1,5}$ ]] || bad "$f" "port $p"
  s=$(get source); [[ -z "$s" || "$s" == https://* ]] || bad "$f" "source must be https"
  d=$(get checked); [[ -z "$d" || "$d" =~ ^20[0-9]{2}-[01][0-9]-[0-3][0-9]$ ]] || bad "$f" "checked must be a date"
  [[ "$(get settings)" == "" || "$(get settings)" == /* ]] || bad "$f" "settings must start with /"
  # Checks: "<label> | <how>"; how = running | http <path> | api <path> key=<file>:<field> | script <file>.
  while IFS= read -r c; do
    [[ "$c" =~ ^[^|]+\ \|\ (running|http\ /[^ ]*( port=[0-9]+)?|api\ /[^ ]*( port=[0-9]+)?\ key=[^ :]+:[A-Za-z_]+|script\ [a-z0-9._/-]+\.sh)$ ]] || bad "$f" "check not understood: $c"
  done < <(sed -n 's/^check *= *//p' "$f")
  while IFS= read -r sc; do [[ -f "containers/checks/$sc" ]] || bad "$f" "check script containers/checks/$sc is missing"; done < <(sed -n 's/^check *= *[^|]*| *script *//p' "$f")
  [[ -z "$(sed -n 's/^check *=.* key=.*/x/p' "$f")" || -n "$(get key-power)" ]] || bad "$f" "API checks need key-power: what the key could do, in plain words"
  [[ "$f" != */apps/* ]] || grep -q '^check *= *Container running | running$' "$f" || bad "$f" "first check should be: Container running | running"
  [[ $fail -eq 0 ]] && echo "ok   $f"
done
# Check scripts: same rules as device scripts (read-only, variables only, DRY_RUN, one result per line).
for s in containers/checks/*.sh; do
  [[ -f "$s" ]] || continue
  bash -n "$s" || bad "$s" "does not parse"
  grep -q DRY_RUN "$s" || bad "$s" "has no DRY_RUN mode"
  grep -nE 'curl[^#]*(-X *(POST|PUT|PATCH|DELETE)|--data|-d )' "$s" && bad "$s" "looks like it changes something (only GET requests)"
  out=$(env -i PATH="$PATH" DRY_RUN=1 URL=http://192.0.2.10:8384 KEY_FILE=/tmp/none bash "$s" 2>&1); rc=$?
  [[ $rc -eq 0 ]] || bad "$s" "dry run exited $rc: $out"
  grep -qvE '^(ok|warn|fail) [a-z0-9-]+ ' <<<"$out" && bad "$s" "output lines must be 'ok|warn|fail <check> <message>': $out"
  out=$(env -i PATH="$PATH" bash "$s" 2>&1); rc=$?
  [[ $rc -eq 2 ]] || bad "$s" "with no variables it should stop with exit 2 (got $rc)"
  [[ $fail -eq 0 ]] && echo "ok   $s"
done
# Syncthing against a made-up Syncthing: the right lines, twice the same.
if command -v python3 >/dev/null && command -v jq >/dev/null; then
  t=$(mktemp -d); echo '<configuration><gui><apikey>testkey123</apikey></gui></configuration>' > "$t/config.xml"
  python3 .github/fake-syncthing.py 18777 & fpid=$!; sleep 1
  run() { env -i PATH="$PATH" URL=http://127.0.0.1:18777 KEY_FILE="$t/config.xml" bash containers/checks/syncthing-status.sh 2>&1; }
  out=$(run); rc=$?
  for want in "ok syncthing-device-server-b " "fail syncthing-device-old-laptop " "ok syncthing-folder-backups " \
              "fail syncthing-folder-photos Photos: 3 file errors" "warn syncthing-folder-docs Docs: other side behind"; do
    grep -qF "$want" <<<"$out" || bad syncthing-status.sh "missing '$want' in: $out"
  done
  [[ $rc -eq 1 ]] || bad syncthing-status.sh "exit should be 1 when a check fails (got $rc)"
  out=$(env -i PATH="$PATH" URL=http://127.0.0.1:18777 KEY_FILE=/dev/null bash containers/checks/syncthing-status.sh 2>&1); rc=$?
  [[ $rc -eq 2 ]] || bad syncthing-status.sh "no key should stop with exit 2 (got $rc: $out)"
  kill $fpid; rm -rf "$t"
  [[ $fail -eq 0 ]] && echo "ok   syncthing-status.sh against a made-up Syncthing"
fi

# Two app files must not claim the same match word.
dups=$(sed -n 's/^match *= *//p' containers/apps/*.conf | tr ',' '\n' | sed 's/^ *//; s/ *$//' | sort | uniq -d)
[[ -z "$dups" ]] || bad "containers/apps" "match word used twice: $dups"
exit $fail
