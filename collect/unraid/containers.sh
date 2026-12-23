#!/bin/sh
# containers.sh (Unraid, also plain Docker): each container's settings as Docker saved them, plus Unraid's
# templates. No Docker socket: Docker's own folder, read-only. Setting and label values are printed only when
# they do not look secret (the same rule as the look's things files): a secret-looking name (KEY, TOKEN, PASS ...),
# a login inside an address, or a long code shows as "(value hidden)". The helper reads containers only from here.
# Reads: $HOST/containers/*/config.v2.json and hostconfig.json, $HOST/images/overlay2/repositories.json (which
# published image each one runs, to pin it), $HOST/boot/config/plugins/dockerMan/templates-user/*.xml.
# Checked on: Docker 27 (config.v2.json, hostconfig.json fields), Unraid 7, 2026-12-22.
. "$COLLECT/lib.sh"
# every container's id and name, so a container riding another's network can be written by name
names=$(for c in "$HOST"/containers/*/config.v2.json; do
    [ -r "$c" ] || continue; d=${c%/config.v2.json}
    printf '%s\t%s\n' "${d##*/}" "$(jq -r '.Name // ""' "$c" 2>/dev/null | sed 's#^/##')"
done | jq -R -s 'split("\n") | map(select(length > 0) | split("\t") | {(.[0]): (.[1] // "")}) | add // {}')
[ -n "$names" ] || names='{}'
R=/dev/null
for r in "$HOST"/images/*/repositories.json; do [ -r "$r" ] && R=$r && break; done
for c in "$HOST"/containers/*/config.v2.json; do
    [ -r "$c" ] || continue
    d=${c%/config.v2.json}
    h=$d/hostconfig.json
    [ -r "$h" ] || h=/dev/null
    # the image's own settings, so the ones the image already sets are not listed as the owner's
    img=$(jq -r '.Image // ""' "$c" 2>/dev/null | sed 's/^sha256://')
    ic=/dev/null
    for i in "$HOST"/images/*/imagedb/content/sha256/"$img"; do [ -n "$img" ] && [ -r "$i" ] && ic=$i && break; done
    jq -r --slurpfile hc "$h" --slurpfile rp "$R" --slurpfile ic "$ic" --arg sre "$SECRET_RE" --arg plain "$PLAIN_RE" --argjson names "$names" --arg id "${d##*/}" '
        def hc: ($hc[0] // {});
        def idef: (($ic[0].config.Env // []) | map({key: ., value: true}) | from_entries);
        def icfg: ($ic[0].config // {});
        def digests($img): [($rp[0].Repositories // {}) | .[] | to_entries[] | select(.value == $img and (.key | contains("@sha256:"))) | .key] | unique;
        def one: tostring | gsub("[\r\n]"; " ");
        def secretname: ascii_upcase | gsub($plain; " ") | test($sre);
        def longcode: [splits("[^A-Za-z0-9+/=_-]+") | select(length >= 24 and test("[0-9]") and test("[A-Za-z]") and (startswith("/") | not))] | length > 0;
        def hidden($k; $v): ($k | secretname)
            or ($v | test("://[^/@ ]+@"))
            or (($v | test("^[A-Za-z0-9+/=_-]{24,}$")) and ($v | test("[0-9]")) and ($v | test("[A-Za-z]")) and ($v | startswith("/") | not));
        def shown($k; $v): if hidden($k; $v) then "(value hidden)" else ($v | one) end;
        # a command line keeps only its first word when anything in it looks secret (lib.sh hideargs, the same rule)
        def hideargs: (map(tostring) | join(" ") | one) as $l
            | if ($l | secretname) or ($l | test("://[^/@ ]+@|(^| )-u +[^ ]+:|(^| )-p[^ -]|/bot[0-9]+:")) or ($l | longcode)
              then (($l | split(" ") | .[0]) | if test("://") then "(address hidden)" elif test("=") then sub("=.*"; "=") else . end) + " (arguments hidden)" else $l end;
        "\n[container " + ((.Name // "") | ltrimstr("/")) + "]",
        "id = " + $id,
        "image = " + (.Config.Image // "-"),
        "image-id = " + (.Image // "-"),
        (digests(.Image // "") | .[] | "image-digest = " + .),
        "created = " + ((.Created // "-") | .[0:19]),
        "running = " + (if .State.Running == true then "yes" else "no" end),
        (if (.Config.User // "") != "" and .Config.User != (icfg.User // "") then "user = " + .Config.User else empty end),
        idef as $d | (.Config.Env // [] | map(select($d[.] | not)) | .[] | (index("=") // length) as $i | .[0:$i] as $k | .[$i+1:] as $v | "variable = " + $k + " = " + shown($k; $v)),
        idef as $d | ([.Config.Env // [] | .[] | select($d[.])] | length) as $n | (if $n > 0 then "image-default-settings = " + ($n | tostring) + " (set by the image, left out)" else empty end),
        (.MountPoints // {} | to_entries | .[] | "folder = " + ((.value.Source // "?") | one) + " -> " + .key + (if .value.RW == false then " (read-only)" else "" end)),
        (.MountPoints // {} | to_entries | .[] | select((.value.Type // "bind") != "bind" or (.value.Propagation // "") != "" and (.value.Propagation // "") != "rprivate") | "folder-kind = " + .key + " | " + (.value.Type // "bind") + (if (.value.Name // "") != "" then " " + .value.Name else "" end) + (if (.value.Propagation // "") != "" then " " + .value.Propagation else "" end)),
        (hc.PortBindings // {} | to_entries | .[] | .key as $k | (.value // [])[] | "port = " + (if (.HostIp // "") != "" then .HostIp + ":" else "" end) + (.HostPort // "-") + " -> " + $k),
        (.Config.ExposedPorts // {} | keys_unsorted | .[] | "exposed = " + .),
        # riding the network of another container: its name, since the id changes on every re-create
        "network = " + ((hc.NetworkMode // "-") | if startswith("container:") then (ltrimstr("container:")) as $i | "container:" + ([$names | to_entries[] | select(.key | startswith($i)) | .value][0] // $i) else . end),
        (.NetworkSettings.Networks // {} | to_entries | .[] | "on-network = " + .key),
        (.NetworkSettings.Networks // {} | to_entries | .[] | select((.value.IPAddress // "") != "") | "live-address = " + .key + " | " + .value.IPAddress),
        (.NetworkSettings.Networks // {} | to_entries | .[] | select((.value.IPAMConfig.IPv4Address // "") != "") | "fixed-address = " + .key + " | " + .value.IPAMConfig.IPv4Address),
        (.NetworkSettings.Networks // {} | to_entries | .[] | .key as $n | (.value.Aliases // [])[] | select(test("^[0-9a-f]{12}$") | not) | "network-alias = " + $n + " | " + .),
        (.NetworkSettings.Networks // {} | to_entries | .[] | select((.value.Gateway // "") != "") | "network-gateway = " + .key + " | " + .value.Gateway + "/" + (.value.IPPrefixLen // 0 | tostring)),
        (if (.Config.MacAddress // "") != "" then "fixed-mac = " + .Config.MacAddress else empty end),
        (if (.Config.Hostname // "") != "" and (.Config.Hostname != (icfg.Hostname // "")) and ((.Config.Hostname | test("^[0-9a-f]{12}$")) | not) then "hostname = " + .Config.Hostname else empty end),
        (if (.Config.Entrypoint // null) != null and .Config.Entrypoint != (icfg.Entrypoint // null) then "entrypoint = " + ([.Config.Entrypoint[]? | tostring] | hideargs) else empty end),
        (if (.Config.Cmd // null) != null and .Config.Cmd != (icfg.Cmd // null) then "command = " + ([.Config.Cmd[]? | tostring] | hideargs) else empty end),
        (if (.Config.WorkingDir // "") != "" and .Config.WorkingDir != (icfg.WorkingDir // "") then "working-folder = " + .Config.WorkingDir else empty end),
        (if (.Config.StopTimeout // 0) > 0 then "stop-wait-seconds = " + (.Config.StopTimeout | tostring) else empty end),
        (if .Config.Healthcheck != null and (.Config.Healthcheck.Test // []) != [] and .Config.Healthcheck.Test != (icfg.Healthcheck.Test // null) then "health-test = " + ([.Config.Healthcheck.Test[] | tostring] | .[1:] | hideargs) else empty end),
        (if (hc.CpusetCpus // "") != "" then "cpu-pinning = " + hc.CpusetCpus else empty end),
        (if (hc.Memory // 0) > 0 then "memory-limit = " + ((hc.Memory / 1048576 | floor) | tostring) + " MiB" else empty end),
        (if (hc.ShmSize // 0) > 67108864 then "shared-memory = " + ((hc.ShmSize / 1048576 | floor) | tostring) + " MiB" else empty end),
        (if (hc.Runtime // "runc") != "runc" then "runtime = " + hc.Runtime else empty end),
        (hc.DeviceRequests // [] | .[] | "gpu = " + (.Driver // "-") + " " + ((.DeviceIDs // ["all"]) | join(",")) + " " + ((.Capabilities // [[]])[0] | join(","))),
        (hc.ExtraHosts // [] | .[] | "extra-host = " + .),
        (hc.Dns // [] | .[] | "dns = " + .),
        (hc.Sysctls // {} | to_entries | .[] | "sysctl = " + .key + " = " + (.value | tostring)),
        (hc.Tmpfs // {} | to_entries | .[] | "tmpfs = " + .key + (if .value != "" then " (" + .value + ")" else "" end)),
        (hc.Ulimits // [] | .[] | "ulimit = " + .Name + " " + (.Soft | tostring) + ":" + (.Hard | tostring)),
        (hc.SecurityOpt // [] | .[] | "security-option = " + .),
        (hc.GroupAdd // [] | .[] | "extra-group = " + .),
        (if (hc.LogConfig.Type // "json-file") != "json-file" or ((hc.LogConfig.Config // {}) | length) > 0 then "logging = " + (hc.LogConfig.Type // "json-file") + " " + ((hc.LogConfig.Config // {}) | to_entries | map(.key + "=" + .value) | join(" ")) else empty end),
        "restart = " + (hc.RestartPolicy.Name // "-") + (if (hc.RestartPolicy.MaximumRetryCount // 0) > 0 then " (" + (hc.RestartPolicy.MaximumRetryCount | tostring) + " tries)" else "" end),
        (hc.CapDrop // [] | .[] | "removed-right = " + .),
        (if hc.ReadonlyRootfs == true then "read-only-root = yes" else empty end),
        (if (hc.PidMode // "") != "" then "process-space = " + hc.PidMode else empty end),
        (if (hc.IpcMode // "") != "" and hc.IpcMode != "private" and hc.IpcMode != "shareable" then "shared-memory-space = " + hc.IpcMode else empty end),
        (if hc.Init == true then "init = yes" else empty end),
        (if (hc.PidsLimit // 0) > 0 then "process-limit = " + (hc.PidsLimit | tostring) else empty end),
        (hc.DeviceCgroupRules // [] | .[] | "device-rule = " + .),
        (if hc.Privileged == true then "privileged = yes" else empty end),
        (hc.Devices // [] | .[] | "device = " + (.PathOnHost // "-") + " -> " + (.PathInContainer // "-")),
        (hc.CapAdd // [] | .[] | "extra-right = " + .),
        (.Config.Labels // {} | to_entries | map(select(.value != ((icfg.Labels // {})[.key] // null))) | .[] | "label = " + .key + " = " + shown(.key; (.value // "") | tostring))
    ' "$c" 2>/dev/null
done
sec templates
for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do
    [ -r "$t" ] && kv template "${t##*/}"
done
# Each Unraid template: how Unraid re-creates the container. A Config entry's value is printed only when it is not
# masked (Mask="true" is Unraid's own "this is a password") and does not look secret.
for t in "$HOST"/boot/config/plugins/dockerMan/templates-user/*.xml; do
    [ -r "$t" ] || continue
    sec "template ${t##*/}"
    tr '\n\r' '  ' < "$t" | sed 's/</\n</g' | awk -v re="$SECRET_RE" -v plain="$PLAIN_RE" '
        function hargs(x,   u) { u = toupper(x); gsub(plain, " ", u)
            if (u ~ re || x ~ /:\/\/[^\/@ ]+@/ || x ~ /(^| )-u +[^ ]+:/ || x ~ /(^| )-p[^ -]/ || x ~ /\/bot[0-9]+:/ || longc(x)) { sub(/^[ \t]+/, "", x); sub(/[ \t].*/, "", x); if (x ~ /:\/\//) x = "(address hidden)"; else if (x ~ /=/) sub(/=.*/, "=", x); return x " (arguments hidden)" }
            return x }
        # docker run options (ExtraParams): a secret-named option or -e NAME=value keeps its name with the value
        # hidden; if anything else still looks secret, only the first word is kept
        function dargs(x,   n, w, i, o, h, k, p, rest) { n = split(x, w, " "); o = ""; h = 0; rest = ""
            for (i = 1; i <= n; i++) { y = w[i]
                if (h) { y = "(value hidden)"; h = 0 }
                else if (y ~ /^-*[A-Za-z0-9_.-]+=/) { k = y; sub(/=.*/, "", k); p = toupper(k); sub(/^-*/, "", p); gsub(plain, " ", p)
                    if (p ~ re) y = k "=(value hidden)"; else rest = rest " " y }
                else if (y ~ /^--?[A-Za-z0-9_.-]+$/) { p = toupper(y); sub(/^-*/, "", p); gsub(plain, " ", p); if (p ~ re && i < n) h = 1; else rest = rest " " y }
                else rest = rest " " y
                o = o (i > 1 ? " " : "") y }
            if (hargs(rest) != rest) return hargs(x)
            return o }
        function longc(x,   n, w, i) { n = split(x, w, /[^A-Za-z0-9+\/=_-]+/)
            for (i = 1; i <= n; i++) if (length(w[i]) >= 24 && w[i] ~ /[0-9]/ && w[i] ~ /[A-Za-z]/ && w[i] !~ /^\//) return 1
            return 0 }
        function attr(a,   r) { r = ""; if (match($0, " " a "=\"[^\"]*")) { r = substr($0, RSTART + length(a) + 3, RLENGTH - length(a) - 3) } return r }
        function text(   v) { v = $0; sub(/^<[^>]*>/, "", v); sub(/[ \t]+$/, "", v); return v }
        function secret(k, v) { k = toupper(k)
            if (k != "") { gsub(plain, " ", k); if (k ~ re) return 1 }
            if (v ~ /:\/\/[^\/@ ]+@/) return 1
            if (length(v) >= 24 && v ~ /^[A-Za-z0-9+\/=_-]+$/ && v ~ /[0-9]/ && v ~ /[A-Za-z]/ && v !~ /^\//) return 1
            return 0 }
        /^<Name>/ && !n { print "name = " text(); n = 1 }
        /^<Repository>/ { print "repository = " text() }
        /^<Network>/ { print "network = " text() }
        /^<MyIP>/ && text() != "" { print "fixed-address = " text() }
        /^<WebUI>/ && text() != "" { print "web-page = " text() }
        /^<ExtraParams>/ && text() != "" { print "extra-parameters = " dargs(text()) }
        /^<PostArgs>/ && text() != "" { print "post-arguments = " hargs(text()) }
        /^<CPUset>/ && text() != "" { print "cpu-pinning = " text() }
        /^<MyMAC>/ && text() != "" { print "fixed-mac = " text() }
        /^<Icon>/ && text() != "" { print "icon = " text() }
        /^<TemplateURL>/ && text() != "" { print "template-from = " text() }
        /^<Shell>/ && text() != "" { print "shell = " text() }
        /^<TailscaleEnabled>/ && text() == "true" { print "tailscale = yes" }
        /^<TailscaleHostname>/ && text() != "" { print "tailscale-name = " text() }
        /^<Privileged>/ && text() == "true" { print "privileged = yes" }
        /^<Config / { k = attr("Target"); v = text(); ty = attr("Type"); m = attr("Mask")
            if (m == "true" || secret(k, v) || secret(attr("Name"), v)) v = "(value hidden)"
            print "setting = " tolower(ty) " | " k " = " v (attr("Mode") != "" ? " | " attr("Mode") : "") }'
done
exit 0
