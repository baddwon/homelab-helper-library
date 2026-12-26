#!/bin/bash
# COLLECT_PATH and COLLECT_SH (optional) run the collectors with other tools, for example BusyBox as in the image.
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
for f in collect/lib.sh collect/*/*.sh collect/*/deep/*.sh; do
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
printf '["media"]\nname="media"\nallocator="highwater"\nuseCache="yes"\nfree="123"\n' > "$H/emhttp/shares.ini"
printf '["media"]\nexport="e"\nsecurity="private"\nreadList="family"\nwriteList="admin"\n' > "$H/emhttp/sec.ini"
printf '["disk1"]\nname="disk1"\ndevice="sdb"\nid="WDC_WD80EFAX_MADEUPSERIAL123"\nsize="7814026532"\ntype="Data"\nfsType="xfs"\n["disk2"]\nname="disk2"\ndevice="sdc"\nid="HGST_HUH721010AL4200_MADEUPSERIAL456_35000cca2a1b2c3d4"\ntype="Data"\n["cache"]\nname="cache"\ndevice="nvme0n1"\nid="Samsung_SSD_970_EVO_1TB_MADEUPSERIAL789"\ntype="Cache"\n' > "$H/emhttp/disks.ini"
printf 'smartctl\n\n=== START OF READ SMART DATA SECTION ===\nSMART Health Status: OK\n\nElements in grown defect list: 3\n' > "$H/emhttp/smart/disk2"
printf 'smartctl\n\n=== START OF SMART DATA SECTION ===\nCritical Warning:                   0x04\nPercentage Used:                    7%%\nMedia and Data Integrity Errors:    0\n' > "$H/emhttp/smart/cache"
printf 'line\nline\nline\nline\nline\nline\nline\n  5 Reallocated_Sector_Ct 0x0033 100 100 010 Pre-fail Always - 0\n197 Current_Pending_Sector 0x0012 100 100 000 Old_age Always - 2\n' > "$H/emhttp/smart/disk1"
printf '["alice"]\nname="alice"\ndesc="made up"\nidx="1"\n' > "$H/emhttp/users.ini"
printf 'NAME="tower"\nUSE_SSL="yes"\nFTP_PASSWORD="made-up-ftp-secret"\n' > "$H/boot/config/ident.cfg"
printf 'DOCKER_ENABLED="yes"\nDOCKER_IMAGE_SIZE="20"\n' > "$H/boot/config/docker.cfg"
printf 'shareComment="media"\nshareUseCache="yes"\n' > "$H/boot/config/shares/media.cfg"
printf 'IPADDR[0]="192.0.2.10"\nGATEWAY="192.0.2.1"\nVLANS[0]="2"\nVLANID[0,1]="174"\nIPADDR[0,1]="192.0.2.174"\n' > "$H/boot/config/network.cfg"
printf '# PCI device 0x8086:0x1521 (igb)\nSUBSYSTEM=="net", ACTION=="add", DRIVERS=="?*", ATTR{address}=="02:00:00:00:00:0a", ATTR{dev_id}=="0x0", ATTR{type}=="1", KERNEL=="eth*", NAME="eth0"\n' > "$H/boot/config/network-rules.cfg"
printf '[Interface]\nPrivateKey = made-up-wireguard-key\n' > "$H/boot/config/wireguard/wg0.conf"
printf 'root:made-up-shadow-hash:1:\n' > "$H/boot/config/shadow"
printf '#!/bin/bash\n/usr/local/sbin/emhttp &\nmodprobe i915\n' > "$H/boot/config/go"
printf 'Nightly copy\n' > "$H/boot/config/plugins/user.scripts/scripts/nightly/name"
printf 'rsync --password=made-up-script-secret\n' > "$H/boot/config/plugins/user.scripts/scripts/nightly/script"
printf '{"/boot/config/plugins/user.scripts/scripts/nightly/script":{"frequency":"daily","custom":""}}\n' > "$H/boot/config/plugins/user.scripts/schedule.json"
printf '<?xml version="1.0"?>\n<!DOCTYPE PLUGIN [\n<!ENTITY version "2026.01.01">\n<!ENTITY name "example">\n<!ENTITY gitURL "https://example.com/&name;">\n<!ENTITY pluginURL "&gitURL;/&name;.plg">\n]>\n' > "$H/boot/config/plugins/example.plg"
printf 'ssh-ed25519 AAAA made-up\n' > "$H/boot/config/ssh/root/authorized_keys"
cat > "$H/boot/config/plugins/dockerMan/templates-user/my-app.xml" <<'XML'
<?xml version="1.0"?>
<Container version="2">
  <Name>app</Name>
  <Repository>example/app:1.0</Repository>
  <Network>br0</Network>
  <MyIP>192.0.2.50</MyIP>
  <WebUI>http://[IP]:[PORT:8080]/</WebUI>
  <CPUset>2,3</CPUset>
  <Config Name="Web UI password" Target="WEBUI_PW" Default="" Mode="" Type="Variable" Display="always" Required="false" Mask="true">made-up-template-secret</Config>
  <Config Name="Settings" Target="/config" Default="" Mode="rw" Type="Path" Display="always" Required="true" Mask="false">/mnt/user/appdata/app</Config>
  <Config Name="Time zone" Target="TZ" Default="" Mode="" Type="Variable" Display="always" Required="false" Mask="false">Etc/UTC</Config>
</Container>
XML
mkdir -p "$H/boot/syslinux" "$H/boot/config/plugins/unassigned.devices" "$H/boot/config/plugins/compose.manager/projects/media" "$H/boot/config/plugins/dynamix/notifications/agents"
printf 'startArray="yes"\r\nspindownDelay="2"\r\nmd_write_method="reconstruct_write"\r\ndiskFsType.1="xfs"\r\n' > "$H/boot/config/disk.cfg"
printf 'BIND="0000:03:00.0|8086:1521 0000:04:00.0|10de:1b80"\n' > "$H/boot/config/vfio-pci.cfg"
printf 'default menu.c32\nlabel Unraid OS\n  menu default\n  kernel /bzimage\n  append intel_iommu=on pcie_acs_override=downstream initrd=/bzroot\nlabel Safe Mode\n  kernel /bzimage\n  append initrd=/bzroot unraidsafemode\n' > "$H/boot/syslinux/syslinux.cfg"
printf '[extra]\n  path = /mnt/user/extra\n  password = made-up-smb-secret\n' > "$H/boot/config/smb-extra.conf"
printf '[remote]\nip="192.0.2.9"\nuser="backup"\npass="made-up-ud-secret"\n' > "$H/boot/config/plugins/unassigned.devices/samba_mount.cfg"
printf 'Media stack\n' > "$H/boot/config/plugins/compose.manager/projects/media/name"
printf 'services: {}\n' > "$H/boot/config/plugins/compose.manager/projects/media/docker-compose.yml"
printf 'TOKEN=made-up-agent-secret\n' > "$H/boot/config/plugins/dynamix/notifications/agents/Telegram.sh"
mkdir -p "$H/images/overlay2"
mkdir -p "$H/images/overlay2/imagedb/content/sha256"
echo '{"config":{"Env":["PATH=/usr/bin:/bin","S6_KEEP_ENV=1"]}}' > "$H/images/overlay2/imagedb/content/sha256/0123456789abcdef"
echo '{"Repositories":{"example/app":{"example/app:1.0":"sha256:0123456789abcdef","example/app@sha256:feedface":"sha256:0123456789abcdef"}}}' > "$H/images/overlay2/repositories.json"
echo '{"Name":"/app","Image":"sha256:0123456789abcdef","Created":"2026-12-01T00:00:00Z","State":{"Running":true},"Config":{"Image":"example/app:1.0","Env":["API_KEY=made-up-env-secret","PUID=99","PATH=/usr/bin:/bin","S6_KEEP_ENV=1"]},"MountPoints":{"/config":{"Source":"/mnt/user/appdata/app","RW":true}}}' > "$H/containers/abc123/config.v2.json"
echo '{"NetworkMode":"bridge","CpusetCpus":"2,3","RestartPolicy":{"Name":"unless-stopped"},"PortBindings":{"8080/tcp":[{"HostPort":"8080"}]}}' > "$H/containers/abc123/hostconfig.json"
cat > "$H/libvirt/qemu/win.xml" <<'XML'
<domain type='kvm'>
  <name>win</name>
  <memory unit='KiB'>8388608</memory>
  <vcpu placement='static'>4</vcpu>
  <cputune><vcpupin vcpu='0' cpuset='2'/></cputune>
  <os><type arch='x86_64' machine='pc-q35-9.2'>hvm</type><loader readonly='yes' type='pflash'>/usr/share/qemu/ovmf-x64/OVMF_CODE-pure-efi.fd</loader><nvram>/etc/libvirt/qemu/nvram/x_VARS-pure-efi.fd</nvram></os>
  <cpu mode='host-passthrough'><topology sockets='1' dies='1' cores='2' threads='2'/></cpu>
  <devices>
    <disk type='file' device='disk'><driver name='qemu' type='raw'/><source file='/mnt/user/domains/win/vdisk1.img'/><target dev='hdc' bus='virtio'/></disk>
    <disk type='file' device='cdrom'><source file='/mnt/user/isos/win.iso'/><target dev='hda' bus='sata'/></disk>
    <interface type='bridge'><mac address='52:54:00:00:00:01'/><source bridge='br0'/><model type='virtio-net'/></interface>
    <hostdev mode='subsystem' type='pci' managed='yes'><source><address domain='0x0000' bus='0x04' slot='0x00' function='0x0'/></source></hostdev>
    <hostdev mode='subsystem' type='usb' managed='no'><source startupPolicy='optional'><vendor id='0x046d'/><product id='0xc52b'/></source></hostdev>
    <tpm model='tpm-tis'><backend type='emulator' version='2.0'/></tpm>
    <graphics type='vnc' port='-1' passwd='made-up-vnc-secret'/>
  </devices>
</domain>
XML
printf 'Dell Inc.\n' > "$S/class/dmi/id/sys_vendor"; printf 'PowerEdge R730xd\n' > "$S/class/dmi/id/product_name"
printf 'MADEUPBOARDSERIAL\n' > "$S/class/dmi/id/board_serial"
printf '0x020000\n' > "$S/bus/pci/devices/0000:03:00.0/class"; printf '0x8086\n' > "$S/bus/pci/devices/0000:03:00.0/vendor"
printf 'WDC WD80EFAX\n' > "$S/block/sdb/device/model"; printf '15628053168\n' > "$S/block/sdb/size"; printf '1\n' > "$S/block/sdb/queue/rotational"
printf '6.12.0-Unraid\n' > "$P/sys/kernel/osrelease"
printf 'processor\t: 0\nmodel name\t: Made-up CPU\nphysical id\t: 0\ncore id\t: 0\n' > "$P/cpuinfo"; printf 'MemTotal:       65536000 kB\n' > "$P/meminfo"
# Leftovers and the deep look: a template with no container, an unused image, an appdata folder and a plugin folder
# nothing uses, a compose file, a backup tool's settings, a UD mount, an unassigned disk, a USB stick, cron folders
# and the server's programs (the made-up /proc's first process is init, as with --pid=host).
mkdir -p "$H/appdata/app" "$H/appdata/oldapp/stack" "$H/appdata/rclone" "$H/boot/config/plugins/gone.plugin" "$H/cron/cron.d" "$H/cron/crontabs" \
    "$S/bus/usb/devices/1-1" "$S/bus/usb/devices/usb1" "$P/1" "$P/200" "$P/300" "$H/shares/media/scripts"
printf '<?xml version="1.0"?>\n<Container version="2">\n  <Name>Old App</Name>\n  <Repository>example/old:2</Repository>\n</Container>\n' > "$H/boot/config/plugins/dockerMan/templates-user/my-Old App.xml"
echo '{"Repositories":{"example/app":{"example/app:1.0":"sha256:0123456789abcdef","example/app@sha256:feedface":"sha256:0123456789abcdef"},"example/old":{"example/old:2":"sha256:00000000000000aa"}}}' > "$H/images/overlay2/repositories.json"
printf 'name: oldstack\nservices:\n  web:\n    image: example/web:3\n    container_name: oldweb\n    environment:\n      - DB_PASSWORD=made-up-compose-secret\n  db:\n    image: "example/db:16"\n' > "$H/appdata/oldapp/stack/docker-compose.yml"
printf '[remote]\ntype = s3\nsecret_access_key = made-up-rclone-secret\n' > "$H/appdata/rclone/rclone.conf"
printf '#!/bin/sh\necho made-up-share-script-secret\n' > "$H/shares/media/scripts/tidy.sh"
printf '[remote]\nip="192.0.2.9"\nuser="backup"\npass="made-up-ud-secret"\n["//nas/backup"]\nprotocol="SMB"\nip="192.0.2.9"\nuser="backup"\npass="made-up-ud-secret"\nmountpoint="/mnt/remotes/nas_backup"\n' > "$H/boot/config/plugins/unassigned.devices/samba_mount.cfg"
printf '["dev1"]\nname="dev1"\ndevice="sdd"\nid="ST4000DM004_MADEUPSERIALUD1"\nsize="3907018532"\n' > "$H/emhttp/devs.ini"
printf '0658\n' > "$S/bus/usb/devices/1-1/idVendor"; printf '0200\n' > "$S/bus/usb/devices/1-1/idProduct"; printf 'Sigma Designs\n' > "$S/bus/usb/devices/1-1/manufacturer"
printf 'Z-Wave stick\n' > "$S/bus/usb/devices/1-1/product"; printf '02\n' > "$S/bus/usb/devices/1-1/bDeviceClass"; printf 'MADEUPUSBSERIAL\n' > "$S/bus/usb/devices/1-1/serial"
printf '1d6b\n' > "$S/bus/usb/devices/usb1/idVendor"; printf '0002\n' > "$S/bus/usb/devices/usb1/idProduct"; printf '09\n' > "$S/bus/usb/devices/usb1/bDeviceClass"
printf '0 3 * * * /boot/config/backup.sh --token=made-up-cron-secret\n' > "$H/cron/cron.d/backup"
printf '# made by update_cron\n*/5 * * * * /usr/local/emhttp/plugins/x/monitor 2>/dev/null\n' > "$H/cron/crontabs/root"
mkdir -p "$H/boot/config/plugins/example"; printf '*/5 * * * * /usr/local/emhttp/plugins/x/monitor 2>/dev/null\n' > "$H/boot/config/plugins/example/x.cron"
printf '/sbin/init\0' > "$P/1/cmdline"; printf '0::/init.scope\n' > "$P/1/cgroup"
printf '/usr/bin/python3\0/boot/scripts/watch.py\0--password\0made-up-proc-secret\0' > "$P/200/cmdline"; printf '0::/system.slice\n' > "$P/200/cgroup"
printf 'nginx\0' > "$P/300/cmdline"; printf '0::/\n' > "$P/300/cgroup"
before=$(cd "$T" && find host sys proc -printf '%p %s %T@ %m\n' | sort | sha256sum)
out=$T/out; mkdir -p "$out"
for f in collect/*/*.sh collect/*/deep/*.sh; do
    n=${f#collect/}; n=${n%.sh}; n=${n//\//-}
    env -i PATH="${COLLECT_PATH:-/usr/bin:/bin}" HOST="$H" SYS="$S" PROC="$P" COLLECT="$PWD/collect" STOCK="$PWD/platform/unraid/stock" DEEP_SHARES=yes DEEP_PROCESSES=yes \
        "${COLLECT_SH:-sh}" "$f" > "$out/$n.txt" 2> "$out/$n.err" || err "$f" "failed on the made-up host: $(head -3 "$out/$n.err")"
    [[ -s "$out/$n.err" ]] && err "$f" "printed errors on the made-up host: $(head -3 "$out/$n.err")"
done
[[ ${KEEP_OUT:-} ]] && rm -rf "$KEEP_OUT" && cp -r "$T" "$KEEP_OUT"
after=$(cd "$T" && find host sys proc -printf '%p %s %T@ %m\n' | sort | sha256sum)
[[ "$before" == "$after" ]] || err collect "the made-up host changed while the collectors ran"
if grep -rl 'made-up-[a-z-]*-\(secret\|key\|hash\)\|MADEUP[A-Z]*SERIAL' "$out"/*.txt; then err collect "a collector printed a made-up secret or serial (files above)"; fi
# A few things each must find.
grep -q '^version = 7.4.1' "$out/unraid-os.txt" || err unraid/os "did not find the version"
grep -q '^DOCKER_ENABLED = no -> yes' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see docker turned on"
grep -q '^added-line = modprobe i915' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see the added go line"
grep -q '^plugin = example.plg' "$out/unraid-stock-diff.txt" || err unraid/stock-diff "did not see the added plugin"
grep -q '^variable = API_KEY = (value hidden)$' "$out/unraid-containers.txt" || err unraid/containers "did not list the variable name, value hidden"
grep -q '^variable = PUID = 99$' "$out/unraid-containers.txt" || err unraid/containers "did not show a plain setting's value"
grep -q '^running = yes$' "$out/unraid-containers.txt" || err unraid/containers "did not read the running state"
grep -q '^id = abc123$' "$out/unraid-containers.txt" || err unraid/containers "did not give the container's id"
grep -q '^image-digest = example/app@sha256:feedface$' "$out/unraid-containers.txt" || err unraid/containers "did not pin the image digest"
grep -q '^image-default-settings = 2 ' "$out/unraid-containers.txt" && ! grep -q '^variable = PATH' "$out/unraid-containers.txt" || err unraid/containers "listed the image's own settings as the owner's"
grep -q '^cpu-pinning = 2,3$' "$out/unraid-containers.txt" || err unraid/containers "did not read CPU pinning"
grep -q '^setting = variable | WEBUI_PW = (value hidden)' "$out/unraid-containers.txt" || err unraid/containers "a masked template value was not hidden"
grep -q '^setting = path | /config = /mnt/user/appdata/app | rw$' "$out/unraid-containers.txt" || err unraid/containers "did not read the template's folder"
grep -q '^fixed-address = 192.0.2.50$' "$out/unraid-containers.txt" || err unraid/containers "did not read the template's fixed address"
grep -q '^pending = 2' "$out/unraid-storage.txt" || err unraid/storage "did not read disk health"
grep -q '^model = HGST_HUH721010AL4200$' "$out/unraid-storage.txt" || err unraid/storage "SAS model kept part of the id"
grep -q '^grown-defects = 3$' "$out/unraid-storage.txt" && grep -q '^health = OK$' "$out/unraid-storage.txt" || err unraid/storage "did not read SAS health"
grep -q '^health = warning 0x04$' "$out/unraid-storage.txt" || err unraid/storage "did not read the NVMe warning"
! grep -q '^failing-now = 0$' <(sed -n '/^\[smart cache\]/,/^\[/p' "$out/unraid-storage.txt") || err unraid/storage "NVMe said not failing without an ATA table"
grep -q '^disk-fingerprint = ' "$out/unraid-storage.txt" || err unraid/storage "no disk fingerprint"
grep -q '^tunnel = wg0' "$out/unraid-networking.txt" || err unraid/networking "did not list the tunnel"
grep -q '^VLANID\[0,1\] = 174$' "$out/unraid-networking.txt" || err unraid/networking "dropped a VLAN line"
grep -q '^port = eth0 | 02:00:00:00:00:0a$' "$out/unraid-networking.txt" || err unraid/networking "did not read which port has which address"
grep -q '^DOCKER_IMAGE_SIZE = 20$' "$out/unraid-networking.txt" || err unraid/networking "did not read docker.cfg"
grep -q '^schedule = daily' "$out/unraid-scripts.txt" || err unraid/scripts "did not read the schedule"
grep -q '^model = PowerEdge R730xd' "$out/linux-hardware.txt" || err linux/hardware "did not read the system model"
grep -q '^cpus = 4' "$out/unraid-vms.txt" || err unraid/vms "did not read the VM"
grep -q '^name = win$' "$out/unraid-vms.txt" || err unraid/vms "did not read the VM's name"
grep -q '^disk-setup = hdc | virtio | raw | /mnt/user/domains/win/vdisk1.img$' "$out/unraid-vms.txt" || err unraid/vms "did not read the disk (single quotes, as libvirt writes)"
grep -q '^cd-image = /mnt/user/isos/win.iso$' "$out/unraid-vms.txt" || err unraid/vms "did not read the CD image"
grep -q '^network = bridge br0$' "$out/unraid-vms.txt" || err unraid/vms "did not read the network"
grep -q '^host-device = 0000:04:00.0$' "$out/unraid-vms.txt" || err unraid/vms "did not read the PCI device"
grep -q '^host-usb = 046d:c52b$' "$out/unraid-vms.txt" || err unraid/vms "did not read the USB device"
grep -q '^memory = 8388608 KiB$' "$out/unraid-vms.txt" && grep -q '^firmware = uefi$' "$out/unraid-vms.txt" && grep -q '^tpm = tpm-tis$' "$out/unraid-vms.txt" || err unraid/vms "memory, firmware or TPM"
grep -q '^bound-to-vfio = 0000:04:00.0 | 10de:1b80$' "$out/unraid-vms.txt" || err unraid/vms "did not read the vfio bindings"
grep -q '^boot-options = intel_iommu=on pcie_acs_override=downstream initrd=/bzroot$' "$out/unraid-vms.txt" || err unraid/vms "did not read the default boot options"
grep -q '^md_write_method = reconstruct_write$' "$out/unraid-storage.txt" || err unraid/storage "did not read disk.cfg"
grep -q '^line = password = (value hidden)$' "$out/unraid-shares.txt" || err unraid/shares "smb-extra secret not hidden"
grep -q '^line = path = /mnt/user/extra$' "$out/unraid-shares.txt" || err unraid/shares "did not read smb-extra.conf"
grep -q '^allocator = highwater$' "$out/unraid-shares.txt" && ! grep -q '^free = ' "$out/unraid-shares.txt" || err unraid/shares "did not read shares.ini (or kept its sizes)"
grep -q '^readList = family$' "$out/unraid-shares.txt" || err unraid/shares "did not read who may read a share"
grep -q '^remote.user = backup$' "$out/unraid-plugins.txt" || err unraid/plugins "did not read a plugin's settings"
grep -q '^from = https://example.com/example/example.plg$' "$out/unraid-plugins.txt" || err unraid/plugins "did not resolve the plugin's address"
grep -q '^agent = Telegram$' "$out/unraid-plugins.txt" || err unraid/plugins "did not list the notification agent"
grep -q '^file = docker-compose.yml$' "$out/unraid-plugins.txt" || err unraid/plugins "did not list the compose project"
# Only the run folder mounted (no VM settings mount): the running VM's settings come from its status file
R2=$T/runonly; mkdir -p "$R2/libvirt-run"
cat > "$R2/libvirt-run/game.xml" <<'XML'
<domstatus state='running' reason='booted' pid='4242'>
  <monitor path='/var/lib/libvirt/qemu/domain-1-game/monitor.sock' type='unix'/>
  <qemuCaps><flag name='kvm'/></qemuCaps>
  <domain type='kvm' id='1'>
    <name>Game VM</name>
    <memory unit='KiB'>4194304</memory>
    <vcpu placement='static'>4</vcpu>
    <os><type arch='x86_64' machine='pc-q35-9.2'>hvm</type></os>
    <devices><disk type='file' device='disk'><driver name='qemu' type='raw'/><source file='/mnt/user/domains/game/vdisk1.img'/><target dev='hdc' bus='virtio'/></disk>
    <graphics type='vnc' port='5900' passwd='hunter2'/></devices>
  </domain>
</domstatus>
XML
env -i PATH="${COLLECT_PATH:-/usr/bin:/bin}" HOST="$R2" SYS="$S" PROC="$P" COLLECT="$PWD/collect" "${COLLECT_SH:-sh}" collect/unraid/vms.sh > "$out/vms-runonly.txt" 2>&1 || err unraid/vms "failed with only the run folder"
grep -q '^name = Game VM$' "$out/vms-runonly.txt" && grep -q '^state = running$' "$out/vms-runonly.txt" && grep -q '^memory = 4194304 KiB$' "$out/vms-runonly.txt" \
    && grep -q '^cpus = 4$' "$out/vms-runonly.txt" && ! grep -q hunter2 "$out/vms-runonly.txt" && ! grep -q '^autostart' "$out/vms-runonly.txt" \
    || err unraid/vms "did not read a running VM from the run folder: $(head -5 "$out/vms-runonly.txt")"
L=$out/unraid-leftovers.txt
grep -q '^template = Old App | my-Old App.xml$' "$L" && grep -q '^image = example/old:2$' "$L" && grep -q '^folder = oldapp$' "$L" && ! grep -q '^folder = app$' "$L" \
    && grep -q '^folder = gone.plugin$' "$L" && grep -q '^docker-folders = 1$' "$L" && grep -q '^templates = 2$' "$L" || err unraid/leftovers "missed a leftover: $(head -c 600 "$L")"
grep -q '^service = web$' "$out/unraid-deep-compose.txt" && grep -q '^image = example/db:16$' "$out/unraid-deep-compose.txt" && grep -q '^container-name = oldweb$' "$out/unraid-deep-compose.txt" \
    || err unraid/deep/compose "did not read the compose file: $(head -c 400 "$out/unraid-deep-compose.txt")"
F=$out/unraid-deep-files.txt
grep -q '^tool = rclone | /mnt/user/appdata/rclone/rclone.conf$' "$F" && grep -q '^script = /mnt/user/media/scripts/tidy.sh$' "$F" && grep -q '^mount = //nas/backup | SMB | /mnt/remotes/nas_backup$' "$F" \
    && grep -q '^root-login-keys = 1$' "$F" && grep -q '^disk = sdd | ST4000DM004 | disk-' "$F" && ! grep -q MADEUPSERIALUD1 "$F" || err unraid/deep/files "missed a file, mount or disk: $(head -c 600 "$F")"
grep -q '^device = 0658:0200 | Sigma Designs | Z-Wave stick$' "$out/linux-deep-usb.txt" && ! grep -q '1d6b' "$out/linux-deep-usb.txt" || err linux/deep/usb "USB devices: $(cat "$out/linux-deep-usb.txt")"
grep -qF 'job = 0 3 * * * | /boot/config/backup.sh (arguments hidden)' "$out/unraid-deep-cron.txt" && ! grep -q 'emhttp/plugins/x/monitor' "$out/unraid-deep-cron.txt" || err unraid/deep/cron "cron: $(cat "$out/unraid-deep-cron.txt")"
grep -q '^program = /usr/bin/python3 (arguments hidden)$' "$out/unraid-deep-processes.txt" && ! grep -q 'nginx' "$out/unraid-deep-processes.txt" || err unraid/deep/processes "programs: $(cat "$out/unraid-deep-processes.txt")"
[[ ${KEEP_OUT:-} ]] && rm -rf "$KEEP_OUT" && cp -r "$T" "$KEEP_OUT"
[[ $bad -eq 0 ]] && echo "collectors: $(ls collect/*/*.sh | wc -l) ok (read-only, no secrets printed)"
exit $bad
