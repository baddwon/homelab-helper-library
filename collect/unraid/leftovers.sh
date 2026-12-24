#!/bin/sh
# leftovers.sh (Unraid): what is set up but not running, or left behind, so "did we find everything?" can be
# answered: Unraid templates with no container, containers with no template, downloaded images no container uses,
# appdata folders no container maps, plugin folders with no plugin, and extra packages on the flash drive.
# Reads: $HOST/boot/config/plugins/dockerMan/templates-user/*.xml (the <Name> line), $HOST/containers/*/config.v2.json
# (name, image, folders), $HOST/images/*/repositories.json (image names), the names of $HOST/appdata/*,
# $HOST/boot/config/plugins/* and $HOST/boot/extra/*. Names only; no file contents beyond those.
# Checked on: Unraid 7 dockerMan template layout and Docker's container folder format, 2026-12-24.
. "$COLLECT/lib.sh"
# every container: name <TAB> image id <TAB> its host folders, one line each
ctrs=$(for c in "$HOST"/containers/*/config.v2.json; do
    [ -r "$c" ] && jq -r '[((.Name // "") | ltrimstr("/")), (.Image // ""), ([.MountPoints // {} | .[] | .Source // empty] | join("\u001f"))] | @tsv' "$c" 2>/dev/null
done)
names=$(printf '%s\n' "$ctrs" | cut -f1 | grep . | sort -u)
sec counts
kv docker-folders "$(printf '%s\n' "$names" | grep -c .)"
n=0; for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do [ -r "$t" ] && n=$((n + 1)); done
kv templates "$n"
# templates with no container, by the name inside the template (Unraid names the file my-<name>.xml, but the name
# can be changed afterwards)
tnames=""
sec templates-without-container
for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do
    [ -r "$t" ] || continue
    tn=$(tr -d '\r' < "$t" | grep -o '<Name>[^<]*</Name>' | head -n 1 | sed 's:</*Name>::g')
    [ -n "$tn" ] || continue
    tnames=$(printf '%s\n%s' "$tnames" "$tn")
    printf '%s\n' "$names" | grep -qxF "$tn" || kv template "$tn | ${t##*/}"
done
sec containers-without-template
printf '%s\n' "$names" | while IFS= read -r cn; do
    [ -n "$cn" ] || continue
    printf '%s\n' "$tnames" | grep -qxF "$cn" || kv container "$cn"
done
# downloaded images no container uses (a stopped or removed stack, or an old version)
sec unused-images
for r in "$HOST"/images/*/repositories.json; do
    [ -r "$r" ] || continue
    used=$(printf '%s\n' "$ctrs" | cut -f2 | grep . | sort -u | tr '\n' ' ')
    jq -r --arg used "$used" '($used | split(" ")) as $u | [.Repositories // {} | .[] | to_entries[] | select(.key | contains("@sha256:") | not)
        | select(.value as $v | $u | index($v) | not) | .key] | unique | .[]' "$r" 2>/dev/null | head -n 200 | while IFS= read -r i; do kv image "$i"; done
    break
done
# appdata folders no container maps (by the folder's name under appdata, on any pool)
sec appdata-unused
used=$(printf '%s\n' "$ctrs" | cut -f3 | tr '\037' '\n' | sed -n 's:^/mnt/[^/]*/appdata/\([^/]*\).*:\1:p' | sort -u)
for d in "$HOST"/appdata/*/; do
    [ -d "$d" ] || continue
    b=${d%/}; b=${b##*/}
    printf '%s\n' "$used" | grep -qxF "$b" || kv folder "$b"
done
# plugin folders with no plugin file: a removed plugin's settings, or one installed by hand. Unraid's own folders
# are left out.
sec plugin-leftovers
for d in "$HOST"/boot/config/plugins/*/; do
    [ -d "$d" ] || continue
    b=${d%/}; b=${b##*/}
    case $b in dockerMan|dynamix|dynamix.*|Unraid.net|unRAIDServer) continue ;; esac
    [ -e "$HOST/boot/config/plugins/$b.plg" ] || kv folder "$b"
done
sec extra-packages
for p in "$HOST"/boot/extra/*; do [ -f "$p" ] && kv package "${p##*/}"; done
exit 0
