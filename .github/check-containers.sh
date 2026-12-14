#!/usr/bin/env bash
# check-containers.sh: every containers/*.conf uses only known keys and allowed values.
set -u
fail=0
keys=" name match publisher category watch health settings skip own-backups own-backups-when live-db encrypt restore key-file port other-folders data check note source checked "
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
  [[ "$f" != */apps/* ]] || grep -q '^check *= *Container running | running$' "$f" || bad "$f" "first check should be: Container running | running"
  [[ $fail -eq 0 ]] && echo "ok   $f"
done
# Two app files must not claim the same match word.
dups=$(sed -n 's/^match *= *//p' containers/apps/*.conf | tr ',' '\n' | sed 's/^ *//; s/ *$//' | sort | uniq -d)
[[ -z "$dups" ]] || bad "containers/apps" "match word used twice: $dups"
exit $fail
