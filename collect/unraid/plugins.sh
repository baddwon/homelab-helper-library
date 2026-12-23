#!/bin/sh
# plugins.sh (Unraid): installed plugins and their versions, and which add-on packages are on the flash drive.
# Reads: $HOST/boot/config/plugins/*.plg (the header only), each plugin's own settings files
# ($HOST/boot/config/plugins/<name>/*.cfg, values hidden when they look secret), lists $HOST/boot/extra/, the
# notification agents (names only: they hold tokens) and Compose Manager's projects (names and file names).
# Checked on: Unraid 7 (plugin files: https://docs.unraid.net/), 2026-12-22.
. "$COLLECT/lib.sh"
for p in "$HOST"/boot/config/plugins/*.plg; do
    [ -r "$p" ] || continue
    n=${p##*/}; sec "plugin ${n%.plg}"
    # the header's <!ENTITY name "value"> lines; pluginURL often refers to others (&gitURL;/&name;.plg)
    head -n 60 "$p" | tr -d '\r' | awk '
        /<!ENTITY +[A-Za-z0-9_]+ +"/ { k = $0; sub(/.*<!ENTITY +/, "", k); v = k; sub(/ .*/, "", k); sub(/^[^"]*"/, "", v); sub(/".*/, "", v); e[k] = v; order[++n] = k }
        END {
            u = e["pluginURL"]
            for (r = 0; r < 5 && u ~ /&[A-Za-z0-9_]+;/; r++)
                for (k in e) { t = "&" k ";"; while ((i = index(u, t)) > 0) u = substr(u, 1, i - 1) e[k] substr(u, i + length(t)) }
            if (e["version"] != "") print "version = " e["version"]
            if (e["author"] != "") print "author = " e["author"]
            if (u != "") print "from = " u }'
done
# each plugin's own settings (Unraid's built-in dynamix folders are compared with stock in stock-diff)
for f in "$HOST"/boot/config/plugins/*/*.cfg; do
    [ -r "$f" ] || continue
    p=${f%/*}; p=${p##*/}
    case $p in dynamix|dynamix.*|dockerMan) continue ;; esac
    sec "plugin-settings $p/${f##*/}"
    inirows "$f" | while IFS="$(printf '\t')" read -r s k v; do
        [ "$s" = "-" ] && n=$k || n="$s.$k"
        kv "$n" "$(value "$k" "$v")"
    done | head -n 200
done
# settings some plugins keep as JSON (for example Appdata Backup's destination and schedule): top-level values only
for f in "$HOST"/boot/config/plugins/*/*.json; do
    [ -r "$f" ] || continue
    p=${f%/*}; p=${p##*/}
    case $p in dynamix|dynamix.*|dockerMan|user.scripts) continue ;; esac
    sec "plugin-settings $p/${f##*/}"
    jq -r --arg sre "$SECRET_RE" 'if type == "object" then to_entries[] | select(.value | type != "object" and type != "array")
        | .key + " = " + (if (.key | ascii_upcase | test($sre)) then "(value hidden)" else (.value | tostring | gsub("[\r\n]"; " ")) end) else empty end' "$f" 2>/dev/null | head -n 100
done
sec notification-agents
for a in "$HOST"/boot/config/plugins/dynamix/notifications/agents/*.sh; do
    [ -e "$a" ] && kv agent "$(basename "$a" .sh)"
done
for d in "$HOST"/boot/config/plugins/compose.manager/projects/*/; do
    [ -d "$d" ] || continue
    n=${d%/}; n=${n##*/}
    sec "compose-project $n"
    kv title "$(first "$d/name")"
    for y in "$d"docker-compose.yml "$d"compose.yml "$d"docker-compose.override.yml "$d".env; do [ -e "$y" ] && kv file "${y##*/}"; done
    [ -r "$d/indirect" ] && kv kept-in "$(first "$d/indirect")"
done
sec extra-packages
for x in "$HOST"/boot/extra/*; do
    [ -e "$x" ] && kv package "${x##*/}"
done
exit 0
