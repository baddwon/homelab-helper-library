#!/usr/bin/env bash
# test-syncthing.sh: containers/checks/syncthing-status.sh against a made-up Syncthing, over made-up days.
set -u
fail=0
t=$(mktemp -d); port=18777
echo '<configuration><gui><apikey>testkey123</apikey></gui></configuration>' > "$t/config.xml"
scen() { # scen <backups need items> <photos pull errors> <laptop connected>
python3 - "$t/s.json" "$1" "$2" "$3" <<'PY'
import json, sys
f, need, errs, lap = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4] == "true"
ME, PEER, LAP = "AAAA-ME", "BBBB-PEER", "CCCC-LAPTOP"
json.dump({"me": ME,
  "devices": [{"deviceID": ME, "name": "server-a"}, {"deviceID": PEER, "name": "server-b"}, {"deviceID": LAP, "name": "laptop"}],
  "folders": [{"id": "bk", "label": "Backups", "rescanIntervalS": 0, "devices": [{"deviceID": ME}, {"deviceID": PEER}]},
              {"id": "ph", "label": "Photos", "rescanIntervalS": 0, "devices": [{"deviceID": ME}, {"deviceID": PEER}]},
              {"id": "dc", "label": "Docs", "rescanIntervalS": 0, "devices": [{"deviceID": ME}, {"deviceID": LAP}]}],
  "connected": {PEER: True, LAP: lap},
  "status": {"bk": {"state": "idle", "needTotalItems": 0}, "ph": {"state": "idle", "pullErrors": errs}, "dc": {"state": "idle"}},
  "completion": {"bk|" + PEER: {"completion": 60 if need else 100, "needItems": need, "remoteState": "valid"}}}, open(f, "w"))
PY
}
scen 5 3 false
python3 "$(dirname "$0")/fake-syncthing.py" $port "$t/s.json" & fpid=$!; sleep 1
T0=$(date +%s)
run() { env -i PATH="$PATH" URL=http://127.0.0.1:$port KEY_FILE="$t/config.xml" STATE_DIR="$t/state" NOW=$1 \
        bash containers/checks/syncthing-status.sh 2>&1; }
want() { grep -qE "$2" <<<"$1" || { echo "FAIL syncthing test: $3: wanted /$2/ in:"; echo "$1"; fail=1; }; }

o=$(run "$T0"); want "$o" '^ok syncthing-folder-photos Photos within normal: 3 file error\(s\) for 0m, alerts after 6h 0m' "errors wait ERROR_HOURS"
want "$o" '^ok syncthing-folder-docs Docs within normal: laptop offline \(0m\)' "an offline laptop is not a problem"
o=$(run $((T0 + 7*3600))); rc=$?
want "$o" '^ok syncthing-folder-backups Backups within normal: server-b catching up at 60% \(7h 0m\)' "behind 7h is fine before it has learned"
want "$o" '^fail syncthing-folder-photos Photos: 3 file error\(s\) for 7h 0m' "errors past ERROR_HOURS fail"
[[ $rc -eq 1 ]] || { echo "FAIL syncthing test: exit should be 1 (got $rc)"; fail=1; }
o=$(run $((T0 + 8*86400)))
want "$o" '^fail syncthing-folder-backups Backups: server-b connected but not caught up for 8d 0h of online time \(normal up to 3d 0h' "behind past START_HOURS fails"
want "$o" '^fail syncthing-folder-docs Docs: laptop offline for 8d 0h \(normal up to 7d 0h\)' "offline past OFFLINE_DAYS fails"
scen 0 0 true
o=$(run $((T0 + 8*86400 + 120))); rc=$?
want "$o" '^ok syncthing-folder-backups Backups in sync' "caught up again"
[[ $rc -eq 0 ]] || { echo "FAIL syncthing test: all ok should exit 0 (got $rc)"; fail=1; }
n=$(jq '.pairs["bk|BBBB-PEER"].samples | length' "$t/state/learned.json")
[[ "$n" == 1 ]] || { echo "FAIL syncthing test: the catch-up should be logged once (got $n)"; fail=1; }
n=$(jq '.pairs["dc|CCCC-LAPTOP"].off_samples | length' "$t/state/learned.json")
[[ "$n" == 1 ]] || { echo "FAIL syncthing test: the offline stretch should be logged once (got $n)"; fail=1; }
kill $fpid
o=$(run $((T0 + 9*86400))); rc=$?
want "$o" '^warn syncthing-api Syncthing not answering right now' "down a moment is a warning"
o=$(run $((T0 + 9*86400 + 7200))); rc=$?
want "$o" '^fail syncthing-api Syncthing has not answered for 2h 0m' "down past DOWN_HOURS fails"
o=$(env -i PATH="$PATH" URL=http://127.0.0.1:$port KEY_FILE=/dev/null bash containers/checks/syncthing-status.sh 2>&1); rc=$?
[[ $rc -eq 2 ]] || { echo "FAIL syncthing test: no key should stop with exit 2 (got $rc)"; fail=1; }
rm -rf "$t"
[[ $fail -eq 0 ]] && echo "ok   syncthing-status.sh over made-up days (learning, offline, errors, down)"
exit $fail
