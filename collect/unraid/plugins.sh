#!/bin/sh
# plugins.sh (Unraid): installed plugins and their versions, and which add-on packages are on the flash drive.
# Reads: $HOST/boot/config/plugins/*.plg (the header only), lists $HOST/boot/extra/.
# Checked on: Unraid 7 (plugin files: https://docs.unraid.net/), 2026-12-22.
. "$COLLECT/lib.sh"
for p in "$HOST"/boot/config/plugins/*.plg; do
    [ -r "$p" ] || continue
    n=${p##*/}; sec "plugin ${n%.plg}"
    head -n 40 "$p" | awk '
        /<!ENTITY +version / { v = $0; sub(/.*<!ENTITY +version +"/, "", v); sub(/".*/, "", v); print "version = " v }
        /<!ENTITY +author / { v = $0; sub(/.*<!ENTITY +author +"/, "", v); sub(/".*/, "", v); print "author = " v }
        /<!ENTITY +pluginURL / { v = $0; sub(/.*<!ENTITY +pluginURL +"/, "", v); sub(/".*/, "", v); print "from = " v }' | head -n 3
done
sec extra-packages
for x in "$HOST"/boot/extra/*; do
    [ -e "$x" ] && kv package "${x##*/}"
done
exit 0
