#!/usr/bin/env python3
"""A made-up Syncthing REST API for testing containers/checks/syncthing-status.sh.
Usage: fake-syncthing.py <port> <scenario.json>. The scenario file is read on every request, so a test can change
it between runs. Needs the API key "testkey123"."""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlsplit, parse_qs
SCEN = sys.argv[2]
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        if self.headers.get("X-API-Key") != "testkey123":
            self.send_response(403); self.end_headers(); return
        s = json.load(open(SCEN))
        u = urlsplit(self.path); q = {k: v[0] for k, v in parse_qs(u.query).items()}
        p = u.path
        body = {
            "/rest/system/status": {"myID": s["me"]},
            "/rest/config": {"devices": s["devices"], "folders": s["folders"]},
            "/rest/stats/folder": s.get("folder_stats", {}),
            "/rest/system/connections": {"connections": {d: {"connected": c} for d, c in s["connected"].items()}},
        }.get(p)
        if p == "/rest/db/status": body = s["status"].get(q.get("folder"), {})
        if p == "/rest/db/completion": body = s["completion"].get(q.get("folder") + "|" + q.get("device"), {"completion": 100, "needItems": 0, "remoteState": "valid"})
        if p.startswith("/rest/") and "POST" in p: body = None
        if body is None: self.send_response(404); self.end_headers(); return
        b = json.dumps(body).encode(); self.send_response(200); self.send_header("Content-Type", "application/json")
        self.end_headers(); self.wfile.write(b)
HTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
