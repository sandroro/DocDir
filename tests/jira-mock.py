# Jira REST API search for the gather test, see tests/default.nix
# usage: jira-mock.py PORT USER PASSWORD ISSUES-DIR REQUEST-LOG
# Answers /rest/api/2/search with the issues of ISSUES-DIR, two per page.
import base64
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

port, user, password, issues_dir, request_log = sys.argv[1:]
auth = "Basic " + base64.b64encode(f"{user}:{password}".encode()).decode()
issues = [
    json.load(open(os.path.join(issues_dir, f)))
    for f in sorted(os.listdir(issues_dir))
    if f.endswith(".json")
]
PAGE = 2


class Handler(BaseHTTPRequestHandler):
    def answer(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        with open(request_log, "a") as log:
            log.write(json.dumps({"path": url.path, "query": query}) + "\n")
        if self.headers.get("Authorization") != auth:
            return self.answer(401, {"errorMessages": ["not authorized"]})
        if url.path != "/rest/api/2/search":
            return self.answer(404, {"errorMessages": ["not found"]})
        start = int(query["startAt"][0])
        self.answer(200, {
            "startAt": start,
            "maxResults": PAGE,
            "total": len(issues),
            "issues": issues[start:start + PAGE],
        })

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", int(port)), Handler).serve_forever()
