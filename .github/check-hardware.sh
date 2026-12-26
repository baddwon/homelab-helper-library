#!/bin/bash
# check-hardware.sh: every hardware profile uses known keys, and every section says where its facts come from.
set -u
cd "$(dirname "$0")/.." || exit 2
top=" kind maker model match-vendor match-name board form-factor cpu-sockets cpu-supported memory-slots memory-max memory-type management psu-bays sata-ports sas-ports nics source checked "
variant=" label bays clue-disks-max backplane source "
slot=" label riser riser-option type lanes electrical size cpu shares variant source "
onboard=" label what source "
bad=0
err() { echo "$1: $2"; bad=1; }
for f in hardware/servers/*.conf hardware/boards/*.conf; do
    [[ "$(basename "$f")" =~ ^[a-z0-9-]+\.conf$ ]] || err "$f" "file name must be lower case with dashes"
    sec=top; known=$top; src=0; seen=" "
    done_section() { [[ $src -eq 1 ]] || err "$f" "section $sec has no source"; }
    while IFS= read -r line; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        if [[ "$line" =~ ^\[((variant|slot|onboard)-[a-z0-9-]+)\]$ ]]; then
            done_section; sec=${BASH_REMATCH[1]}; known=${!BASH_REMATCH[2]}; src=0
            [[ "$seen" != *" $sec "* ]] || err "$f" "section $sec is there twice"
            seen+="$sec "; continue
        fi
        [[ "$line" =~ ^([a-z-]+)\ =\ (.+)$ ]] || { err "$f" "not key = value: $line"; continue; }
        k=${BASH_REMATCH[1]}; v=${BASH_REMATCH[2]}
        [[ "$known" == *" $k "* ]] || err "$f" "unknown key in $sec: $k"
        case "$k" in
            source) src=1; [[ "$v" == https://* ]] || err "$f" "source must start with an https link" ;;
            checked) [[ "$v" =~ ^(not\ yet|[0-9]{4}-[0-9]{2}-[0-9]{2}\ .+)$ ]] || err "$f" "checked must be 'not yet' or a date and how" ;;
            cpu-sockets|memory-slots|psu-bays|sata-ports|sas-ports|clue-disks-max) [[ "$v" =~ ^[0-9]+$ ]] || err "$f" "$k must be a number" ;;
            board) [[ -f "hardware/boards/$v.conf" ]] || err "$f" "no board profile $v" ;;
        esac
    done < "$f"
    done_section
    for k in kind maker model match-vendor match-name checked; do grep -q "^$k = " "$f" || err "$f" "missing $k"; done
    [[ "$f" == hardware/servers/* ]] && want=server || want=board
    grep -qx "kind = $want" "$f" || err "$f" "kind must be $want"
    while IFS= read -r v; do [[ "$seen" == *" variant-$v "* ]] || err "$f" "no variant $v"; done < <(sed -n 's/^variant = //p' "$f")
done
dup=$(grep -h '^match-name = ' hardware/*/*.conf | sort | uniq -d)
[[ -z "$dup" ]] || err hardware "two profiles share a name: $dup"
[[ $bad -eq 0 ]] && echo "hardware profiles: $(ls hardware/*/*.conf | wc -l) ok"
exit $bad
