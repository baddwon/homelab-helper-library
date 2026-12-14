#!/usr/bin/env python3
"""A made-up Syncthing REST API for testing containers/checks/syncthing-status.sh. Needs the key "testkey123"."""
import json, sys, datetime
from http.server import BaseHTTPRequestHandler, HTTPServer
now = datetime.datetime.now(datetime.timezone.utc)
ago = lambda m: (now - datetime.timedelta(minutes=m)).isoformat()
ME, PEER, AWAY = "AAAAAAA-ME", "BBBBBBB-PEER", "CCCCCCC-AWAY"
DATA = {
    "/rest/system/status": {"myID": ME},
    "/rest/config/devices": [{"deviceID": ME, "name": "server-a"}, {"deviceID": PEER, "name": "server-b"},
                             {"deviceID": AWAY, "name": "old-laptop"}],
    "/rest/system/connections": {"connections": {PEER: {"connected": True}, AWAY: {"connected": False}}},
    "/rest/stats/device": {PEER: {"lastSeen": ago(0)}, AWAY: {"lastSeen": ago(600)}},
    "/rest/config/folders": [{"id": "good", "label": "Backups", "devices": [{"deviceID": ME}, {"deviceID": PEER}]},
                             {"id": "broken", "label": "Photos", "devices": [{"deviceID": ME}, {"deviceID": PEER}]},
                             {"id": "behind", "label": "Docs", "devices": [{"deviceID": ME}, {"deviceID": PEER}]}],
    "/rest/stats/folder": {"good": {"lastFile": {"at": ago(30)}}, "broken": {"lastFile": {"at": ago(3000)}}, "behind": {}},
}
STATUS = {"good": {"state": "idle", "stateChanged": ago(10), "needBytes": 0, "errors": 0, "pullErrors": 0},
          "broken": {"state": "idle", "stateChanged": ago(10), "needBytes": 0, "errors": 0, "pullErrors": 3},
          "behind": {"state": "idle", "stateChanged": ago(240), "needBytes": 0, "errors": 0, "pullErrors": 0}}
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        if self.headers.get("X-API-Key") != "testkey123":
            self.send_response(403); self.end_headers(); return
        path, _, q = self.path.partition("?")
        args = dict(p.split("=", 1) for p in q.split("&") if "=" in p)
        if path == "/rest/db/status": body = STATUS.get(args.get("folder"), {})
        elif path == "/rest/db/completion": body = {"completion": 72.5 if args.get("folder") == "behind" else 100}
        else: body = DATA.get(path)
        if body is None: self.send_response(404); self.end_headers(); return
        b = json.dumps(body).encode(); self.send_response(200); self.send_header("Content-Type", "application/json")
        self.end_headers(); self.wfile.write(b)
HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
