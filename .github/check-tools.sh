#!/usr/bin/env bash
# check-tools.sh: every tools/*.conf uses known keys and a reads-kind the helper understands.
set -u
fail=0
keys=" name kind match plugin max-age script-words reads reads-kind covers ask watch note source checked never-read names-from way-in "
kinds=" syncthing-xml backrest-json borgmatic-yaml duplicacy-json appdata-backup-json script ask none "
bad() { echo "FAIL $1: $2"; fail=1; }
for f in tools/*.conf; do
  get() { sed -n "s/^$1 *= *//p" "$f" | head -1; }
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    [[ "$line" =~ ^([a-z-]+)\ *=\ *(.+)$ ]] || { bad "$f" "not key = value: $line"; continue; }
    [[ "$keys" == *" ${BASH_REMATCH[1]} "* ]] || bad "$f" "unknown key ${BASH_REMATCH[1]}"
  done < "$f"
  for k in name kind reads-kind watch source checked; do [[ -n "$(get $k)" ]] || bad "$f" "missing $k"; done
  [[ " sync backup copy update monitor notify proxy tunnel vpn ddns " == *" $(get kind) "* ]] || bad "$f" "unknown kind $(get kind)"
  case "$(get kind)" in
    sync|backup|copy) [[ "$(get reads-kind)" != none ]] || bad "$f" "a backup or sync tool needs a reads-kind" ;;
    *) [[ "$(get reads-kind)" == none ]] || bad "$f" "detection-only kinds use reads-kind none" ;;
  esac
  [[ "$(get kind)" != proxy && "$(get kind)" != tunnel ]] || [[ -n "$(get names-from)" ]] || bad "$f" "proxy and tunnel need names-from"
  [[ -z "$(get way-in)" || "$(get way-in)" == yes ]] || bad "$f" "way-in is yes or left out"
  [[ "$kinds" == *" $(get reads-kind) "* ]] || bad "$f" "unknown reads-kind $(get reads-kind)"
  [[ "$(get reads-kind)" != ask || -n "$(get ask)" ]] || bad "$f" "reads-kind ask needs an ask question"
  [[ -n "$(get match)$(get plugin)$(get script-words)" ]] || bad "$f" "needs match, plugin or script-words"
done
[[ $fail -eq 0 ]] && echo "ok   tools ($(ls tools/*.conf | wc -l) files)"
exit $fail
