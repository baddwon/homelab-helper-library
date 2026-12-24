#!/bin/sh
# deep/processes.sh (Unraid, deep look): programs running on the server outside Docker and outside Unraid's own
# services: things started by a script, the go file or a plugin. Only when the owner ticked "programs running on
# the server" (DEEP_PROCESSES=yes) AND gave the helper the server's process list (--pid=host in Extra Parameters);
# otherwise it says which is missing.
# Reads: $PROC/<pid>/cmdline and $PROC/<pid>/cgroup (to leave out programs inside containers). A command with
# anything secret-looking keeps only its first word. Never reads a program's environment or memory.
# Checked on: Linux procfs (proc(5)), Unraid 7 stock service names, 2026-12-24.
. "$COLLECT/lib.sh"
sec programs
if [ "${DEEP_PROCESSES:-no}" != yes ]; then kv skipped "not ticked"; exit 0; fi
# inside its own process space the helper's first process is its own start script, not the server's init
case $(tr '\0' ' ' < "$PROC/1/cmdline" 2>/dev/null) in
    init*|/sbin/init*) ;;
    *) kv skipped "the helper cannot see the server's programs (add --pid=host to Extra Parameters)"; exit 0 ;;
esac
for p in "$PROC"/[0-9]*; do
    [ -r "$p/cmdline" ] || continue
    grep -q 'docker\|containerd\|libpod' "$p/cgroup" 2>/dev/null && continue
    l=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null | sed 's/ *$//')
    [ -n "$l" ] || continue
    printf '%s\n' "$l"
done | awk '{ w = $1; n = split(w, a, "/"); b = a[n]
    # Unraid and Linux services that every server runs
    if (b ~ /^(init|agetty|sshd|sshd-session|nginx|php-fpm.*|emhttpd|rsyslogd|crond|acpid|dbus-daemon|elogind|udevd|shfs|smbd|nmbd|winbindd|wsdd2?|avahi-daemon|avahi-dnsconfd|ntpd|chronyd|dockerd|containerd|containerd-shim.*|docker-proxy|libvirtd|virtlogd|virtlockd|qemu-system-.*|ttyd|monitor_nchan|nchan.*|rpcbind|rpc\..*|nfsd|mountd|inetd|atd|dhcpcd|wpa_supplicant|kworker.*|unraid-api|tailscaled|zfs.*|apcupsd|upsmon|mdmon|lvmetad|irqbalance|haveged|rngd|cpuload|diskload|wireguard.*|wg-quick|smartd|mover|run-parts)$/) next
    # a bare shell (someone logged in) or a sleep is not a program worth listing; a shell running a script is
    if ($0 ~ /^-?(bash|sh|ash|zsh)( -[a-z]+)?$/ || b == "sleep") next
    # Unraid background jobs run from its own folders
    if ($0 ~ /\/usr\/local\/(emhttp|sbin|bin\/unraid)/) next
    if (!seen[$0]++) print }' | head -n 300 | hideargs | while IFS= read -r l; do kv program "$l"; done
