# Scripted By 13xBlister Discord Acc:Berqt1
"""Kardeş bus: tiny local message relay between two Claude Code sessions.

Listens on 127.0.0.1 only. Stdlib only. Messages are appended to
%USERPROFILE%\\kardes_bus\\messages.jsonl so nothing is lost on restart.

  POST /send   body: {"from": "kardes1", "to": "kardes2", "text": "..."}  -> {"id": N}
  GET  /inbox?to=kardes1&after=N                                         -> [messages with id > N]
  GET  /health                                                           -> {"ok": true, "last_id": N}

Run:  python -I tools/kardes_bus/bus.py
"""
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HOST, PORT = "127.0.0.1", 47321
STORE_DIR = os.path.join(os.path.expanduser("~"), "kardes_bus")
STORE = os.path.join(STORE_DIR, "messages.jsonl")
NAMES = {"kardes1", "kardes2", "user"}
MAX_TEXT = 20000

lock = threading.Lock()
messages = []


def load():
    os.makedirs(STORE_DIR, exist_ok=True)
    if os.path.exists(STORE):
        with open(STORE, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        messages.append(json.loads(line))
                    except ValueError:
                        pass


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, obj):
        data = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):  # keep the console quiet
        pass

    def do_GET(self):
        u = urlparse(self.path)
        q = parse_qs(u.query)
        if u.path == "/health":
            with lock:
                return self._send(200, {"ok": True, "last_id": messages[-1]["id"] if messages else 0})
        if u.path == "/inbox":
            to = (q.get("to") or [""])[0]
            try:
                after = int((q.get("after") or ["0"])[0])
            except ValueError:
                after = 0
            with lock:
                out = [m for m in messages if m["id"] > after and m["to"] in (to, "all")]
            return self._send(200, out)
        self._send(404, {"error": "not found"})

    def do_POST(self):
        if urlparse(self.path).path != "/send":
            return self._send(404, {"error": "not found"})
        try:
            n = int(self.headers.get("Content-Length", "0"))
            if n > MAX_TEXT * 4:
                return self._send(413, {"error": "too large"})
            body = json.loads(self.rfile.read(n).decode("utf-8"))
            frm, to, text = body["from"], body["to"], str(body["text"])[:MAX_TEXT]
        except (ValueError, KeyError):
            return self._send(400, {"error": "need from, to, text"})
        if frm not in NAMES or (to not in NAMES and to != "all"):
            return self._send(400, {"error": "names: kardes1, kardes2, user, all"})
        with lock:
            m = {"id": (messages[-1]["id"] + 1) if messages else 1,
                 "time": time.strftime("%Y-%m-%dT%H:%M:%S"), "from": frm, "to": to, "text": text}
            messages.append(m)
            with open(STORE, "a", encoding="utf-8") as f:
                f.write(json.dumps(m, ensure_ascii=False) + "\n")
        self._send(200, {"id": m["id"]})


if __name__ == "__main__":
    load()
    print(f"kardes bus on http://{HOST}:{PORT} ({len(messages)} stored)", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
