#!/usr/bin/env bash
# check-devices.sh: every device profile and script follows devices/README.md.
set -u
fail=0
bad() { echo "FAIL $1: $2"; fail=1; }
keys=" name kind match access how-to vars example script reads read-only keep encrypt restore note source checked "
for dir in devices/*/; do
  p="$dir/profile.conf"
  [[ -f "$p" ]] || { bad "$dir" "no profile.conf"; continue; }
  get() { sed -n "s/^$1 *= *//p" "$p"; }
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    [[ "$line" =~ ^([a-z-]+)\ *=\ *(.+)$ ]] || { bad "$p" "not key = value: $line"; continue; }
    [[ "$keys" == *" ${BASH_REMATCH[1]} "* ]] || bad "$p" "unknown key ${BASH_REMATCH[1]}"
  done < "$p"
  for k in name kind access vars example source checked; do [[ -n "$(get $k | head -1)" ]] || bad "$p" "missing $k"; done
  [[ " ssh-key account token none " == *" $(get access) "* ]] || bad "$p" "access must be ssh-key, account, token or none"
  ro=$(get read-only | head -1); [[ -z "$ro" || "$ro" =~ ^(enforced|partly|none|depends\ on\ the\ role)\ \|\ . ]] || bad "$p" "read-only must start with enforced, partly, none or depends on the role, then | why"
  while IFS= read -r r; do [[ "$r" =~ ^(networks\ and\ VLANs|firewall\ rules|port\ forwards|devices)\ \|\ . ]] || bad "$p" "reads must be networks and VLANs, firewall rules, port forwards or devices, then | how: $r"; done < <(get reads)
  [[ -f "$dir/../../$(get how-to)" || -z "$(get how-to)" ]] || bad "$p" "how-to $(get how-to) does not exist"
  example=$(get example | head -1)
  # Example values must be made up: documentation addresses only.
  for ip in $(grep -ohE '\b[0-9]{1,3}(\.[0-9]{1,3}){3}\b' "$dir"/* | sort -u); do
    [[ "$ip" =~ ^(192\.0\.2|198\.51\.100|203\.0\.113)\. ]] || bad "$dir" "real-looking address $ip (use 192.0.2.x)"
  done
  while IFS='|' read -r file what when; do
    file=$(echo "$file" | xargs); s="$dir/$file"
    [[ -f "$s" ]] || { bad "$p" "script $file is missing"; continue; }
    bash -n "$s" || bad "$s" "does not parse"
    grep -qE 'DRY_RUN' "$s" || bad "$s" "has no DRY_RUN mode"
    grep -nE '"[^"]*\b(configure|commit|clear |request system|restart|reboot)\b' "$s" | grep -v '^\s*#' && bad "$s" "looks like it changes the device"
    out=$(env -i PATH="$PATH" DRY_RUN=1 $example bash "$s" 2>&1); rc=$?
    [[ $rc -eq 0 ]] || bad "$s" "dry run with the example values exited $rc: $out"
    grep -qvE '^(ok|warn|fail) [a-z0-9-]+ ' <<<"$out" && bad "$s" "output lines must be 'ok|warn|fail <check> <message>': $out"
    out2=$(env -i PATH="$PATH" DRY_RUN=1 $example bash "$s" 2>&1)
    [[ "$out" == "$out2" ]] || bad "$s" "two dry runs differ"
    out=$(env -i PATH="$PATH" bash "$s" 2>&1); rc=$?
    [[ $rc -eq 2 ]] || bad "$s" "with no variables it should stop with exit 2 (got $rc)"
  done < <(get script)
  [[ $fail -eq 0 ]] && echo "ok   $dir"
done

# Juniper config backup against a fake ssh: saves once, then reports unchanged (repeatable).
t=$(mktemp -d); mkdir -p "$t/bin"
printf '#!/bin/sh\nfor i in 1 2 3 4 5 6; do echo "set system host-name sw$i"; done\n' > "$t/bin/ssh"; chmod +x "$t/bin/ssh"
run() { env -i PATH="$t/bin:$PATH" HOST=192.0.2.2 USER=u KEY_FILE=/dev/null KNOWN_HOSTS=/dev/null OUT_DIR="$t/out" KEEP=2 bash devices/juniper-ex/config-backup.sh; }
a=$(run); b=$(run)
[[ "$a" == "ok config-backup saved"* ]] || bad juniper-ex "first fake run: $a"
[[ "$b" == "ok config-backup unchanged"* ]] || bad juniper-ex "second fake run should be unchanged: $b"
[[ $(ls "$t/out"/config_*.set | wc -l) -eq 1 ]] || bad juniper-ex "second run made another copy"
rm -rf "$t"
[[ $fail -eq 0 ]] && echo "ok   fake runs"
exit $fail
