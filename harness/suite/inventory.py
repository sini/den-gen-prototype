#!/usr/bin/env python3
"""A count is taken only over Den's own cells, all of them, each once (inventory/<den rev>.tsv).

inventory.py rows OUT REV SUITE SHARD      the evaluator's half of a run: its exit and its names; 3 if refused
inventory.py write REV JSON                the inventory of a Den commit from inventory.nix's reading
"""
import collections, hashlib, json, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
# a directory of Den's templates/ci/modules -> the share it is counted in; a file directly there is the scaffold's
CLASSES = {"public": "public", "docs-examples": "docs", "deadbugs": "regressions", "internal": "internals",
           "deprecated": "deprecated", "": "scaffold"}


class Refused(Exception):
    def __init__(self, problems):
        self.problems = problems


def digest(names):
    return hashlib.sha256("\n".join(sorted(names)).encode()).hexdigest()


def den_rev(root):
    return json.loads(Path(root, "flake.lock").read_text())["nodes"]["den-main"]["locked"]["rev"]


def load(rev):
    """name -> class"""
    f = HERE / "inventory" / f"{rev}.tsv"
    if not f.exists():
        raise Refused([f"no inventory of Den {rev}: make it with inventory.zsh"])
    head, *lines = f.read_text().splitlines()
    inv = dict(l.split("\t") for l in lines)
    if len(inv) != len(lines) or head != f"# den {rev} cells {len(lines)} names-sha256 {digest(inv)}":
        raise Refused([f"{f.name} does not agree with its own first line"])
    return inv


def write(rev, reading):
    r = json.loads(Path(reading).read_text())
    classes = collections.defaultdict(set)
    for d in r["defs"]:
        rel = d["file"].split("/templates/ci/modules/", 1)[1]
        top = rel.split("/")[0] if "/" in rel else ""
        for n in d["names"]:
            classes[n].add(CLASSES[top])
    every = r["all"]
    if (not every or len(set(every)) != len(every) or set(classes) != set(every)
            or any(len(v) != 1 for v in classes.values())):
        sys.exit("inventory: the cells by definition and the cells of `flake.tests` do not agree")
    if any("\t" in n or "\n" in n for n in every):
        sys.exit("inventory: a name holds a separator")
    rows = "".join(f"{n}\t{next(iter(classes[n]))}\n" for n in sorted(every))
    (HERE / "inventory").mkdir(exist_ok=True)
    (HERE / "inventory" / f"{rev}.tsv").write_text(
        f"# den {rev} cells {len(every)} names-sha256 {digest(every)}\n{rows}")
    print(f"{len(every)} cells, names sha256 {digest(every)}",
          dict(collections.Counter(next(iter(v)) for v in classes.values())))


def under(name, shard):
    suite, _, rest = name.partition(".")
    want = shard.get(suite)
    return want is True or (want is not None and rest.split(".")[0] in want)


def expected(inv, suite, shard):
    """the names one run must emit, in full"""
    want = set(inv)
    if shard:
        s = json.loads(Path(shard).read_text())
        want = {n for n in want if under(n, s)}
    if suite:
        want = {n for n in want if n.startswith(suite + ".")}
    if not want:
        raise Refused([f"the inventory holds no cell of suite `{suite}` shard `{shard}`"])
    return want


def compare(got, want):
    """got: the full names as emitted, with repeats"""
    c = collections.Counter(got)
    return ([f"missing {n}" for n in sorted(want - set(c))]
            + [f"doubled {n}" for n in sorted(k for k, v in c.items() if v > 1)]
            + [f"unexpected {n}" for n in sorted(set(c) - want)])


def read_rows(out, suite):
    """rows of one run and their full names; the evaluator's exit must be 0"""
    out = Path(out)
    problems = []
    rc = (out / "eval.rc").read_text().strip() if (out / "eval.rc").exists() else "unrecorded"
    if rc != "0":
        problems.append(f"evaluator exit {rc}")
    rows = []
    text = (out / "eval.jsonl").read_text() if (out / "eval.jsonl").exists() else ""
    for i, line in enumerate(text.split("\n")):
        if not line:
            continue
        try:
            r = json.loads(line)
            r["full"] = f"{suite}.{r['attr']}" if suite else r["attr"]
            rows.append(r)
        except (ValueError, KeyError):
            problems.append(f"eval.jsonl line {i + 1} is not a row: {line[:80]}")
    return rows, problems


def check_rows(out, suite, want):
    rows, problems = read_rows(out, suite)
    problems += compare([r["full"] for r in rows], want)
    if problems:
        raise Refused(problems)
    return rows


def check_unit(out, rows):
    """nix-unit's half: one verdict for every cell that expects an error, and an exit that agrees; the verified cells"""
    out = Path(out)
    asked = [r["attr"] for r in rows if (r.get("name") or "").startswith(("PASS_ERR_TRYEVAL-", "NIXUNIT-"))]
    if not asked:
        return set()
    problems = []
    cells = (out / "verify-cells.txt").read_text().splitlines()
    if cells != asked:
        raise Refused([f"verify-cells.txt holds {len(cells)} cells, the rows ask for {len(asked)}"])
    rc = (out / "checker.rc").read_text().strip() if (out / "checker.rc").exists() else "unrecorded"
    if rc not in ("0", "1"):
        problems.append(f"nix-unit exit {rc}")
    pending = {"test_{:03d}__{}".format(i, k.replace(".", "__").replace("'", "_q_")): k for i, k in enumerate(cells)}
    verified, all_good = set(), True
    for stream in ("verify-err.out", "verify-err.err"):
        for line in (out / stream).read_text().splitlines():
            m = re.fullmatch(r"(✅|❌|☢️) (test_[0-9]+__.*)", line)
            if not m:
                continue
            if m[2] not in pending:
                problems.append(f"unexpected or doubled nix-unit verdict {m[2]}")
                continue
            k = pending.pop(m[2])
            if m[1] == "✅":
                verified.add(k)
            else:
                all_good = False
    problems += [f"no nix-unit verdict for {k}" for k in sorted(pending.values())]
    if not problems and (rc == "0") != all_good:
        problems.append(f"nix-unit exit {rc} does not agree with its verdicts")
    if problems:
        raise Refused(problems)
    return verified


def combine(dirs, want):
    """shards: each must hold rows, and together they are `want`, none twice"""
    rows, problems = [], []
    for d in dirs:
        r, p = read_rows(d, "")
        if not r:
            p.append("no rows")
        problems += [f"{Path(d).name}: {x}" for x in p]
        rows += r
    problems += compare([r["full"] for r in rows], want)
    if problems:
        raise Refused(problems)
    return rows


def shares(inv, names, passing):
    total, good = collections.Counter(), collections.Counter()
    for n in names:
        total[inv[n]] += 1
        good[inv[n]] += n in passing
    return {k: [good[k], total[k]] for k in CLASSES.values() if total[k]}


def refuse(out, refusal):
    text = "".join(p + "\n" for p in refusal.problems)
    Path(out, "refused.txt").write_text(text)
    sys.stdout.write(f"REFUSED: no total. {len(refusal.problems)} faults, files kept in {out}\n{text}")
    sys.exit(3)


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "write":
        write(*sys.argv[2:4])
    elif mode == "rows":
        out, rev, suite, shard = sys.argv[2:6]
        try:
            check_rows(out, suite, expected(load(rev), suite, shard))
        except Refused as e:
            refuse(out, e)
    else:
        sys.exit(__doc__)
