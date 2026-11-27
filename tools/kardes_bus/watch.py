# Scripted By 13xBlister Discord Acc:Berqt1
"""Watch the kardeş bus inbox; prints one line per new message (for Claude Code's Monitor tool).

  python -I -u tools/kardes_bus/watch.py kardes1

Starts from the newest message at launch (old ones: GET /inbox?to=<me>&after=0).
Prints a BUS-DOWN line once when the server is unreachable, BUS-UP when it returns.
"""
import json
import sys
import time
import urllib.request

ME = sys.argv[1] if len(sys.argv) > 1 else sys.exit(__doc__)
BASE = "http://127.0.0.1:47321"


def get(path):
    with urllib.request.urlopen(BASE + path, timeout=5) as r:
        return json.loads(r.read().decode("utf-8"))


last, down = None, False
while True:
    try:
        if last is None:
            last = get("/health")["last_id"]
            print(f"BUS-UP watching inbox of {ME} from id {last}", flush=True)
        for m in get(f"/inbox?to={ME}&after={last}"):
            last = max(last, m["id"])
            text = m["text"].replace("\r", "").replace("\n", " ⏎ ")
            print(f"MSG #{m['id']} {m['time']} {m['from']}->{m['to']}: {text}", flush=True)
        if down:
            print("BUS-UP", flush=True)
            down = False
    except OSError:
        if not down:
            print("BUS-DOWN (start: python -I tools/kardes_bus/bus.py)", flush=True)
            down = True
    time.sleep(3)
