#!/bin/sh
# containers.sh (Unraid, also plain Docker): each container's settings as Docker saved them, plus Unraid's
# templates. Variable NAMES only, never their values. No Docker socket: Docker's own folder, read-only.
# Reads: $HOST/containers/*/config.v2.json and hostconfig.json, $HOST/boot/config/plugins/dockerMan/templates-user/.
# Checked on: Docker 27 (config.v2.json, hostconfig.json fields), Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
for c in "$HOST"/containers/*/config.v2.json; do
    [ -r "$c" ] || continue
    h=${c%/config.v2.json}/hostconfig.json
    jq -r --slurpfile hc "$h" '
        def hc: ($hc[0] // {});
        "\n[container " + (.Name | ltrimstr("/")) + "]",
        "image = " + (.Config.Image // "-"),
        "image-id = " + ((.Image // "-") | ltrimstr("sha256:") | .[0:12]),
        "created = " + ((.Created // "-") | .[0:19]),
        (.Config.Env // [] | map(split("=")[0]) | sort | .[] | "variable = " + .),
        (.MountPoints // {} | to_entries | sort_by(.key) | .[] | "folder = " + .value.Source + " -> " + .key + (if .value.RW then "" else " (read-only)" end)),
        (hc.PortBindings // {} | to_entries | sort_by(.key) | .[] | .key as $k | .value[]? | "port = " + (.HostPort // "-") + " -> " + $k),
        "network = " + (hc.NetworkMode // "-"),
        "restart = " + (hc.RestartPolicy.Name // "-"),
        (if hc.Privileged then "privileged = yes" else empty end),
        (hc.Devices // [] | .[] | "device = " + .PathOnHost + " -> " + .PathInContainer),
        (hc.CapAdd // [] | .[] | "extra-right = " + .),
        (.Config.Labels // {} | to_entries | map(select(.key | test("^net\\.unraid\\.docker\\.(managed|webui|icon)$"))) | sort_by(.key) | .[] | "label = " + .key + " = " + .value)
    ' "$c" 2>/dev/null
done
sec templates
for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do
    [ -r "$t" ] && kv template "${t##*/}"
done
exit 0
