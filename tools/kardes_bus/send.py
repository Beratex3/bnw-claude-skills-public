# Scripted By 13xBlister Discord Acc:Berqt1
"""Send a message on the kardeş bus.

  python -I tools/kardes_bus/send.py <from> <to> "text"
  python -I tools/kardes_bus/send.py kardes1 kardes2 --file note.md   (text from a file)
"""
import json
import sys
import urllib.request

URL = "http://127.0.0.1:47321/send"

if len(sys.argv) < 4:
    sys.exit(__doc__)
frm, to = sys.argv[1], sys.argv[2]
if sys.argv[3] == "--file":
    text = open(sys.argv[4], encoding="utf-8").read()
else:
    text = " ".join(sys.argv[3:])
req = urllib.request.Request(URL, data=json.dumps({"from": frm, "to": to, "text": text}).encode("utf-8"),
                             headers={"Content-Type": "application/json"})
try:
    with urllib.request.urlopen(req, timeout=5) as r:
        print("sent", r.read().decode("utf-8"))
except OSError as e:
    sys.exit(f"bus not reachable ({e}); start it: python -I tools/kardes_bus/bus.py")
