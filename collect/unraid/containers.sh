#!/bin/sh
# containers.sh (Unraid, also plain Docker): each container's settings as Docker saved them, plus Unraid's
# templates. No Docker socket: Docker's own folder, read-only. Setting and label values are printed only when
# they do not look secret (the same rule as the look's things files): a secret-looking name (KEY, TOKEN, PASS ...),
# a login inside an address, or a long code shows as "(value hidden)". The helper reads containers only from here.
# Reads: $HOST/containers/*/config.v2.json and hostconfig.json, $HOST/boot/config/plugins/dockerMan/templates-user/.
# Checked on: Docker 27 (config.v2.json, hostconfig.json fields), Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
for c in "$HOST"/containers/*/config.v2.json; do
    [ -r "$c" ] || continue
    d=${c%/config.v2.json}
    h=$d/hostconfig.json
    [ -r "$h" ] || h=/dev/null
    jq -r --slurpfile hc "$h" --arg id "${d##*/}" '
        def hc: ($hc[0] // {});
        def one: tostring | gsub("[\r\n]"; " ");
        def hidden($k; $v): ($k | ascii_upcase | test("KEY|TOKEN|PASS|SECRET|PWD|AUTH|CREDENTIAL|PRIVATE|COOKIE|SALT|SESSION"))
            or ($v | test("://[^/@ ]+@"))
            or (($v | test("^[A-Za-z0-9+/=_-]{24,}$")) and ($v | test("[0-9]")) and ($v | test("[A-Za-z]")) and ($v | startswith("/") | not));
        def shown($k; $v): if hidden($k; $v) then "(value hidden)" else ($v | one) end;
        "\n[container " + ((.Name // "") | ltrimstr("/")) + "]",
        "id = " + $id,
        "image = " + (.Config.Image // "-"),
        "image-id = " + (.Image // "-"),
        "created = " + ((.Created // "-") | .[0:19]),
        "running = " + (if .State.Running == true then "yes" else "no" end),
        (if (.Config.User // "") != "" then "user = " + .Config.User else empty end),
        (.Config.Env // [] | .[] | (index("=") // length) as $i | .[0:$i] as $k | .[$i+1:] as $v | "variable = " + $k + " = " + shown($k; $v)),
        (.MountPoints // {} | to_entries | .[] | "folder = " + ((.value.Source // "?") | one) + " -> " + .key + (if .value.RW == false then " (read-only)" else "" end)),
        (hc.PortBindings // {} | to_entries | .[] | .key as $k | (.value // [])[] | "port = " + (if (.HostIp // "") != "" then .HostIp + ":" else "" end) + (.HostPort // "-") + " -> " + $k),
        (.Config.ExposedPorts // {} | keys_unsorted | .[] | "exposed = " + .),
        "network = " + (hc.NetworkMode // "-"),
        (.NetworkSettings.Networks // {} | to_entries | .[] | "on-network = " + .key + " | " + (.value.IPAddress // "")),
        "restart = " + (hc.RestartPolicy.Name // "-"),
        (if hc.Privileged == true then "privileged = yes" else empty end),
        (hc.Devices // [] | .[] | "device = " + (.PathOnHost // "-") + " -> " + (.PathInContainer // "-")),
        (hc.CapAdd // [] | .[] | "extra-right = " + .),
        (.Config.Labels // {} | to_entries | .[] | "label = " + .key + " = " + shown(.key; (.value // "") | tostring))
    ' "$c" 2>/dev/null
done
sec templates
for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do
    [ -r "$t" ] && kv template "${t##*/}"
done
exit 0
