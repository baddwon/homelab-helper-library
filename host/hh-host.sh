#!/bin/bash
# hh-host: the few jobs Homelab Helper needs the server itself to run. Optional, and off until you install it.
#
# The helper has no access to Docker and can't change this file. It can only write a list of wishes (which job, which
# container, what time, how many copies), and this script decides: it runs only the jobs in the menu below that YOU
# allowed on the server, reads every wish as plain text, and refuses anything odd.
#
#   hh-host install                 set it up (shows what it adds, asks first)
#   hh-host allow <job> [<name>]    switch a job on (shows exactly what it does, asks first)
#   hh-host stop <job>              switch it off
#   hh-host run <job>               run it now and show the result
#   hh-host try vaultwarden-backup  prove the newest copy: start a second Vaultwarden from it, without a network
#   hh-host status                  what is allowed, what ran, what is next
#   hh-host update / undo           a newer version of this script (shows every changed line) / the one before
#   hh-host remove                  take all of it away (your copies stay)
#
# A timer starts "hh-host tick" every 5 minutes. Nothing listens and no port is opened.
# Home: https://github.com/baddwon/homelab-helper-library/tree/main/host
VERSION=1
SOURCE_URL=https://raw.githubusercontent.com/baddwon/homelab-helper-library/main/host/hh-host.sh

set -uo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C HOME=/root
unset DOCKER_HOST DOCKER_CONTEXT DOCKER_CONFIG CDPATH
umask 077
ulimit -c 0   # no crash dumps

# ---- where things are, per platform ----------------------------------------------------------------------------
# KEEP survives a reboot. LIVE may be memory. The helper sees LIVE/results read-only (and, on Unraid, KEEP too).
if [[ -e /etc/unraid-version ]]; then
    PLATFORM=unraid KEEP=/boot/config/homelab-helper LIVE=/var/local/homelab-helper
    TIMER=/boot/config/plugins/dynamix/homelab-helper.cron LOGIN_KEY_DIR=/mnt/user/system/homelab-helper-host
else
    PLATFORM=linux KEEP=/etc/homelab-helper LIVE=/var/lib/homelab-helper
    TIMER=/etc/cron.d/homelab-helper LOGIN_KEY_DIR=/root/.homelab-helper-host
fi
COMMAND=/usr/local/sbin/hh-host
RESULTS=$LIVE/results PRIVATE=$LIVE/private STATE=$LIVE/state
SELF=$KEEP/hh-host.sh EXPORT=$KEEP/readable-export

say()  { printf '%s\n' "$*"; }
die()  { printf 'hh-host: %s\n' "$*" >&2; exit 1; }
# Text from a container or a download is shown without control characters, and never longer than needed.
clean() { tr -cd '\11\12\40-\176' | head -c "${1:-300}"; }
one()   { tr '\n\t' '  ' | clean "${1:-300}" | sed 's/ *$//'; }
now()   { date +%s; }
stamp() { date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }
is_number() { [[ $1 =~ ^[0-9]{1,12}$ ]]; }
ask()   { local a; printf '%s ' "$1" > /dev/tty && IFS= read -r a < /dev/tty && [[ $a == "$2" ]]; }

put() { # put <file> [mode]: replace a file in one step, from standard input
    local f=$1 t; t=$(mktemp "$f.new.XXXXXX") || return 1
    if cat > "$t" && chmod "${2:-600}" "$t" && mv -f "$t" "$f"; then return 0; fi
    rm -f "$t"; return 1
}
get() { # get <file> <key> [<section>]: one value from a "key = value" file of our own
    [[ -f $1 ]] || return 0
    awk -v k="$2" -v s="${3:-}" '/^\[/ { cur = substr($0, 2, length($0) - 2); next }
        cur == s && index($0, k " = ") == 1 { print substr($0, length(k) + 4); exit }' "$1"
}
state() { get "$STATE/$1" "$2"; }   # what is remembered about a job (in memory on Unraid)
set_state() { # set_state <job> <key> <value>
    { [[ -f $STATE/$1 ]] && grep -v "^$2 = " "$STATE/$1"; printf '%s = %s\n' "$2" "$(one 300 <<<"$3")"; } | put "$STATE/$1"
}

folders() {
    local d
    for d in "$LIVE" "$RESULTS" "$RESULTS/exports"; do mkdir -p "$d" && chmod 755 "$d" || return 1; done
    for d in "$PRIVATE" "$STATE"; do mkdir -p "$d" && chmod 700 "$d" || return 1; done
}

# ---- the menu --------------------------------------------------------------------------------------------------
# Each job sits between its two marker lines. Allowing a job records a fingerprint of the text between them; when an
# update changes that text, the job stays off until it is allowed again.
JOBS="vaultwarden-backup vaultwarden-readable-export"
is_job() { [[ $1 =~ ^[a-z-]{1,40}$ && " $JOBS " == *" $1 "* ]]; }
job_text() { sed -n "/^#>> job $1\$/,/^#<< job $1\$/p" "$2"; }
fingerprint() { job_text "$1" "$2" | sha256sum | cut -d' ' -f1; }
allowed() { # yes, no, or changed
    local f; f=$(get "$KEEP/allowed.conf" fingerprint "$1")
    if [[ -z $f ]]; then echo no; elif [[ $f == "$(fingerprint "$1" "$SELF")" ]]; then echo yes; else echo changed; fi
}

# find_container <name> <image pattern>: sets CID (its id) only for a running container made from that image.
find_container() {
    local out img run
    CID=''
    [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,62}$ ]] || { WHY="that is not a container name"; return 1; }
    out=$(timeout 30 docker container inspect -f '{{.Id}} {{.State.Running}} {{.Config.Image}}' -- "$1" 2>/dev/null) || { WHY="there is no container called $1"; return 1; }
    read -r CID run img <<<"$out"
    [[ $CID =~ ^[0-9a-f]{64}$ ]] || { CID=''; WHY="Docker gave no usable answer about $1"; return 1; }
    [[ $img =~ $2 ]] || { CID=''; WHY="$1 is not made from the expected image"; return 1; }
    [[ $run == true ]] || { CID=''; WHY="$1 is not running"; return 1; }
}
inside() { timeout "${LIMIT:-60}" docker exec "$CID" "$@" < /dev/null; }   # one program inside the container, no shell

VAULT_IMAGE='^((docker\.io/)?vaultwarden/server|ghcr\.io/dani-garcia/vaultwarden|quay\.io/vaultwarden/server)([:@][A-Za-z0-9_.:@-]+)?$'
COPY_NAME='db_[0-9]{8}_[0-9]{6}\.sqlite3'

#>> job vaultwarden-backup
# WHAT: Vaultwarden makes a clean copy of its own database (it keeps running), in db-copies in its data folder.
# RUNS: docker exec <vaultwarden> /vaultwarden backup, then mkdir, mv, ls, rm on its own copies, all INSIDE that container.
# CHANGES: adds one file a run; removes only its own copies in db-copies beyond the number you keep, never the newest.
# Every file step runs inside the container, never on the server: a link planted in the data folder by someone who
# broke into Vaultwarden then leads nowhere outside that container.
job_vaultwarden_backup() { # <container> <keep>
    local said path dir file size free have old n=0
    find_container "$1" "$VAULT_IMAGE" || return 1
    size=$(inside stat -c %s /data/db.sqlite3 2>/dev/null | head -c 20); is_number "$size" || size=0
    free=$(inside df -Pk /data 2>/dev/null | awk 'NR == 2 { print $4 }' | head -c 20)
    is_number "$free" || { WHY="the free space in its data folder can't be read"; return 1; }
    ((free * 1024 > size * 3 + 52428800)) || { WHY="not enough free space for a copy"; return 1; }
    said=$(LIMIT=900 inside /vaultwarden backup 2>&1 | clean 20000) || { WHY="its backup command failed (it needs Vaultwarden 1.32.1 or newer, with SQLite): $(tail -n 1 <<<"$said" | one 200)"; return 1; }
    said=$(tail -n 1 <<<"$said")
    WHY="its backup command gave an unexpected answer"
    [[ $said =~ ^Backup\ to\ \'([A-Za-z0-9/_][A-Za-z0-9/_.-]{0,200})/($COPY_NAME)\'\ was\ successful$ ]] || return 1
    dir=${BASH_REMATCH[1]} file=${BASH_REMATCH[2]} path=${BASH_REMATCH[1]}/${BASH_REMATCH[2]}
    [[ $dir != *..* ]] || return 1
    size=$(inside stat -c %s "$path" | head -c 20); is_number "$size" && ((size > 4096)) || { WHY="the copy is empty"; return 1; }
    [[ $(inside head -c 15 "$path" | tr -d '\0') == "SQLite format 3" ]] || { WHY="the copy is not a whole database"; return 1; }
    inside mkdir -p "$dir/db-copies" && inside mv -n "$path" "$dir/db-copies/$file" || { WHY="the copy could not be moved into db-copies"; return 1; }
    have=$(inside ls -1 "$dir/db-copies" | head -c 200000 | grep -xE "$COPY_NAME" | sort -r)
    [[ $'\n'$have$'\n' == *$'\n'$file$'\n'* ]] || { WHY="the copy did not arrive in db-copies"; return 1; }
    while IFS= read -r old; do
        ((++n > $2)) || continue
        [[ $old != "$file" ]] && inside rm -f "$dir/db-copies/$old"
    done <<<"$have"
    COPIES=$((n > $2 ? $2 : n)) NEWEST=$file INSIDE_DIR=$dir/db-copies
    WHY="made $file ($((size / 1024)) KB)"
}
#<< job vaultwarden-backup

#>> job vaultwarden-readable-export
# WHAT: a list of every password in ONE account, for the worst case: readable with a recovery key alone, without any
#       Vaultwarden or Bitwarden. A CSV for a spreadsheet, and a JSON text file that also has cards and identities.
# RUNS: Bitwarden's own program (bw), signed in to your own Vaultwarden address, straight into age. The readable text
#       goes from one program to the other and is never written to a disk.
# NEEDS: your master password, saved encrypted on this server. Its unlocking key is kept in another place.
# CHANGES: writes only encrypted files, for the helper to pick up. Nothing in Vaultwarden changes.
# KNOW THIS: anyone with an encrypted file and one of its recovery keys can read every password in it, and someone
#       with full control of this server could get into the vault.
# The recovery keys are fixed here when you allow the job, so a broken-into helper can't add its own.
job_vaultwarden_readable_export() {
    local k rc count lines before when args=() bw=$PRIVATE/bw f=$PRIVATE/export
    WHY="no recovery key is set"
    while IFS= read -r k; do [[ $k =~ ^age1[0-9a-z]{58,3000}$ ]] && args+=(-r "$k"); done < "$EXPORT/keys.txt"
    ((${#args[@]})) || return 1
    programs && unlock_login || return 1
    export_leftovers_away
    WHY="no folder to work in"
    mkdir -p "$bw" && chmod 700 "$bw" || return 1
    # The address is written down before the first start, so bw never talks to bitwarden.com.
    printf '{"stateVersion":87,"global_applicationId_appId":"%s","global_environment_environment":{"region":"Self-hosted","urls":{"base":"%s"}}}\n' \
        "$(cat "$EXPORT/device-id")" "$L_URL" > "$bw/data.json"
    when=$(date -u +%Y-%m-%d_%H%M%S)
    (
        export BITWARDENCLI_APPDATA_DIR=$bw BW_PASSWORD=$L_PASSWORD BW_NOINTERACTION=true
        [[ -f $EXPORT/ca.pem ]] && export NODE_EXTRA_CA_CERTS=$EXPORT/ca.pem
        if [[ -n $L_ID ]]; then
            BW_CLIENTID=$L_ID BW_CLIENTSECRET=$L_SECRET timeout 120 "$BW" login --apikey > /dev/null || exit 10
            BW_SESSION=$(timeout 120 "$BW" unlock --passwordenv BW_PASSWORD --raw) || exit 10
        else
            BW_SESSION=$(timeout 120 "$BW" login "$L_EMAIL" --passwordenv BW_PASSWORD --raw) || exit 10
        fi
        [[ -n $BW_SESSION ]] || exit 10
        export BW_SESSION; unset BW_PASSWORD
        timeout 300 "$BW" sync > /dev/null || exit 11
        # awk passes every line on and counts the entries: a failed export must never look like a good file.
        timeout 300 "$BW" export --raw --format json | awk -v c="$f.count" '/^ *"reprompt": / { n++ } { print } END { print n + 0 > c }' | "$AGE" "${args[@]}" -o "$f.json.age" || exit 12
        timeout 300 "$BW" export --raw --format csv | awk -v c="$f.lines" '{ print } END { print NR > c }' | "$AGE" "${args[@]}" -o "$f.csv.age" || exit 12
    ) > /dev/null 2>&1 < /dev/null
    rc=$?
    BITWARDENCLI_APPDATA_DIR=$bw timeout 60 "$BW" logout > /dev/null 2>&1 < /dev/null
    L_PASSWORD='' L_SECRET=''
    count=$(cat "$f.count" 2>/dev/null) lines=$(cat "$f.lines" 2>/dev/null)
    before=$(cat "$EXPORT/last-count" 2>/dev/null); is_number "$before" || before=0
    case $rc in
        0) WHY='' ;;
        10) WHY="signing in failed (wrong password, two-step login without an API key, or the address does not answer)" ;;
        11) WHY="signed in, but the vault could not be fetched" ;;
        *) WHY="the export failed" ;;
    esac
    if [[ -z $WHY ]]; then
        if ! is_number "$count" || ! is_number "$lines"; then WHY="the export could not be counted"
        elif ((count == 0 || lines == 0)) || [[ ! -s $f.json.age || ! -s $f.csv.age ]]; then WHY="the export was empty"
        elif ((count * 2 < before)) && [[ $SMALLER != yes ]]; then
            WHY="only $count entries, and there were $before before, so it was not kept. If that is right: hh-host run vaultwarden-readable-export smaller"
        fi
    fi
    [[ -z $WHY ]] || { export_leftovers_away; return 1; }
    [[ $count == "$before" ]] || put "$EXPORT/last-count" <<<"$count"
    for k in csv json; do
        chmod 644 "$f.$k.age" && mv -f "$f.$k.age" "$RESULTS/exports/vaultwarden-$when.$k.age" || { WHY="the encrypted files could not be put in place"; return 1; }
    done
    for k in "$RESULTS"/exports/vaultwarden-*.age; do   # only the newest stays here: the helper keeps the older ones
        [[ $k == *"/vaultwarden-$when."* ]] || rm -f "$k"
    done
    export_leftovers_away
    COPIES=1 NEWEST=vaultwarden-$when WHY="$count entries, encrypted for $((${#args[@]} / 2)) recovery key(s)"
}
#<< job vaultwarden-readable-export

# ---- what the readable export needs ----------------------------------------------------------------------------
# Two programs, each from its own maker's release page, in one fixed version with a fixed fingerprint. The packed
# files stay in KEEP; they are checked and unpacked into LIVE for each run, because Unraid's flash can't run programs.
BW_URL=https://github.com/bitwarden/clients/releases/download/cli-v2026.11.2/bw-oss-linux-2026.11.2.zip
BW_SUM=c03ed7f6612a39e9850b53db9154358e301679a162b06f31acd428be3fa6bd88
AGE_URL=https://github.com/FiloSottile/age/releases/download/v1.3.1/age-v1.3.1-linux-amd64.tar.gz
AGE_SUM=bdc69c09cbdd6cf8b1f333d372a1f58247b3a33146406333e30c0f26e8f51377
SMALLER=no   # only the owner's own command sets this
sum_of() { sha256sum "$1" 2>/dev/null | cut -d' ' -f1; }
fetch() { # fetch <url> <sha256> <file>
    [[ $(sum_of "$3") == "$2" ]] && return 0
    curl -fsSL --proto '=https' --proto-redir '=https' --max-time 600 -o "$3.part" "$1" || { rm -f "$3.part"; WHY="could not download ${1##*/}"; return 1; }
    [[ $(sum_of "$3.part") == "$2" ]] || { rm -f "$3.part"; WHY="the download of ${1##*/} is not the expected file"; return 1; }
    mv -f "$3.part" "$3"
}
programs() {
    local p=$PRIVATE/programs
    BW=$p/bw AGE=$p/age/age KEYGEN=$p/age/age-keygen
    [[ $(uname -m) == x86_64 ]] || { WHY="this job only has programs for 64-bit Intel and AMD servers"; return 1; }
    WHY="no folder for the programs"
    mkdir -p "$EXPORT" "$p" || return 1
    fetch "$BW_URL" "$BW_SUM" "$EXPORT/bw.zip" && fetch "$AGE_URL" "$AGE_SUM" "$EXPORT/age.tar.gz" || return 1
    [[ -x $AGE && -x $KEYGEN ]] || tar -xzf "$EXPORT/age.tar.gz" --no-same-owner -C "$p" age/age age/age-keygen || { WHY="age could not be unpacked"; return 1; }
    [[ -x $BW ]] || { unzip -qo "$EXPORT/bw.zip" bw -d "$p" && chmod 700 "$BW"; } || { WHY="Bitwarden's program could not be unpacked"; return 1; }
}
programs_away() { rm -rf "${PRIVATE:?}/programs"; }   # they take 160 MB, of memory on Unraid
export_leftovers_away() { rm -rf "${PRIVATE:?}/bw"; rm -f "${PRIVATE:?}"/export.*; }
unlock_login() { # sets L_URL L_EMAIL L_PASSWORD L_ID L_SECRET
    L_URL='' L_PASSWORD=''
    if seen_by_helper "$LOGIN_KEY_DIR"; then WHY="the helper's container can now see $LOGIN_KEY_DIR, so the saved password is not used. Take that folder out of its template"; return 1; fi
    WHY="the saved login can't be unlocked"
    own_dir "$LOGIN_KEY_DIR" || return 1
    # Through a pipe: a here-string can be a file on the disk in older versions of bash.
    { IFS= read -r L_URL; IFS= read -r L_EMAIL; IFS= read -r L_PASSWORD; IFS= read -r L_ID; IFS= read -r L_SECRET; } \
        < <("$AGE" -d -i "$LOGIN_KEY_DIR/key.txt" "$EXPORT/login.age" 2>/dev/null)
    [[ -n $L_URL && -n $L_PASSWORD ]]
}
own_dir() { [[ -d $1 && ! -L $1 && $(stat -c '%u %a' "$1") == "0 700" ]]; }   # a real folder, root's, closed to others

# seen_by_helper <folder>: does the helper's container map a folder that holds it? One share shows under /mnt/user and
# under each pool, so on Unraid /mnt/<pool>/x counts as /mnt/user/x. When Docker can't tell, the answer is yes.
seen_by_helper() {
    local want src mounts
    mounts=$(timeout 30 docker container inspect -f '{{range .Mounts}}{{.Source}}{{"\n"}}{{end}}' -- "$(get "$KEEP/settings.conf" helper)" 2>/dev/null) || return 0
    want=$(same_place "$1")
    while IFS= read -r src; do
        [[ -n $src ]] || continue
        src=$(same_place "$src")
        [[ $src == / || $want == "$src" || $want == "$src"/* || $src == "$want"/* ]] && return 0
    done <<<"$mounts"
    return 1
}
same_place() { if [[ $PLATFORM == unraid ]]; then sed -E 's#^/mnt/[^/]+(/|$)#/mnt/user\1#; s#/$##' <<<"$1"; else printf '%s\n' "$1"; fi; }

# ---- the request list ------------------------------------------------------------------------------------------
# The helper can write this file, so it is treated as hostile: read as the helper's own user (never as root), without
# following a link, with a size and a time limit; every line must match exactly; nothing in it is ever run or repeated.
declare -A REQ=()
WHY='' REQUESTS=''
read_requests() { # read_requests [last]: sets REQ[<job>.<word>]. 0 = fine, 1 = refused (WHY), 2 = there is no list
    local raw line n=0 sec='' k v uid gid file
    REQ=()
    file=$(get "$KEEP/settings.conf" requests) uid=$(get "$KEEP/settings.conf" uid) gid=$(get "$KEEP/settings.conf" gid)
    [[ -n $file && $uid =~ ^[1-9][0-9]{0,8}$ && $gid =~ ^[1-9][0-9]{0,8}$ ]] || { WHY="settings.conf is not complete"; return 1; }
    [[ ${1:-} == last ]] && file=$KEEP/last-good-requests.conf uid=0 gid=0
    [[ -e $file || -L $file ]] || return 2
    raw=$(timeout 10 setpriv --reuid="$uid" --regid="$gid" --clear-groups --no-new-privs \
        dd if="$file" iflag=nofollow,nonblock,fullblock bs=4097 count=1 2>/dev/null | tr '\0' '\1') || { WHY="the request list can't be read"; return 1; }
    ((${#raw} <= 4096)) || { WHY="the request list is too long"; return 1; }
    while IFS= read -r line; do
        n=$((n + 1))
        WHY="line $n of the request list is not understood"
        [[ -z $line || $line =~ ^#[\ -~]*$ ]] && continue
        if [[ $line =~ ^\[([a-z-]{1,40})\]$ ]]; then sec=${BASH_REMATCH[1]}; continue; fi
        [[ -n $sec && $line =~ ^(name|when|keep|run-now)\ =\ ([A-Za-z0-9:_.\ -]{1,64})$ ]] || return 1
        k=${BASH_REMATCH[1]} v=${BASH_REMATCH[2]}
        case $k in
            name) [[ $v =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,62}$ ]] || return 1 ;;
            when) [[ $v =~ ^daily\ ([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || return 1 ;;
            keep) [[ $v =~ ^[2-7]$ ]] || return 1 ;;
            run-now) [[ $v =~ ^[1-9][0-9]{0,8}$ ]] || return 1 ;;
        esac
        is_job "$sec" && REQ[$sec.$k]=$v   # a job this version does not know is left alone
    done <<<"$raw"
    WHY=''
    [[ -n $sec ]] || return 2
    [[ ${1:-} == last ]] && return 0
    # Kept for the day the list is spoiled or gone. At most one write an hour: this may be a flash drive.
    if [[ $raw != "$(cat "$KEEP/last-good-requests.conf" 2>/dev/null)" && -z $(find "$KEEP/last-good-requests.conf" -mmin -60 2>/dev/null) ]]; then
        put "$KEEP/last-good-requests.conf" <<<"$raw"
    fi
    return 0
}
load_requests() { # sets REQ, and REQUESTS (what to say about the list)
    local rc why
    read_requests; rc=$? why=$WHY
    case $rc in 0) REQUESTS=ok; return ;; 2) why="there is no request list" ;; esac
    if read_requests last; then REQUESTS="$why; using the last good one"; else REQ=(); REQUESTS="$why; using the standard times"; fi
}
wish() { # wish <job> <name|when|keep|run-now>
    local v=${REQ[$1.$2]:-}
    [[ -n $v ]] || case $2 in
        name) v=$(get "$KEEP/allowed.conf" name "$1") ;;
        when) if [[ $1 == vaultwarden-backup ]]; then v="daily 03:00"; else v="daily 03:20"; fi ;;
        keep) v=3 ;;
    esac
    printf '%s' "$v"
}

# ---- running ---------------------------------------------------------------------------------------------------
last_due() { # last_due <"daily HH:MM">: the newest moment it should have run, in seconds
    local t h=${1#daily }
    t=$(date -d "today $h" +%s 2>/dev/null) || t=$(date -d "today 12:00" +%s)   # a time the clock change skipped
    ((t <= $(now))) || t=$(date -d "yesterday $h" +%s 2>/dev/null) || t=$(($(now) - 86400))
    printf '%s' "$t"
}
runs_today() { local r; r=$(state "$1" runs); if [[ ${r%% *} == "$(date +%F)" ]] && is_number "${r##* }"; then echo "${r##* }"; else echo 0; fi; }
run_job() { # runs one job and remembers how it went
    local rc fails
    set_state "$1" runs "$(date +%F) $(($(runs_today "$1") + 1))"; set_state "$1" last-try "$(now)"
    WHY='' COPIES='' NEWEST='' INSIDE_DIR=''
    case $1 in
        vaultwarden-backup) job_vaultwarden_backup "$(wish "$1" name)" "$(wish "$1" keep)"; rc=$? ;;
        vaultwarden-readable-export) job_vaultwarden_readable_export; rc=$?; programs_away ;;
        *) return 1 ;;
    esac
    fails=$(state "$1" fails); is_number "$fails" || fails=0
    if ((rc == 0)); then
        set_state "$1" result ok; set_state "$1" last-ok "$(now)"; set_state "$1" fails 0
        set_state "$1" copies "$COPIES"; set_state "$1" newest "$NEWEST"
        [[ -z $INSIDE_DIR ]] || set_state "$1" folder "$(on_server "$CID" "$INSIDE_DIR")"
    else
        set_state "$1" result failed; set_state "$1" fails $((fails + 1))
        ((fails > 0)) || notify "$1 failed" "$WHY"
    fi
    set_state "$1" why "$WHY"
    logger -t hh-host "$1: $(state "$1" result): $(one 200 <<<"$WHY")" 2>/dev/null
    return $rc
}
on_server() { # on_server <container id> <folder inside>: the same folder as the server names it (for the helper to look at)
    local src dst in=$2 best='' out=''
    [[ $in == /* ]] || in=/$in
    while IFS='|' read -r dst src; do
        [[ -n $dst && ( $in == "$dst" || $in == "$dst"/* ) && ${#dst} -gt ${#best} ]] && best=$dst out=$src${in#"$dst"}
    done < <(timeout 30 docker container inspect -f '{{range .Mounts}}{{.Destination}}|{{.Source}}{{"\n"}}{{end}}' -- "$1" 2>/dev/null)
    printf '%s' "$out"
}
notify() { # Unraid's own message, so a failure shows even when the helper is down or broken into
    local n=/usr/local/emhttp/webGui/scripts/notify
    [[ $PLATFORM == unraid && -x $n ]] && timeout 30 "$n" -e "Homelab Helper host jobs" -s "$1" -d "$(one 200 <<<"$2")" -i warning > /dev/null 2>&1
    return 0
}
due() { # due <job>: is it time? Answers yes, asked or no
    local last tries asked
    last=$(state "$1" last-ok); is_number "$last" || last=0
    tries=$(state "$1" last-try); is_number "$tries" || tries=0
    asked=$(wish "$1" run-now)
    if (($(runs_today "$1") >= 4)); then echo no   # however often it is asked for
    elif [[ -n $asked && $asked != "$(state "$1" run-now)" ]]; then echo asked
    elif ((last < $(last_due "$(wish "$1" when)") && $(now) - tries >= 3600)); then echo yes   # a failed one waits an hour
    else echo no; fi
}
tick() {
    local job d up asked
    folders || die "the folder $LIVE can't be made"
    exec 9> "$PRIVATE/lock"; flock -n 9 || return 0   # the last round is still busy
    install_command
    load_requests
    read -r up _ < /proc/uptime
    for job in $JOBS; do
        [[ $(allowed "$job") == yes ]] || continue
        asked=$(wish "$job" run-now)
        # After a restart nothing is remembered: an old "run now" is not a new one.
        [[ -f $STATE/$job ]] || set_state "$job" run-now "$asked"
        ((${up%.*} >= ${HH_HOST_SETTLE:-600})) || continue   # let the containers start first
        d=$(due "$job"); [[ $d == no ]] && continue
        [[ $d == asked ]] && set_state "$job" run-now "$asked"
        results   # "last seen" stays fresh during a long job
        run_job "$job"
    done
    results
}
results() { # what the helper may read
    local job s v
    {
        printf '# Written by hh-host. The helper reads this and can not change it.\n[host]\nversion = %s\nplatform = %s\nseen = %s\nscript = %s\nrequests = %s\n' \
            "$VERSION" "$PLATFORM" "$(stamp "$(now)")" "$(sum_of "$SELF")" "$REQUESTS"
        for job in $JOBS; do
            printf '\n[%s]\nallowed = %s\n' "$job" "$(allowed "$job")"
            [[ $(allowed "$job") == yes ]] || continue
            printf 'name = %s\nwhen = %s\nkeep = %s\n' "$(wish "$job" name)" "$(wish "$job" when)" "$(wish "$job" keep)"
            for s in result why copies newest folder fails run-now; do v=$(state "$job" $s); [[ -n $v ]] && printf '%s = %s\n' "$s" "$v"; done
            [[ $job == vaultwarden-readable-export && -s $EXPORT/keys.txt ]] &&
                printf 'opens-with = %s\n' "$(sed -nE 's/^age1.*(.{8})$/...\1/p' "$EXPORT/keys.txt" | paste -sd' ' | sed 's/ / or /g')"
            for s in last-try last-ok tried-ok; do v=$(state "$job" $s); is_number "$v" && printf '%s = %s\n' "$s" "$(stamp "$v")"; done
        done
    } | put "$RESULTS/status.conf" 644
}

# ---- the owner's commands --------------------------------------------------------------------------------------
need_root() { [[ $(id -u) -eq 0 ]] || die "run this as root"; }
need_installed() { need_root; [[ -f $SELF && -f $KEEP/settings.conf ]] || die "not installed yet: bash $0 install"; folders; }
install_command() { # a two-line starter; Unraid forgets it at every reboot, so each round puts it back
    [[ -x $COMMAND ]] && return 0
    printf '#!/bin/bash\nexec /bin/bash %q "$@"\n' "$SELF" | put "$COMMAND" 755
}
timer_on() {
    local about='# Homelab Helper host jobs: looks every 5 minutes whether a job is due'
    if [[ $PLATFORM == unraid ]]; then
        printf '%s\n*/5 * * * * /bin/bash %s tick > /dev/null 2>&1\n' "$about" "$SELF" | put "$TIMER" && update_cron
    else
        printf '%s\n*/5 * * * * root /bin/bash %s tick > /dev/null 2>&1\n' "$about" "$SELF" | put "$TIMER" 644
    fi
}
container_env() { docker container inspect -f '{{range .Config.Env}}{{println .}}{{end}}' -- "$1" | sed -n "s/^$2=//p" | head -1; }

cmd_install() {
    local c conf uid gid t miss='' from
    need_root
    [[ -f $0 ]] || die "save this script as a file first, then: bash <file> install"
    for t in docker setpriv flock timeout sha256sum awk sed dd stat find curl diff date mktemp realpath paste; do command -v $t > /dev/null || miss+=" $t"; done
    [[ -z $miss ]] || die "this server lacks:$miss"
    c=$(docker ps -a --format '{{.Names}} {{.Image}}' | awk '$2 ~ /(^|\/)homelab-helper([:@]|$)/ { print $1; exit }')
    [[ $c =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]] || die "the Homelab Helper container was not found. Install that first."
    conf=$(docker container inspect -f '{{range .Mounts}}{{if eq .Destination "/config"}}{{.Source}}{{end}}{{end}}' -- "$c")
    [[ $conf == /* && $conf != *$'\n'* && -d $conf ]] || die "the helper's Config folder was not found"
    uid=$(container_env "$c" PUID) gid=$(container_env "$c" PGID)
    uid=${uid:-99} gid=${gid:-100}
    [[ $uid =~ ^[1-9][0-9]{0,8}$ && $gid =~ ^[1-9][0-9]{0,8}$ ]] || die "the helper runs as root (PUID or PGID is 0). Give it a normal user first."
    say "Homelab Helper host jobs, version $VERSION. This adds to this server:"
    say "  $SELF  (this script, and what you allow)"
    say "  $TIMER  (a timer: every 5 minutes, as root)"
    say "  $COMMAND  (the command hh-host)"
    say "  $RESULTS  (what ran, for the helper to read)"
    say "It reads the helper's wishes from $conf/host-jobs/request.conf (as user $uid, never as root)."
    say "No job is switched on by this. Take it all away with: hh-host remove"
    ask "Type yes to install:" yes || die "nothing was changed"
    folders && mkdir -p "$KEEP" && chmod 700 "$KEEP" || die "the folders could not be made"
    from=$(realpath "$0")
    [[ $from == "$SELF" ]] || put "$SELF" < "$from" || die "the script could not be saved"
    printf 'helper = %s\nrequests = %s\nuid = %s\ngid = %s\n' "$c" "$conf/host-jobs/request.conf" "$uid" "$gid" | put "$KEEP/settings.conf" || die "the settings could not be saved"
    rm -f "$COMMAND"; install_command && timer_on || die "the timer could not be set"
    load_requests; results
    say "Installed. Next: hh-host allow vaultwarden-backup"
}

cmd_allow() {
    local job=${1:-} name=${2:-} was
    need_installed; is_job "$job" || die "the jobs are: $JOBS"
    was=$(allowed "$job")
    say "Job: $job"; say ""
    job_text "$job" "$SELF" | sed -n 's/^# \{0,1\}/  /p'; say ""
    say "The exact code: sed -n '/^#>> job $job\$/,/^#<< job $job\$/p' $SELF"; say ""
    if [[ $job == vaultwarden-backup ]]; then
        if [[ -z $name ]]; then
            name=$(docker ps --format '{{.Names}} {{.Image}}' | while read -r n i; do [[ $i =~ $VAULT_IMAGE ]] && echo "$n"; done)
            [[ -n $name ]] || die "no running Vaultwarden was found. If it has another image name, tell the project"
            [[ $name != *$'\n'* ]] || die "there is more than one Vaultwarden (${name//$'\n'/, }). Name the one you mean: hh-host allow $job <name>"
        fi
        find_container "$name" "$VAULT_IMAGE" || die "$WHY"
        say "Container: $name"
    else
        name=-
        exec 9> "$PRIVATE/lock"; flock -w 600 9 || die "another round is still busy"
        setup_export || { programs_away; export_leftovers_away; die "not switched on: ${WHY:-stopped}"; }
        programs_away
    fi
    if ! ask "Type the job's name to switch it on:" "$job"; then
        [[ $job == vaultwarden-readable-export && $was == no ]] && forget_export
        die "nothing was switched on"
    fi
    { without "$job"; printf '\n[%s]\nfingerprint = %s\nname = %s\nallowed-on = %s\n' "$job" "$(fingerprint "$job" "$SELF")" "$name" "$(date +%F)"; } | put "$KEEP/allowed.conf" || die "it could not be saved"
    load_requests; results
    say "Switched on. Run it once now: hh-host run $job"
}
without() { # allowed.conf without one job
    [[ -f $KEEP/allowed.conf ]] || { echo "# Jobs the owner allowed. Written by hh-host allow and stop."; return; }
    awk -v s="[$1]" '/^\[/ { skip = ($0 == s) } !skip' "$KEEP/allowed.conf" | cat -s
}

setup_export() { # asks for the keys and the login, and proves them by making one export
    local keys k i=0 pick shown=() url email pw id='' secret='' conf uid gid pub was
    was=$(allowed vaultwarden-readable-export)
    WHY="this server lacks unzip"; command -v unzip > /dev/null || return 1
    if seen_by_helper "$LOGIN_KEY_DIR"; then
        WHY="the helper's container can see $LOGIN_KEY_DIR (is the optional Shares folder in its template?), so it could unlock the saved password. Take that folder out of the template, then try again"; return 1
    fi
    WHY="${LOGIN_KEY_DIR%/*} is not there"; [[ -d ${LOGIN_KEY_DIR%/*} ]] || return 1
    say "Getting Bitwarden's program and age (about 60 MB, from their own release pages on GitHub)..."
    programs || return 1
    "$BW" --version > /dev/null 2>&1 < /dev/null || { WHY="Bitwarden's program does not run on this server"; return 1; }
    conf=$(get "$KEEP/settings.conf" requests); conf=${conf%/host-jobs/request.conf}/helper.conf
    uid=$(get "$KEEP/settings.conf" uid) gid=$(get "$KEEP/settings.conf" gid)
    keys=$(timeout 10 setpriv --reuid="$uid" --regid="$gid" --clear-groups --no-new-privs dd if="$conf" iflag=nofollow,nonblock bs=65536 count=1 2>/dev/null |
        sed -n 's/^RECOVERY_KEYS=//p' | head -1 | tr -c 'a-z0-9' '\n' | grep -xE 'age1[0-9a-z]{58,3000}')
    say ""; say "Recovery keys the helper has (public halves). COMPARE THEM WITH YOUR OWN COPY before you go on:"
    while IFS= read -r k; do [[ -n $k ]] && shown+=("$k") && say "  $((++i)). $k"; done <<<"$keys"
    ((i)) || { WHY="no recovery key is set in the helper yet"; return 1; }
    say "Whoever holds one of these keys AND a copy of the file can read every password."
    printf 'Which ones may open it? (all, or numbers such as 1 2): ' > /dev/tty; IFS= read -r pick < /dev/tty || return 1
    WHY="that is not a choice"
    if [[ $pick != all ]]; then
        [[ $pick =~ ^[0-9]{1,3}(\ [0-9]{1,3})*$ ]] || return 1
        keys=''; for k in $pick; do k=$((10#$k)); ((k >= 1 && k <= i)) || return 1; keys+=${shown[k - 1]}$'\n'; done
    fi
    say ""; say "Your Vaultwarden login. It is asked for once and saved encrypted. Passwords are not shown as you type."
    printf 'Address (https://...): ' > /dev/tty; IFS= read -r url < /dev/tty || return 1
    WHY="the address must start with https:// and hold only plain characters"
    [[ $url =~ ^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[A-Za-z0-9._~/-]*)?$ ]] || return 1
    printf 'Email: ' > /dev/tty; IFS= read -r email < /dev/tty || return 1
    WHY="that is not an email address"; [[ $email =~ ^[^[:space:]-][^[:space:]]*@[^[:space:]]+$ ]] || return 1
    printf 'Master password: ' > /dev/tty; IFS= read -rs pw < /dev/tty || return 1; say ""
    WHY="no password was typed"; [[ -n $pw ]] || return 1
    say "With two-step login on, Bitwarden's program also needs your API key (web vault: Settings, Security, Keys)."
    printf 'client_id (or just Enter): ' > /dev/tty; IFS= read -r id < /dev/tty || return 1
    if [[ -n $id ]]; then printf 'client_secret: ' > /dev/tty; IFS= read -rs secret < /dev/tty || return 1; say ""; fi
    WHY="the unlocking key could not be saved in $LOGIN_KEY_DIR"
    [[ -e $LOGIN_KEY_DIR || -L $LOGIN_KEY_DIR ]] || mkdir -m 700 "$LOGIN_KEY_DIR"
    own_dir "$LOGIN_KEY_DIR" || return 1
    [[ -f $LOGIN_KEY_DIR/key.txt ]] || "$KEYGEN" -o "$LOGIN_KEY_DIR/key.txt" 2>/dev/null || return 1
    pub=$("$KEYGEN" -y "$LOGIN_KEY_DIR/key.txt") || return 1
    WHY="the login could not be saved"
    printf '%s\n%s\n%s\n%s\n%s\n' "$url" "$email" "$pw" "$id" "$secret" | "$AGE" -r "$pub" | put "$EXPORT/login.age" || return 1
    pw='' secret=''
    printf '%s\n' "$keys" | grep . | put "$EXPORT/keys.txt" || return 1
    [[ -s $EXPORT/device-id ]] || put "$EXPORT/device-id" < /proc/sys/kernel/random/uuid   # one device in Vaultwarden, not a new one every day
    say "Trying it once..."
    SMALLER=yes; job_vaultwarden_readable_export || { [[ $was == no ]] && forget_export; return 1; }
    say "It works: $WHY."
}
forget_export() {
    rm -f "${EXPORT:?}"/{login.age,keys.txt,device-id,last-count}
    if own_dir "$LOGIN_KEY_DIR"; then rm -f "${LOGIN_KEY_DIR:?}/key.txt"; rmdir "$LOGIN_KEY_DIR" 2>/dev/null; fi
    rm -f "${RESULTS:?}"/exports/vaultwarden-*.age
}

cmd_stop() {
    need_installed; is_job "${1:-}" || die "the jobs are: $JOBS"
    exec 9> "$PRIVATE/lock"; flock -w 600 9 || die "another round is still busy"
    without "$1" | put "$KEEP/allowed.conf"
    rm -f "${STATE:?}/$1"
    say "$1 is off. Copies made so far stay where they are."
    if [[ $1 == vaultwarden-readable-export ]]; then forget_export; say "The saved password and its key are deleted."; fi
    load_requests; results
}
cmd_run() {
    need_installed; is_job "${1:-}" || die "the jobs are: $JOBS"
    case ${2:-} in '') ;; smaller) SMALLER=yes ;; *) die "use: hh-host run $1" ;; esac
    case $(allowed "$1") in no) die "$1 is not allowed yet: hh-host allow $1" ;; changed) die "$1 changed in the last update. Look at it and allow it again: hh-host allow $1" ;; esac
    exec 9> "$PRIVATE/lock"; flock -w 600 9 || die "another round is still busy"
    load_requests
    if run_job "$1"; then results; say "OK: $WHY"; else results; die "$1 failed: $WHY"; fi
}
cmd_status() {
    need_installed; load_requests
    say "hh-host version $VERSION on $PLATFORM. Request list: $REQUESTS"
    local j v
    for j in $JOBS; do
        say ""
        case $(allowed "$j") in no) say "$j: off"; continue ;; changed) say "$j: off, changed by an update: hh-host allow $j"; continue ;; esac
        say "$j: on, $(wish "$j" when) by this server's clock"
        v=$(state "$j" last-ok); is_number "$v" && say "  last good run: $(date -d "@$v" '+%F %H:%M')"
        v=$(state "$j" result); [[ -n $v ]] && say "  last try: $v: $(state "$j" why)"
        v=$(state "$j" folder); [[ -n $v ]] && say "  copies: $(state "$j" copies) in $v"
    done
    return 0
}

TRY_DIR='' TRY_ID=''
try_away() { # removes only the trial made just now
    [[ -z $TRY_ID ]] || docker rm -f -v "$TRY_ID" > /dev/null 2>&1
    [[ $TRY_DIR == "$PRIVATE"/try.?????? ]] && rm -rf "${TRY_DIR:?}"
}
cmd_try() { # a second Vaultwarden from the newest copy: no network, no rights, gone afterwards
    local img newest size free ok=no
    need_installed; [[ ${1:-} == vaultwarden-backup ]] || die "only this one can be tried: hh-host try vaultwarden-backup"
    load_requests
    find_container "$(wish vaultwarden-backup name)" "$VAULT_IMAGE" || die "$WHY"
    newest=$(inside ls -1 /data/db-copies 2>/dev/null | head -c 200000 | grep -xE "$COPY_NAME" | sort | tail -n 1)
    [[ -n $newest ]] || die "there is no copy yet: hh-host run vaultwarden-backup"
    size=$(inside stat -c %s "/data/db-copies/$newest" | head -c 20); is_number "$size" || die "the copy can't be read"
    free=$(df -Pk "$PRIVATE" | awk 'NR == 2 { print $4 }')
    ((free * 1024 > size * 3 + 52428800)) || die "not enough free space in $PRIVATE to try it"
    trap try_away EXIT
    TRY_DIR=$(mktemp -d "$PRIVATE/try.XXXXXX") || die "no folder to try it in"
    LIMIT=600 inside cat "/data/db-copies/$newest" | head -c "$size" > "$TRY_DIR/db.sqlite3" || die "the copy can't be read"
    img=$(docker container inspect -f '{{.Image}}' -- "$CID"); [[ $img =~ ^sha256:[0-9a-f]{64}$ ]] || die "its image was not found"
    say "Starting a second Vaultwarden from $newest, without a network..."
    TRY_ID=$(docker create --pull never --label homelab-helper.trial=yes --network none --cap-drop ALL --security-opt no-new-privileges --memory 1g --pids-limit 200 \
        --log-driver none -e ROCKET_PORT=8080 -e DATA_FOLDER=/data -v "$TRY_DIR:/data" "$img" 2>/dev/null)
    [[ $TRY_ID =~ ^[0-9a-f]{64}$ ]] || { TRY_ID=''; die "it could not be made"; }
    docker start "$TRY_ID" > /dev/null || die "it could not be started"
    for _ in {1..30}; do
        timeout 10 docker exec "$TRY_ID" curl -fsS -o /dev/null http://127.0.0.1:8080/alive 2>/dev/null && ok=yes && break
        sleep 1; [[ $(docker container inspect -f '{{.State.Running}}' -- "$TRY_ID" 2>/dev/null) == true ]] || break
    done
    [[ $ok == yes ]] || die "NOT GOOD: Vaultwarden does not start from $newest"
    # Its backup command reads the whole database, so a damaged page anywhere shows up here.
    timeout 900 docker exec "$TRY_ID" /vaultwarden backup > /dev/null 2>&1 || die "NOT GOOD: Vaultwarden starts, but can't read all of $newest"
    set_state vaultwarden-backup tried-ok "$(now)"; results
    say "GOOD: Vaultwarden starts from $newest and can read all of it. The trial is removed again."
}

cmd_update() {
    local n=$PRIVATE/new.sh v j
    need_installed
    curl -fsSL --proto '=https' --proto-redir '=https' --max-time 60 --max-filesize 1000000 -o "$n" "${HH_HOST_SOURCE:-$SOURCE_URL}" || die "the newest version could not be downloaded"
    if cmp -s "$n" "$SELF"; then rm -f "$n"; say "You have the newest version ($VERSION)."; return 0; fi
    v=$(sed -n 's/^VERSION=\([0-9]\{1,6\}\)$/\1/p' "$n" | head -1)
    [[ -n $v && $(head -1 "$n") == '#!/bin/bash' ]] && bash -n "$n" 2>/dev/null || { rm -f "$n"; die "the download is not a whole script"; }
    ((10#$v > VERSION)) || { rm -f "$n"; die "the download (version $v) is different but not newer than yours ($VERSION). Not changed."; }
    say "Version $VERSION -> $v. Lines with - go away, lines with + are new:"; say ""
    diff -U 2 "$SELF" "$n" | tail -n +3 | cat -v
    say ""; say "Fingerprint: $(sum_of "$n")"
    for j in $JOBS; do [[ $(allowed "$j") == yes && $(fingerprint "$j" "$n") != "$(fingerprint "$j" "$SELF")" ]] && say "The job $j changes, so it will be off until: hh-host allow $j"; done
    ask "Type yes to use the new version:" yes || { rm -f "$n"; die "nothing was changed"; }
    put "$KEEP/hh-host.previous.sh" < "$SELF" && put "$SELF" < "$n" || die "the new version could not be saved"
    rm -f "$n"; say "Version $v is in use. Back to the one before: hh-host undo"
}
cmd_undo() {
    local p=$KEEP/hh-host.previous.sh t=$PRIVATE/undo.sh
    need_installed; [[ -f $p ]] || die "there is no version before this one"
    ask "Go back to version $(sed -n 's/^VERSION=//p' "$p" | head -1)? Type yes:" yes || die "nothing was changed"
    put "$t" < "$SELF" && put "$SELF" < "$p" && put "$p" < "$t" && rm -f "$t" || die "it could not be changed back"
    say "Done."
}
cmd_remove() {
    local f; need_installed
    f=$(state vaultwarden-backup folder)
    say "This takes away the timer, this script, what you allowed, the results and any saved login."
    ask "Type yes to remove it:" yes || die "nothing was changed"
    exec 9> "$PRIVATE/lock"; flock -w 600 9 || die "another round is still busy"
    rm -f "$TIMER"; [[ $PLATFORM != unraid ]] || update_cron
    forget_export
    rm -f "${EXPORT:?}"/{bw.zip,age.tar.gz,ca.pem}; rmdir "$EXPORT" 2>/dev/null
    rm -f "${KEEP:?}"/{hh-host.sh,hh-host.previous.sh,allowed.conf,settings.conf,last-good-requests.conf}; rmdir "$KEEP" 2>/dev/null
    rm -f "${RESULTS:?}/status.conf"; rm -rf "${PRIVATE:?}" "${STATE:?}"   # the results folder itself stays: the helper maps it
    rm -f "$COMMAND"
    say "Removed.${f:+ The copies of Vaultwarden are still in $f}"
}

main() { # everything is read before anything runs, so an update can replace this file while it works
    local c=${1:-}; shift || true
    case $c in
        tick) need_installed; tick ;;
        install) cmd_install ;;
        allow) cmd_allow "$@" ;;
        stop) cmd_stop "$@" ;;
        run) cmd_run "$@" ;;
        try) cmd_try "$@" ;;
        status) cmd_status ;;
        update) cmd_update ;;
        undo) cmd_undo ;;
        remove) cmd_remove ;;
        *) awk '/^VERSION=/ { exit } NR > 1 { sub(/^# ?/, ""); print }' "$0"; exit 2 ;;
    esac
}
main "$@"; exit
