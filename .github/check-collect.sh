#!/bin/bash
# check-collect.sh: every collector (collect/**/*.sh) is a short, read-only script.
#  1. It uses only reading commands and writes nothing: no redirect into a file, no tools that change, delete,
#     start, stop or reach the network.
#  2. Its header says what it reads and when it was checked.
#  3. Run against a made-up Unraid host, it changes nothing there and prints none of the made-up secrets.
set -u
cd "$(dirname "$0")/.." || exit 2
bad=0
err() { echo "$1: $2"; bad=1; }
deny='rm|rmdir|mv|cp|dd|tee|chmod|chown|chgrp|ln|mkdir|touch|truncate|install|mkfs[a-z.0-9]*|mount|umount|kill|pkill|killall|reboot|shutdown|poweroff|curl|wget|nc|ncat|ssh|scp|rsync|ftp|telnet|docker|virsh|systemctl|service|sudo|su|su-exec|eval|exec|crontab|sed -i|perl|python[0-9.]*|php|smartctl|dmidecode|hdparm|sgdisk|fdisk|parted|wipefs|mdcmd|emcmd'
for f in collect/lib.sh collect/*/*.sh; do
    code=$(grep -v '^[[:space:]]*#' "$f")
    # a redirect into a file: to a variable or a path (only /dev/null is allowed). The real guard is the run itself:
    # read-only folders, and step 3 below.
    if grep -nE '(^|[[:space:]])>>?[[:space:]]*("?\$|/)' <<<"$code" | grep -vqE '^[0-9]+:[^>]*>>?[[:space:]]*/dev/null[^>]*$' ; then
        err "$f" "writes to a file (only standard output is allowed): $(grep -nE '(^|[[:space:]])>>?[[:space:]]*("?\$|/)' <<<"$code" | head -1)"
    fi
    if grep -nE "(^|[;&|({\`[:space:]]|\\\$\\()($deny)([[:space:]]|$)" <<<"$code" | grep -q .; then
        err "$f" "uses a command collectors may not use: $(grep -nE "(^|[;&|({\`[:space:]]|\\\$\\()($deny)([[:space:]]|$)" <<<"$code" | head -1)"
    fi
    [[ $f == collect/lib.sh ]] && continue
    grep -q '^# Reads:' "$f" || err "$f" "the header needs a '# Reads:' line"
    grep -q 'Checked on:' "$f" || err "$f" "the header needs a 'Checked on:' line"
done

# 3. A made-up Unraid host, with secrets the collectors must never print.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
H=$T/host; S=$T/sys; P=$T/proc
mkdir -p "$H/emhttp/smart" "$H/boot/config/shares" "$H/boot/config/plugins/dockerMan/templates-user" "$H/boot/config/wireguard" \
    "$H/boot/config/plugins/user.scripts/scripts/nightly" "$H/boot/config/ssh/root" "$H/boot/extra" "$H/containers/abc123" \
    "$H/libvirt/qemu/autostart" "$S/class/dmi/id" "$S/bus/pci/devices/0000:03:00.0" "$S/block/sdb/device" "$S/block/sdb/queue" "$P/sys/kernel"
printf 'version="7.4.1"\nNAME="tower"\ntimeZone="Etc/UTC"\nregTy="Pro"\nmdState="STARTED"\n' > "$H/emhttp/var.ini"
printf '["disk1"]\nname="disk1"\ndevice="sdb"\nid="WDC_WD80EFAX_MADEUPSERIAL123"\nsize="7814026532"\ntype="Data"\nfsType="xfs"\n' > "$H/emhttp/disks.ini"
printf 'line\nline\nline\nline\nline\nline\nline\n  5 Reallocated_Sector_Ct 0x0033 100 100 010 Pre-fail Always - 0\n197 Current_Pending_Sector 0x0012 100 100 000 Old_age Always - 2\n' > "$H/emhttp/smart/disk1"
printf '["alice"]\nname="alice"\ndesc="made up"\nidx="1"\n' > "$H/emhttp/users.ini"
printf 'NAME="tower"\nUSE_SSL="yes"\nFTP_PASSWORD="made-up-ftp-secret"\n' > "$H/boot/config/ident.cfg"
printf 'DOCKER_ENABLED="yes"\nDOCKER_IMAGE_SIZE="20"\n' > "$H/boot/config/docker.cfg"
printf 'shareComment="media"\nshareUseCache="yes"\n' > "$H/boot/config/shares/media.cfg"
printf 'IPADDR[0]="192.0.2.10"\nGATEWAY="192.0.2.1"\n' > "$H/boot/config/network.cfg"
printf '[Interface]\nPrivateKey = made-up-wireguard-key\n' > "$H/boot/config/wireguard/wg0.conf"
printf 'root:made-up-shadow-hash:1:\n' > "$H/boot/config/shadow"
printf '#!/bin/bash\n/usr/local/sbin/emhttp &\nmodprobe i915\n' > "$H/boot/config/go"
printf 'Nightly copy\n' > "$H/boot/config/plugins/user.scripts/scripts/nightly/name"
printf 'rsync --password=made-up-script-secret\n' > "$H/boot/config/plugins/user.scripts/scripts/nightly/script"
printf '{"/boot/config/plugins/user.scripts/scripts/nightly/script":{"frequency":"daily","custom":""}}\n' > "$H/boot/config/plugins/user.scripts/schedule.json"
printf '<?xml version="1.0"?>\n<!DOCTYPE PLUGIN [\n<!ENTITY version "2026.01.01">\n<!ENTITY pluginURL "https://example.com/x.plg">\n]>\n' > "$H/boot/config/plugins/example.plg"
printf 'ssh-ed25519 AAAA made-up\n' > "$H/boot/config/ssh/root/authorized_keys"
echo '<Container/>' > "$H/boot/config/plugins/dockerMan/templates-user/my-app.xml"
echo '{"Name":"/app","Image":"sha256:0123456789abcdef","Created":"2026-12-01T00:00:00Z","State":{"Running":true},"Config":{"Image":"example/app:1.0","Env":["API_KEY=made-up-env-secret","PUID=99"]},"MountPoints":{"/config":{"Source":"/mnt/user/appdata/app","RW":true}}}' > "$H/containers/abc123/config.v2.json"
echo '{"NetworkMode":"bridge","RestartPolicy":{"Name":"unless-stopped"},"PortBindings":{"8080/tcp":[{"HostPort":"8080"}]}}' > "$H/containers/abc123/hostconfig.json"
printf '<domain type="kvm">\n<name>win</name>\n<memory unit="KiB">8388608</memory>\n<vcpu placement="static">4</vcpu>\n<graphics type="vnc" port="-1" passwd="made-up-vnc-secret"/>\n</domain>\n' > "$H/libvirt/qemu/win.xml"
printf 'Dell Inc.\n' > "$S/class/dmi/id/sys_vendor"; printf 'PowerEdge R730xd\n' > "$S/class/dmi/id/product_name"
printf 'MADEUPBOARDSERIAL\n' > "$S/class/dmi/id/board_serial"
printf '0x020000\n' > "$S/bus/pci/devices/0000:03:00.0/class"; printf '0x8086\n' > "$S/bus/pci/devices/0000:03:00.0/vendor"
printf 'WDC WD80EFAX\n' > "$S/block/sdb/device/model"; printf '15628053168\n' > "$S/block/sdb/size"; printf '1\n' > "$S/block/sdb/queue/rotational"
printf '6.12.0-Unraid\n' > "$P/sys/kernel/osrelease"
printf 'processor\t: 0\nmodel name\t: Made-up CPU\nphysical id\t: 0\ncore id\t: 0\n' > "$P/cpuinfo"; printf 'MemTotal:       65536000 kB\n' > "$P/meminfo"
before=$(cd "$T" && find host sys proc -printf '%p %s %T@ %m\n' | sort | sha256sum)
out=$T/out; mkdir -p "$out"
for f in collect/*/*.sh; do
    n=${f#collect/}; n=${n%.sh}; n=${n//\//-}
    env -i PATH=/usr/bin:/bin HOST="$H" SYS="$S" PROC="$P" COLLECT="$PWD/collect" STOCK="$PWD/platform/unraid/stock" \
        sh "$f" > "$out/$n.txt" 2> "$out/$n.err" || err "$f" "failed on the made-up host: $(head -3 "$out/$n.err")"
    [[ -s "$out/$n.err" ]] && err "$f" "printed errors on the made-up host: $(head -3 "$out/$n.err")"
done
[[ ${KEEP_OUT:-} ]] && rm -rf "$KEEP_OUT" && cp -r "$T" "$KEEP_OUT"
after=$(cd "$T" && find host sys proc -printf '%p %s %T@ %m\n' | sort | sha256sum)
[[ "$before" == "$after" ]] || err collect "the made-up host changed while the collectors ran"
if grep -rl 'made-up-[a-z]*-\(secret\|key\|hash\)\|MADEUPSERIAL\|MADEUPBOARDSERIAL' "$out"/*.txt; then err collect "a collector printed a made-up secret or serial (files above)"; fi
# A few things each must find.
grep -q '^version = 7.4.1' "$out/unraid-os.txt" || err unraid/os "did not find the version"
grep -q '^DOCKER_ENABLED = no -> yes' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see docker turned on"
grep -q '^added-line = modprobe i915' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see the added go line"
grep -q '^plugin = example.plg' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see the added plugin"
grep -q '^variable = API_KEY = (value hidden)$' "$out/unraid-containers.txt" || err unraid/containers "did not list the variable name, value hidden"
grep -q '^variable = PUID = 99$' "$out/unraid-containers.txt" || err unraid/containers "did not show a plain setting's value"
grep -q '^running = yes$' "$out/unraid-containers.txt" || err unraid/containers "did not read the running state"
grep -q '^id = abc123$' "$out/unraid-containers.txt" || err unraid/containers "did not give the container's id"
grep -q '^pending = 2' "$out/unraid-storage.txt" || err unraid/storage "did not read disk health"
grep -q '^disk-fingerprint = ' "$out/unraid-storage.txt" || err unraid/storage "no disk fingerprint"
grep -q '^tunnel = wg0' "$out/unraid-networking.txt" || err unraid/networking "did not list the tunnel"
grep -q '^schedule = daily' "$out/unraid-scripts.txt" || err unraid/scripts "did not read the schedule"
grep -q '^model = PowerEdge R730xd' "$out/linux-hardware.txt" || err linux/hardware "did not read the system model"
grep -q '^cpus = 4' "$out/unraid-vms.txt" || err unraid/vms "did not read the VM"
grep -q '^name = win$' "$out/unraid-vms.txt" || err unraid/vms "did not read the VM's name"
[[ ${KEEP_OUT:-} ]] && rm -rf "$KEEP_OUT" && cp -r "$T" "$KEEP_OUT"
[[ $bad -eq 0 ]] && echo "collectors: $(ls collect/*/*.sh | wc -l) ok (read-only, no secrets printed)"
exit $bad
