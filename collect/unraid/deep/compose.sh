#!/bin/sh
# deep/compose.sh (Unraid, deep look): Docker Compose files outside Unraid's own screens: each project's folder,
# its services and their images. Containers a stopped stack would make are found this way.
# Reads: docker-compose*.yml / compose*.yml in $HOST/appdata (5 levels down) and, only when the owner ticked
# "array shares" (DEEP_SHARES=yes, it can wake sleeping disks), the top 3 levels of $HOST/shares. Only the
# services: block's names and image: lines are read; environment values never are.
# Checked on: Compose file format (https://docs.docker.com/reference/compose-file/), 2026-12-24.
. "$COLLECT/lib.sh"
show() { # show <file> <host folder it stands for> <mount>
    rel=${1#"$3"}
    sec "compose $2$rel"
    d=${1%/*}; kv project "${d##*/}"
    tr -d '\r' < "$1" | awk '
        /^services:/ { s = 1; next }
        /^[^ #]/ { s = 0 }
        s && /^  [A-Za-z0-9_.-]+:[ ]*$/ { n = $1; sub(/:$/, "", n); print "service = " n }
        s && /^    image:/ { v = $0; sub(/^    image:[ ]*/, "", v); gsub(/["\047]/, "", v); print "image = " v }
        s && /^    container_name:/ { v = $0; sub(/^    container_name:[ ]*/, "", v); gsub(/["\047]/, "", v); print "container-name = " v }' | head -n 100
}
find "$HOST/appdata" -maxdepth 5 -type f \( -name 'docker-compose*.y*ml' -o -name 'compose*.y*ml' \) 2>/dev/null | sort | head -n 200 |
    while IFS= read -r f; do show "$f" /mnt/user/appdata "$HOST/appdata"; done
if [ "${DEEP_SHARES:-no}" = yes ]; then
    find "$HOST/shares" -maxdepth 3 -path "$HOST/shares/appdata" -prune -o -type f \( -name 'docker-compose*.y*ml' -o -name 'compose*.y*ml' \) -print 2>/dev/null |
        sort | head -n 200 | while IFS= read -r f; do show "$f" /mnt/user "$HOST/shares"; done
fi
