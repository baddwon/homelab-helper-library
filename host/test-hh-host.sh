#!/bin/bash
# test-hh-host.sh: hh-host from install to remove on a made-up Unraid server, against a real Vaultwarden.
# ONLY for a throwaway machine: it writes to /boot, /mnt/user, /var/local and /etc, and starts containers. Needs root,
# Docker and util-linux "script". Usage: HH_THROWAWAY=yes bash host/test-hh-host.sh
# Every name, address and password is made up. test-hh-host-export.sh goes on with the readable export.
set -u
[[ ${HH_THROWAWAY:-} == yes && $(id -u) -eq 0 ]] || { echo "only on a throwaway machine, as root: HH_THROWAWAY=yes $0"; exit 2; }
[[ ! -d /usr/local/emhttp ]] || { echo "this looks like a real Unraid server: stopped"; exit 2; }
cd "$(dirname "$0")" || exit 1
S=$PWD/hh-host.sh APP=/mnt/user/appdata/homelab-helper V=/mnt/user/appdata/vaultwarden
RES=/var/local/homelab-helper/results/status.conf
pass=0 fail=0
ok()  { if eval "$2"; then pass=$((pass + 1)); echo "ok    $1"; else fail=$((fail + 1)); echo "FAIL  $1"; fi; }
tty_run() { local a=$1; shift; printf '%b' "$a" | timeout 400 script -qec "$*" /dev/null 2>&1 | tr -d '\r'; }   # answers, command
tick() { HH_HOST_SETTLE=${SETTLE:-0} hh-host tick; }
val() { awk -v s="[$1]" -v k="$2" '/^\[/ { on = ($0 == s) } on && index($0, k " = ") == 1 { print substr($0, length(k) + 4) }' "$RES"; }
want() { printf '%b' "$1" > "$APP/host-jobs/request.conf"; chown 99:100 "$APP/host-jobs/request.conf"; }

docker rm -f vaultwarden homelab-helper evil > /dev/null 2>&1
rm -rf /mnt/user/appdata/homelab-helper /mnt/user/appdata/vaultwarden /var/local/homelab-helper /boot/config/homelab-helper /root/precious /tmp/PWNED   # an earlier run of this test
mkdir -p /boot/config/plugins/dynamix /mnt/user/system "$APP/host-jobs" "$V"
echo 'version="7.2.0"' > /etc/unraid-version
printf '#!/bin/bash\ncat /boot/config/plugins/dynamix/*.cron > /tmp/crontab-now 2>/dev/null || : > /tmp/crontab-now\n' > /usr/local/sbin/update_cron; chmod 755 /usr/local/sbin/update_cron
chown -R 99:100 "$APP"; chmod 777 /mnt/user/system
docker pull -q busybox > /dev/null; docker tag busybox homelab-helper:test
docker run -d --name homelab-helper -e PUID=99 -e PGID=100 -v "$APP:/config" -v /mnt/user/appdata:/host/appdata:ro -v /boot:/host/boot:ro homelab-helper:test sleep 99999 > /dev/null
docker run -d --name vaultwarden -v "$V:/data" vaultwarden/server:latest > /dev/null; sleep 6

echo "== install and allow"
out=$(tty_run 'no\n' "bash $S install"); ok "install asks, and no means no" '[[ ! -e /boot/config/homelab-helper ]]'
out=$(tty_run 'yes\n' "bash $S install"); ok "installed" '[[ $out == *"Installed."* && -x /usr/local/sbin/hh-host ]] && grep -q "hh-host.sh tick" /tmp/crontab-now'
ok "nothing is allowed yet" '[[ $(val vaultwarden-backup allowed) == no ]]'
tick; ok "a job that is not allowed does not run" '[[ ! -e $V/db-copies ]]'
out=$(hh-host run vaultwarden-backup 2>&1); ok "nor by hand" '[[ $out == *"not allowed yet"* ]]'
docker run -d --name vault-two vaultwarden/server:latest > /dev/null
out=$(hh-host allow vaultwarden-backup 2>&1); ok "with two Vaultwardens it asks which one" '[[ $out == *"more than one Vaultwarden"*vault-two* ]]'
docker rm -f vault-two > /dev/null
out=$(tty_run 'yes\n' hh-host allow vaultwarden-backup); ok "a plain yes does not allow a job" '[[ $(val vaultwarden-backup allowed) == no ]]'
out=$(tty_run 'vaultwarden-backup\n' hh-host allow vaultwarden-backup); ok "typing its name does; it says what it runs" '[[ $(val vaultwarden-backup allowed) == yes && $out == *"RUNS: docker exec"* && $out == *"Container: vaultwarden"* ]]'

echo "== the backup"
SETTLE=99999999 tick; ok "waits after a restart" '[[ ! -e $V/db-copies ]]'
tick; ok "the first round makes a copy" '[[ $(val vaultwarden-backup result) == ok && $(ls $V/db-copies | wc -l) == 1 ]]'
ok "nothing is left beside the live database" '! ls $V | grep -q "^db_"'
ok "the helper is told the folder on the server" '[[ $(val vaultwarden-backup folder) == "$V/db-copies" ]]'
tick; ok "the next round does nothing" '[[ $(ls $V/db-copies | wc -l) == 1 ]]'
out=$(hh-host try vaultwarden-backup 2>&1); ok "a good copy proves good" '[[ $out == *GOOD:* && $out != *"NOT GOOD"* ]]'
ok "the trial is gone" '[[ -z $(docker ps -aq --filter label=homelab-helper.trial=yes) && -z $(ls -d /var/local/homelab-helper/private/try.* 2>/dev/null) ]]'
echo keep > "$V/db_20200101_000000.sqlite3"; echo keep > "$V/db-copies/my-own-file"
for i in 1 2 3; do sleep 1; want "[vaultwarden-backup]\nname = vaultwarden\nwhen = daily 03:00\nkeep = 2\nrun-now = $i\n"; tick; done
ok "run now works, and only 2 copies are kept" '[[ $(ls $V/db-copies | grep -c ^db_) == 2 ]]'
ok "files it did not make stay" '[[ -e $V/db_20200101_000000.sqlite3 && -e $V/db-copies/my-own-file ]]'
want "[vaultwarden-backup]\nrun-now = 9\n"; b=$(ls "$V/db-copies"); tick; ok "never more than 4 runs a day" '[[ $b == "$(ls $V/db-copies)" ]]'
bad=$V/db-copies/$(ls "$V/db-copies" | grep ^db_ | tail -1); cp "$bad" /tmp/good-copy
dd if=/dev/urandom of="$bad" bs=4096 seek=20 count=10 conv=notrunc status=none
out=$(hh-host try vaultwarden-backup 2>&1); ok "a damaged copy proves bad" '[[ $out == *"NOT GOOD"* && -z $(docker ps -aq --filter label=homelab-helper.trial=yes) ]]'
cat /tmp/good-copy > "$bad"

echo "== a broken-into helper"
R=$APP/host-jobs/request.conf
refused() { # refused <what> : the list as it is now must be refused, with the last good one used
    tick; ok "refused: $1" '[[ $(val host requests) == *"using the last good one"* && $(val vaultwarden-backup name) == vaultwarden && ! -e /tmp/PWNED ]]'
}
want "[vaultwarden-backup]\nname = vaultwarden\n"; rm -f /boot/config/homelab-helper/last-good-requests.conf; tick; ok "a good list is fine" '[[ $(val host requests) == ok ]]'
i=0
while IFS= read -r l; do want "[vaultwarden-backup]\n$l\n"; refused "$l"; done <<'L'
name = vaultwarden; touch /tmp/PWNED
name = $(touch /tmp/PWNED)
name = `touch /tmp/PWNED`
name = --privileged
name = ../../etc
keep = a[$(touch /tmp/PWNED)]
keep = 0
keep = 99999
when = daily 99:00
when = @reboot
run-now = 08x
command = touch /tmp/PWNED
off = yes
name=vaultwarden
name = vault\twarden
name = vaultwarden\r
name = vault\0warden
L
want "[../../x]\nname = a\n"; refused "an odd job name"
install -m 600 /dev/null /root/root-only; echo "root only secret" > /root/root-only
rm -f "$R"; ln -s /root/root-only "$R"; refused "a link to a file only root may read"
ok "its content is nowhere in the results" '! grep -rq "root only secret" /var/local/homelab-helper'
rm -f "$R"; ln -s /dev/zero "$R"; refused "a link to an endless file"
rm -f "$R"; mkfifo "$R"; chown 99:100 "$R"; refused "a pipe that never answers"
rm -f "$R"; head -c 3000000 /dev/zero | tr '\0' '#' > "$R"; refused "a huge file"
rm -f "$R"; refused "no list at all"
: > "$R"; refused "an empty list"
want "[vaultwarden-backup]\nname = homelab-helper\n"; out=$(hh-host run vaultwarden-backup 2>&1); ok "another container is refused" '[[ $out == *"not made from the expected image"* ]]'
want "[vaultwarden-backup]\nname = nothing-here\n"; out=$(hh-host run vaultwarden-backup 2>&1); ok "a container that is not there is said" '[[ $out == *"no container called"* && $(val vaultwarden-backup result) == failed ]]'
want "[make-coffee]\nwhen = daily 01:00\n[vaultwarden-backup]\nkeep = 2\n"; tick; ok "a job this version does not know is left alone" '[[ $(val host requests) == ok ]]'
ok "the helper can't write the script, the allowed list or the results" '! docker exec homelab-helper sh -c "echo x > /host/boot/config/homelab-helper/allowed.conf" 2>/dev/null && [[ $(stat -c "%u %a" /var/local/homelab-helper/results) =~ ^0\ 2?755$ ]]'

echo "== a broken-into Vaultwarden"
want "[vaultwarden-backup]\nname = vaultwarden\nkeep = 2\n"
mv "$V/db-copies" "$V/moved"; mkdir -p /root/precious; for i in 1 2 3 4; do echo keep > "/root/precious/db_2020010${i}_000000.sqlite3"; done
ln -s /root/precious "$V/db-copies"
hh-host run vaultwarden-backup > /dev/null 2>&1; ok "a planted link reaches nothing on the server" '[[ $(ls /root/precious | wc -l) == 4 ]]'
rm -f "$V/db-copies"; mv "$V/moved" "$V/db-copies"
docker build -q -t vaultwarden/server:evil - > /dev/null <<'D'
FROM busybox
RUN printf '#!/bin/sh\necho "Backup to %s was successful"\n' "'../../etc/db_20260101_000000.sqlite3'" > /vaultwarden && chmod 755 /vaultwarden && mkdir /data
CMD ["sleep", "99999"]
D
docker run -d --name evil vaultwarden/server:evil > /dev/null
want "[vaultwarden-backup]\nname = evil\n"; out=$(hh-host run vaultwarden-backup 2>&1); ok "a lying answer is refused" '[[ $out == *"unexpected answer"* ]]'
docker rm -f evil > /dev/null

echo "== updates"
want "[vaultwarden-backup]\nname = vaultwarden\nkeep = 2\n"
sed 's/^#<< job vaultwarden-backup$/# one more line\n&/' /boot/config/homelab-helper/hh-host.sh > /tmp/changed.sh
cp /boot/config/homelab-helper/hh-host.sh /tmp/before.sh; cat /tmp/changed.sh > /boot/config/homelab-helper/hh-host.sh
tick; out=$(hh-host run vaultwarden-backup 2>&1); ok "a job whose commands changed is off until allowed again" '[[ $(val vaultwarden-backup allowed) == changed && $out == *"allow it again"* ]]'
cat /tmp/before.sh > /boot/config/homelab-helper/hh-host.sh; tick; ok "and on again when they are as they were" '[[ $(val vaultwarden-backup allowed) == yes ]]'
mkdir -p /tmp/up; [[ -f /tmp/up/key.pem ]] || openssl req -x509 -newkey rsa:2048 -nodes -days 2 -keyout /tmp/up/key.pem -out /tmp/up/cert.pem -subj /CN=localhost -addext subjectAltName=DNS:localhost 2>/dev/null
(cd /tmp/up && exec openssl s_server -WWW -accept 9443 -cert cert.pem -key key.pem -quiet) > /dev/null 2>&1 & web=$!
sleep 1; export HH_HOST_SOURCE=https://localhost:9443/hh-host.sh CURL_CA_BUNDLE=/tmp/up/cert.pem no_proxy=localhost NO_PROXY=localhost
cp /tmp/before.sh /tmp/up/hh-host.sh; out=$(hh-host update 2>&1); ok "says when there is nothing newer" '[[ $out == *"newest version"* ]]'
sed 's/^SMALLER=no.*/&\n# sneaky/' /tmp/before.sh > /tmp/up/hh-host.sh; out=$(hh-host update 2>&1); ok "a changed file with the same version is refused" '[[ $out == *"Not changed"* ]]'
sed 's/^VERSION=1$/VERSION=2/' /tmp/before.sh > /tmp/up/hh-host.sh; head -c 9000 /tmp/up/hh-host.sh > /tmp/up/half; mv /tmp/up/hh-host.sh /tmp/up/whole; mv /tmp/up/half /tmp/up/hh-host.sh
out=$(hh-host update 2>&1); ok "half a download is refused" '[[ $out == *"not a whole script"* ]]'
mv /tmp/up/whole /tmp/up/hh-host.sh
out=$(tty_run 'no\n' hh-host update); ok "an update shows the lines and asks" '[[ $out == *"+VERSION=2"* ]] && grep -q "^VERSION=1$" /boot/config/homelab-helper/hh-host.sh'
out=$(tty_run 'yes\n' hh-host update); ok "yes takes it; the job stays on" 'tick; [[ $(val host version) == 2 && $(val vaultwarden-backup allowed) == yes ]]'
out=$(tty_run 'yes\n' hh-host undo); ok "undo goes back" 'tick; [[ $(val host version) == 1 ]]'
kill $web

echo "== a reboot, then away"
if [[ ${HH_KEEP:-} != yes ]]; then
    rm -rf /var/local/homelab-helper/private /var/local/homelab-helper/state /var/local/homelab-helper/results/status.conf /usr/local/sbin/hh-host
    HH_HOST_SETTLE=0 bash /boot/config/homelab-helper/hh-host.sh tick; ok "after a reboot it goes on by itself" '[[ -x /usr/local/sbin/hh-host && $(val vaultwarden-backup result) == ok ]]'
    out=$(tty_run 'vaultwarden-backup\n' hh-host stop vaultwarden-backup); ok "stop switches a job off" '[[ $(val vaultwarden-backup allowed) == no ]]'
    out=$(tty_run 'yes\n' hh-host remove); ok "remove takes it all away" '[[ ! -e /boot/config/homelab-helper && ! -e /usr/local/sbin/hh-host && ! -s /tmp/crontab-now && ! -e /var/local/homelab-helper/private ]]'
    ok "the copies are still there" '[[ $(ls $V/db-copies | grep -c ^db_) -ge 1 ]]'
    docker rm -f vaultwarden homelab-helper > /dev/null
fi
echo; echo "$pass ok, $fail failed"; [[ $fail -eq 0 ]]
