#!/bin/bash
# test-hh-host-export.sh: the readable export of hh-host, against a real Vaultwarden with a made-up account.
# Same rules as test-hh-host.sh: ONLY for a throwaway machine. Usage: HH_THROWAWAY=yes bash host/test-hh-host-export.sh
# HH_CACHE=<folder> may hold bw.zip and age.tar.gz, to skip the downloads (hh-host still checks their fingerprints).
set -u
[[ ${HH_THROWAWAY:-} == yes && $(id -u) -eq 0 ]] || { echo "only on a throwaway machine, as root: HH_THROWAWAY=yes $0"; exit 2; }
[[ ! -d /usr/local/emhttp ]] || { echo "this looks like a real Unraid server: stopped"; exit 2; }
cd "$(dirname "$0")" || exit 1
S=$PWD/hh-host.sh APP=/mnt/user/appdata/homelab-helper KEEP=/boot/config/homelab-helper LIVE=/var/local/homelab-helper
X=$KEEP/readable-export
RES=$LIVE/results/status.conf KEYDIR=/mnt/user/system/homelab-helper-host W=/tmp/hh-export-test J=vaultwarden-readable-export
[[ -n ${HH_CACHE:-} ]] && unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY all_proxy   # bw would send even localhost there
MAIL=test@example.com PW='made-up master password 1' ADDR=https://localhost:8124
pass=0 fail=0
ok()  { if eval "$2"; then pass=$((pass + 1)); echo "ok    $1"; else fail=$((fail + 1)); echo "FAIL  $1"; fi; }
# Answers are typed one at a time, each when its question is on the screen, as a person would.
tty_run() { # tty_run <command> <question> <answer> [<question> <answer>]...
    local cmd=$1 log=$W/tty i; shift; : > "$log"
    { while (($#)); do
        for ((i = 0; i < 1200; i++)); do grep -qaF -- "$1" "$log" && break; grep -qa '^Script done' "$log" && break 2; sleep 0.1; done
        printf '%s\n' "$2"; shift 2
      done; sleep 1; } | timeout 300 script -qefc "$cmd" "$log" > /dev/null 2>&1
    tr -d '\r' < "$log"
}
allow() { # allow <recovery keys> <address> <email> <password> [client id] [secret]
    local a=("Which ones may open it?" "$1" "Address (https" "$2" "Email:" "$3" "Master password:" "$4" "client_id" "${5:-}")
    [[ -n ${5:-} ]] && a+=("client_secret:" "$6")
    tty_run "hh-host allow $J" "${a[@]}" "Type the job's name" "$J"
}
val() { awk -v s="[$1]" -v k="$2" '/^\[/ { on = ($0 == s) } on && index($0, k " = ") == 1 { print substr($0, length(k) + 4) }' "$RES"; }
bw_() { BITWARDENCLI_APPDATA_DIR=$W/bw NODE_EXTRA_CA_CERTS=$W/v/cert.pem timeout 40 "$W/p/bw" "$@" < /dev/null; }

# A made-up account: what the web vault does in the browser when someone signs up, with openssl.
kdf() { openssl kdf -binary -keylen 32 -kdfopt digest:SHA256 -kdfopt "hexpass:$1" -kdfopt "hexsalt:$2" -kdfopt "iter:$3" PBKDF2 | hex; }
hex() { od -An -v -tx1 | tr -d ' \n'; }
raw() { local h; IFS= read -r h || :; printf '%b' "$(sed 's/../\\x&/g' <<<"$h")"; }
mac() { openssl dgst -sha256 -mac HMAC -macopt "hexkey:$1" -binary | hex; }
seal() { # seal <enc key> <mac key> <file>
    local iv ct; iv=$(openssl rand -hex 16); ct=$(openssl enc -aes-256-cbc -K "$1" -iv "$iv" -in "$3" | hex)
    printf '2.%s|%s|%s' "$(printf %s "$iv" | raw | base64 -w0)" "$(printf %s "$ct" | raw | base64 -w0)" "$(printf %s "$iv$ct" | raw | mac "$2" | raw | base64 -w0)"
}
sign_up() { # sign_up <email> <password>
    local mk h token
    mk=$(kdf "$(printf %s "$2" | hex)" "$(printf %s "$1" | hex)" 600000); h=$(kdf "$mk" "$(printf %s "$2" | hex)" 1 | raw | base64 -w0)
    openssl rand 64 > "$W/uk"; openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 2>/dev/null | openssl pkcs8 -topk8 -nocrypt -outform DER -out "$W/rsa"
    token=$(curl -sS --cacert "$W/v/cert.pem" -H 'Content-Type: application/json' -d "{\"email\":\"$1\",\"name\":\"t\"}" $ADDR/identity/accounts/register/send-verification-email); token=${token//\"/}
    printf '{"email":"%s","name":"t","masterPasswordHash":"%s","masterPasswordHint":null,"key":"%s","kdf":0,"kdfIterations":600000,"emailVerificationToken":"%s","keys":{"publicKey":"%s","encryptedPrivateKey":"%s"}}' \
        "$1" "$h" "$(seal "$(printf 'enc\001' | mac "$mk")" "$(printf 'mac\001' | mac "$mk")" "$W/uk")" "$token" \
        "$(openssl pkey -inform DER -in "$W/rsa" -pubout -outform DER | base64 -w0)" "$(seal "$(head -c 32 "$W/uk" | hex)" "$(tail -c 32 "$W/uk" | hex)" "$W/rsa")" > "$W/body"
    curl -sS -o "$W/answer" -w '%{http_code}' --cacert "$W/v/cert.pem" -H 'Content-Type: application/json' -d @"$W/body" $ADDR/identity/accounts/register/finish
}

echo "== getting ready"
docker rm -f vaultwarden homelab-helper > /dev/null 2>&1
rm -rf /mnt/user/appdata/homelab-helper /var/local/homelab-helper /boot/config/homelab-helper /mnt/user/system/homelab-helper-host /tmp/hh-export-test   # an earlier run of this test
mkdir -p /boot/config/plugins/dynamix /mnt/user/system "$APP/host-jobs" $W/{v,p,bw} $X
[[ -n ${HH_CACHE:-} ]] && cp "$HH_CACHE"/{bw.zip,age.tar.gz} $X/
echo 'version="7.2.0"' > /etc/unraid-version
printf '#!/bin/bash\ncat /boot/config/plugins/dynamix/*.cron > /tmp/crontab-now 2>/dev/null || : > /tmp/crontab-now\n' > /usr/local/sbin/update_cron; chmod 755 /usr/local/sbin/update_cron
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -keyout $W/v/key.pem -out $W/v/cert.pem -subj /CN=localhost -addext subjectAltName=DNS:localhost 2>/dev/null
docker pull -q busybox > /dev/null; docker tag busybox homelab-helper:test
helper() { docker rm -f homelab-helper > /dev/null 2>&1; docker run -d --name homelab-helper -e PUID=99 -e PGID=100 -v "$APP:/config" -v /boot:/host/boot:ro -v $LIVE/results:/host/jobs:ro "$@" homelab-helper:test sleep 99999 > /dev/null; }
mkdir -p $LIVE/results; helper
docker run -d --name vaultwarden -p 127.0.0.1:8124:80 -e 'ROCKET_TLS={certs="/data/cert.pem",key="/data/key.pem"}' -e DOMAIN=$ADDR -v $W/v:/data vaultwarden/server:latest > /dev/null; sleep 5
cp $W/v/cert.pem $X/ca.pem
ok "a made-up account" '[[ $(sign_up $MAIL "$PW") == 200 ]]'
ok "and an empty one" '[[ $(sign_up empty@example.com "$PW") == 200 ]]'
tty_run "bash $S install" "Type yes" yes > /dev/null
[[ -f $X/bw.zip ]] || curl -fsSL -o $X/bw.zip "$(sed -n 's/^BW_URL=//p' "$S")"
[[ -f $X/age.tar.gz ]] || curl -fsSL -o $X/age.tar.gz "$(sed -n 's/^AGE_URL=//p' "$S")"
unzip -qo $X/bw.zip bw -d $W/p; tar -xzf $X/age.tar.gz -C $W/p
for i in 1 2 3; do $W/p/age/age-keygen -o $W/k$i 2>/dev/null; $W/p/age/age-keygen -y $W/k$i; done > $W/pub
echo "RECOVERY_KEYS=$(paste -sd' ' $W/pub)" > "$APP/helper.conf"; chown -R 99:100 "$APP"
{ printf '{"encrypted":false,"folders":[],"items":['
  for i in 1 2 3 4 5; do printf '{"type":1,"name":"Site %s","reprompt":0,"login":{"username":"user%s","password":"READABLE-secret-%s","uris":[{"uri":"https://site%s.example.com"}]}},' $i $i $i $i; done
  printf '{"type":3,"name":"A card","reprompt":0,"card":{"cardholderName":"T","brand":"Visa","number":"4111111111111111","expMonth":"1","expYear":"2031","code":"123"}}]}'; } > $W/items.json
printf '{"stateVersion":87,"global_environment_environment":{"region":"Self-hosted","urls":{"base":"%s"}}}\n' $ADDR > $W/bw/data.json
BW_SESSION=$(PW=$PW bw_ login $MAIL --passwordenv PW --raw 2>/dev/null); export BW_SESSION
bw_ import bitwardenjson $W/items.json > /dev/null 2>&1; ok "six made-up entries in the vault" '[[ $(bw_ list items | grep -o "\"reprompt\"" | wc -l) == 6 ]]'
unset BW_SESSION; rm -f $W/items.json

echo "== switching it on"
none() { [[ $(val $J allowed) == no && ! -e $X/login.age && ! -e $KEYDIR && -z $(ls $LIVE/results/exports) ]]; }   # nothing left behind
out=$(allow all http://localhost:8124 "" ""); ok "a plain http address is refused" '[[ $out == *"must start with https"* ]] && none'
out=$(allow 7 "" "" ""); ok "a key number that is not there is refused" '[[ $out == *"not a choice"* ]] && none'
out=$(allow all $ADDR $MAIL "wrong password"); ok "a wrong password is said, and nothing stays behind" '[[ $out == *"signing in failed"* ]] && none'
out=$(allow all $ADDR empty@example.com "$PW"); ok "an empty vault is not called a good export" '[[ $out == *"export was empty"* ]] && none'
helper -v /mnt/user:/host/user:ro; out=$(tty_run "hh-host allow $J"); ok "refused while the helper can see the unlocking key" '[[ $out == *"could unlock the saved password"* ]] && none'
helper -v /mnt/disk1/system:/host/x:ro; out=$(tty_run "hh-host allow $J"); ok "also through one disk instead of the share" '[[ $out == *"could unlock the saved password"* ]] && none'
helper; out=$(allow "1 2" $ADDR $MAIL "$PW"); ok "switched on, for two of the three keys" '[[ $out == *"It works: 6 entries, encrypted for 2 recovery"* && $(val $J allowed) == yes ]]'
ok "the password is not shown when it is typed" '[[ $out != *"$PW"* ]]'

echo "== the files"
HH_HOST_SETTLE=0 hh-host tick; E=$LIVE/results/exports
ok "a round makes it too" '[[ $(val $J result) == ok && $(ls $E | wc -l) == 2 ]]'
for i in 1 2; do ok "key $i opens both" '$W/p/age/age -d -i $W/k$i $E/*.csv.age | grep -q READABLE-secret-5 && $W/p/age/age -d -i $W/k$i $E/*.json.age | grep -q 4111111111111111'; done
ok "key 3, not chosen, does not" '! $W/p/age/age -d -i $W/k3 $E/*.csv.age > /dev/null 2>&1'
ok "the helper can read them and not change them" 'docker exec -u 99:100 homelab-helper sh -c "cat /host/jobs/exports/*.age > /dev/null" && ! docker exec homelab-helper sh -c "rm -f /host/jobs/exports/*.age" 2>/dev/null'
leaks() { grep -rlaF --exclude-dir=.local -e READABLE-secret -e 4111111111111111 -e "$PW" /boot /mnt/user /var/local /tmp /var/log /root 2>/dev/null | grep -v -e "^$W/tty$" -e "^$PWD/" -e '^/tmp/bwt/' -e '^/root/.claude' ; }
ok "nothing readable on the disk, in results or in logs" 'found=$(leaks); echo -n "$found" | head -5; [[ -z $found ]]'
ok "the programs and their work folder are gone" '[[ ! -e $LIVE/private/bw && ! -e $LIVE/private/programs && -z $(ls $LIVE/private/export.* 2>/dev/null) ]]'

echo "== when things go wrong"
( while :; do for p in $(pgrep -x bw); do tr "\0" " " < /proc/$p/cmdline 2>/dev/null; echo; done; sleep 0.05; done > $W/seen ) & spy=$!
hh-host run $J > /dev/null 2>&1; kill $spy; ok "no password on a command line" '[[ -s $W/seen ]] && ! grep -qF -e "$PW" $W/seen'
rm -f $W/seen; first=$(ls $E)
echo 100 > $X/last-count; out=$(hh-host run $J 2>&1); ok "far fewer entries than before is not kept" '[[ $out == *"only 6 entries, and there were 100"* && $(ls $E) == "$first" ]]'
printf '[%s]\nname = accept-smaller\n' $J > "$APP/host-jobs/request.conf"; out=$(hh-host run $J 2>&1); ok "the helper can't wave that through" '[[ $out == *failed* ]]'
rm -f "$APP/host-jobs/request.conf"
out=$(hh-host run $J smaller 2>&1); ok "the owner can" '[[ $out == *"OK: 6 entries"* ]]'
sed -i "s/^RECOVERY_KEYS=.*/RECOVERY_KEYS=$(sed -n 3p $W/pub)/" "$APP/helper.conf"; hh-host run $J > /dev/null 2>&1; ok "a key added in the helper later opens nothing" '! $W/p/age/age -d -i $W/k3 $E/*.csv.age > /dev/null 2>&1'
helper -v /mnt/user:/host/user:ro; out=$(hh-host run $J 2>&1); ok "stops when the helper gets to see the unlocking key" '[[ $out == *"can now see"* ]]'; helper
echo x >> $X/bw.zip; out=$(BW_TEST=1 https_proxy=http://127.0.0.1:1 hh-host run $J 2>&1); ok "a changed program is not started" '[[ $out == *"could not download"* ]]'
[[ -n ${HH_CACHE:-} ]] && cp "$HH_CACHE/bw.zip" $X/
first=$(ls $E); docker stop -t 2 vaultwarden > /dev/null; out=$(hh-host run $J 2>&1); ok "Vaultwarden down: said, and the last good file stays" '[[ $out == *"signing in failed"* && $(ls $E) == "$first" && $(val $J result) == failed ]]'
out=$(hh-host stop $J); ok "stop deletes the login, its key and the files here" 'none'
tty_run "hh-host remove" "yes" yes > /dev/null
docker rm -f vaultwarden homelab-helper > /dev/null
echo; echo "$pass ok, $fail failed"; [[ $fail -eq 0 ]]
