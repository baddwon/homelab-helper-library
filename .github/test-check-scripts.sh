#!/bin/bash
# test-check-scripts.sh: arr-health.sh, qbittorrent-status.sh, tautulli-activity.sh and crowdsec-decisions.sh against a made-up app. Every name and key is made up.
set -u
T=$(mktemp -d); PORT=$((20000 + RANDOM % 20000)); pass=0 fail=0
ok() { if eval "$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $1"; fi; }
cat > "$T/app.py" <<'PY'
import http.server, json, os, sys
d = sys.argv[2]
def mode(): return open(os.path.join(d, "mode")).read().strip() if os.path.exists(os.path.join(d, "mode")) else "good"
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, code, obj):
        self.send_response(code); self.end_headers(); self.wfile.write(json.dumps(obj).encode())
    def do_GET(self):
        m = mode()
        if self.path == "/api/v3/health":
            if self.headers.get("X-Api-Key") != "madeupkey12345678": return self.send(401, {})
            items = [{"type": "warning", "message": "an update is ready"}]
            if m == "bad": items.append({"type": "error", "message": "Download client is unavailable"})
            if m == "removed": items.append({"type": "error", "message": "Series removed from the listing site"})
            return self.send(200, items)
        if self.path == "/api/v2/transfer/info":
            if m == "locked": return self.send(403, {})
            st = "disconnected" if m == "bad" else "connected"
            return self.send(200, {"connection_status": st, "dht_nodes": 0 if m == "nodht" else 312})
        if self.path == "/api/v2/app/preferences": return self.send(200, {"dht": True})
        if self.path == "/v1/decisions":
            if self.headers.get("X-Api-Key") != "madeupbouncer123": return self.send(403, {})
            if m == "nobans": self.send_response(200); self.end_headers(); self.wfile.write(b"null"); return
            return self.send(200, [{"value": "203.0.113.5", "duration": "3h59m", "scenario": "crowdsecurity/http-probing", "origin": "crowdsec", "type": "ban"},
                {"value": "198.51.100.9", "duration": "160h", "scenario": "ssh-bf", "origin": "CAPI", "type": "ban"},
                {"value": "198.51.100.10", "duration": "20h", "scenario": "lists", "origin": "lists", "type": "ban"}])
        if self.path == "/api/v2?cmd=get_activity":
            if self.headers.get("X-Api-Key") != "madeupkey12345678": return self.send(401, {})
            return self.send(200, {"response": {"result": "success", "data": {"stream_count": "1", "sessions": [
                {"friendly_name": "Pat", "full_title": "Show | One", "player": "TV", "state": "playing", "transcode_decision": "direct play", "ip_address": "198.51.100.7"}]}}})
        self.send(404, {})
http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
PY
python3 "$T/app.py" "$PORT" "$T" & P=$!; trap 'kill $P; rm -rf "$T"' EXIT
for _ in $(seq 20); do curl -s -o /dev/null "http://127.0.0.1:$PORT/" && break; sleep 0.2; done
echo '<Config><ApiKey>madeupkey12345678</ApiKey></Config>' > "$T/config.xml"
arr() { env -i PATH="$PATH" URL="http://127.0.0.1:$PORT" KEY_FILE="$T/config.xml" HH_OPTIONS="$*" bash containers/checks/arr-health.sh; }
qb() { env -i PATH="$PATH" URL="http://127.0.0.1:$PORT" bash containers/checks/qbittorrent-status.sh; }
printf '[General]\napi_key = madeupkey12345678\n' > "$T/config.ini"
tt() { env -i PATH="$PATH" URL="http://127.0.0.1:$PORT" KEY_FILE="$T/$1" STATE_DIR="$T/st" bash containers/checks/tautulli-activity.sh; }
ok "watching: count"                'tt config.ini | grep -q "^ok watching 1 stream$"'
ok "watching: the list"             'grep -q "^Pat | Show   One | TV | playing | direct play$" "$T/st/activity.txt"'
ok "watching: no addresses kept"    '! grep -q "198.51.100.7" "$T/st/activity.txt"'
ok "watching: key never printed"    '! tt config.ini | grep -q madeupkey'
echo "api_key = wrongkey00000" > "$T/bad.ini"
ok "watching: wrong key fails"      'tt bad.ini | grep -q "^fail watching Tautulli refused the key"' 
cs() { env -i PATH="$PATH" URL="http://127.0.0.1:$PORT" STATE_DIR="$T/cs" bash containers/checks/crowdsec-decisions.sh; }
ok "blocked: no key is can't check" 'out=$(cs < /dev/null); [[ $? == 2 ]] && grep -q "^cant blocked no bouncer key added" <<< "$out"'
ok "blocked: counts"                'echo madeupbouncer123 | cs | grep -q "^ok blocked 3 addresses (1 by your CrowdSec, 2 from community lists)$"'
ok "blocked: own list"              'grep -q "^203.0.113.5 | 3h59m | crowdsecurity/http-probing | crowdsec$" "$T/cs/decisions.txt"'
ok "blocked: community counted"     'grep -q "^community | 2$" "$T/cs/decisions.txt" && ! grep -q "198.51.100.9" "$T/cs/decisions.txt"'
ok "blocked: key never printed"     '! echo madeupbouncer123 | cs | grep -q madeupbouncer'
ok "blocked: wrong key fails"       'echo wrongbouncer999 | cs | grep -q "^fail blocked CrowdSec refused the bouncer key"'
echo nobans > "$T/mode"
ok "blocked: none"                  'echo madeupbouncer123 | cs | grep -q "^ok blocked 0 addresses"'
ok "health: clear"                  'arr | grep -q "^ok health no errors in its own health list (1 warning"'
ok "health: no key file is can't check" 'out=$(env -i PATH="$PATH" URL="http://127.0.0.1:$PORT" bash containers/checks/arr-health.sh); [[ $? == 2 ]] && grep -q "^cant health KEY_FILE is not set" <<< "$out"'
echo bad > "$T/mode"
ok "health: an error fails"         '! arr >/dev/null && arr | grep -q "^fail health its own health list says: Download client is unavailable"'
echo removed > "$T/mode"
ok "health: ignore= leaves it out"  'arr "ignore=removed%20from%20the%20listing" | grep -q "^ok health"'
echo '<Config><ApiKey>wrongkey123456789</ApiKey></Config>' > "$T/config.xml"
ok "health: wrong key"              'arr | grep -q "refused the API key"'
ok "health: key never printed"      '! arr | grep -q "key12345678"'
echo good > "$T/mode"
ok "qbit: connected"                'qb | grep -q "^ok status connected, 312 DHT nodes"'
echo bad > "$T/mode";    ok "qbit: disconnected"   '! qb >/dev/null && qb | grep -q "disconnected"'
echo nodht > "$T/mode";  ok "qbit: no DHT nodes"   'qb | grep -q "no DHT nodes"'
echo locked > "$T/mode"; ok "qbit: needs bypass"   'qb | grep -q "Bypass authentication"'
echo "check script tests: $pass passed, $fail failed"
((fail == 0))
