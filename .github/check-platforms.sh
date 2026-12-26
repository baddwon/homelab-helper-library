#!/bin/bash
# check-platforms.sh: every platform profile (platform/*.conf) uses known keys and readable values.
set -u
cd "$(dirname "$0")/.." || exit 2
known="name order recognise fact folder same-place appdata-guess data-folders share-depth shares-root template templates-saved scripts addons addon-word notify-agents vms gateway system-keep system-skip remote-folders collect deep stock history-skip backup-default install source checked"
bad=0
err() { echo "platform/$1: $2"; bad=1; }
for f in platform/*.conf; do
    b=$(basename "$f")
    while IFS= read -r line; do
        [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
        k=$(printf '%s' "$line" | sed -n 's/^\([a-z-]*\) *=.*/\1/p')
        [[ -n "$k" ]] || { err "$b" "not key = value: $line"; continue; }
        [[ " $known " == *" $k "* ]] || err "$b" "unknown key: $k"
        v=$(printf '%s' "$line" | sed 's/^[a-z-]* *= *//')
        case "$k" in
            order|share-depth) [[ "$v" =~ ^[0-9]+$ ]] || err "$b" "$k must be a number" ;;
            fact) [[ "$v" =~ ^[a-z]+\ *\|\ *(ini|file)\ /[^\ ]+ ]] || err "$b" "fact must be '<label> | ini|file /path [key]': $v" ;;
            folder|system-keep) [[ "$v" =~ ^/[^\ ]*\ *\|\ *.+ ]] || err "$b" "$k must be '/path | what it is': $v" ;;
            scripts) [[ "$v" =~ ^(user-scripts|cron-system|cron-user|systemd-timers)\ /[^\ ]+$ ]] || err "$b" "scripts reader unknown: $v" ;;
            template) [[ "$v" == compose-label || "$v" == /* ]] || err "$b" "template must be a path or compose-label" ;;
            same-place) [[ "$v" == *" -> "* ]] || err "$b" "same-place must be '<regex> -> <replacement>'" ;;
            gateway) [[ "$v" =~ ^(ini|file)\ / ]] || err "$b" "gateway must be '<reader> /file [key]'" ;;
            collect|deep) for c in $v; do [[ -f "collect/$c.sh" ]] || err "$b" "collect names a script that is not there: collect/$c.sh"; done ;;
            stock) [[ -d "${v#/}" ]] || err "$b" "stock must be a folder in the library: $v" ;;
            history-skip) [[ "$v" =~ ^[a-z-]+:[a-z0-9_.*-]+(\ [a-z-]+:[a-z0-9_.*-]+)*$ ]] || err "$b" "history-skip must be 'area:key ...': $v" ;;
            source) [[ "$v" == https://* ]] || err "$b" "source must be an https link" ;;
            checked) [[ "$v" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || err "$b" "checked must be a date" ;;
        esac
    done < "$f"
    for k in name order recognise source checked; do grep -q "^$k *=" "$f" || err "$b" "missing $k"; done
done
[[ $bad -eq 0 ]] && echo "platform profiles: $(ls platform/*.conf | wc -l) ok"
exit $bad
