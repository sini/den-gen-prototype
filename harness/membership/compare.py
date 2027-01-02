"""compare.py <here.log> <today.log>: read each cell beside its Den-today twin, against the differences twins.json states.

A log line is `<build>.<cell> <json>`. Exit 0: every twin was read and parts exactly where stated. 1: it does not. 2: a
reading is missing."""
import json, os, sys


def readings(log):
    out = {}
    for line in open(log):
        name, _, value = line.strip().partition(" ")
        if value.startswith("{"):
            out[name.rsplit(".", 1)[-1]] = json.loads(value)
    return out


def flat(v, at=""):
    if isinstance(v, dict) and v:
        return {k: x for n, c in v.items() for k, x in flat(c, f"{at}.{n}" if at else n).items()}
    return {} if v == {} else {at: v}


here, today = readings(sys.argv[1]), readings(sys.argv[2])
spec = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "twins.json")))["cells"]
rc = 0
for cell, s in spec.items():
    if cell not in here or cell not in today:
        print(f"MISSING {cell}")
        rc = 2
        continue
    a, b = flat(today[cell]), flat(here[cell].get("got", here[cell]))
    got = {k: [a.get(k), b.get(k)] for k in sorted(a.keys() | b.keys()) if a.get(k) != b.get(k)}
    # a name only one side asks is not a difference between answers
    asked = {k: v for k, v in got.items() if None not in v}
    ok = asked == s["differs"]
    rc = rc or (0 if ok else 1)
    print("AS STATED" if ok else "NOT AS STATED", cell, f"compared {len(a.keys() & b.keys())}", f"only one side: {sorted(set(got) - set(asked))}", "" if ok else json.dumps(asked))
sys.exit(rc)
