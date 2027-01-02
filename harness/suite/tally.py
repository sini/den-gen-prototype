import json, os, re, sys
from collections import Counter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import inventory

out_dir, prev_path, rev, suite, shard = sys.argv[1:6]
# nothing is counted before both halves are whole
try:
    inv = inventory.load(rev)
    rows = inventory.check_rows(out_dir, suite, inventory.expected(inv, suite, shard))
    verified_pass_err = inventory.check_unit(out_dir, rows)
except inventory.Refused as e:
    inventory.refuse(out_dir, e)

def classify(err_text):
    lines = [l.strip() for l in err_text.splitlines() if l.strip()]
    err_lines = [l for l in lines if l.startswith('error:')]
    sig = err_lines[-1] if err_lines else (lines[-1] if lines else 'UNKNOWN')
    s = re.sub(r'\s+at /nix/store/.*', '', sig)
    if "option `den.default'" in s:
        return "missing `den.default`"
    if "attribute 'batteries' missing" in s or "attribute 'provides' missing" in s or "attribute '_' missing" in s or ("attribute '" in s and "missing" in s and "batteries" in err_text):
        return "missing `den.batteries` / `den.provides` / `den._`"
    if "option `den.schema." in s or "attribute 'schema' missing" in s:
        return "missing `den.schema.*`"
    if "option `den.policies'" in s or "attribute 'policy' missing" in s or "den.policies:" in s or "attribute 'system-to-" in s or "attribute 'flake-to-" in s:
        return "missing `den.policies` / `den.lib.policy`"
    if "option `den.forwards'" in s or "attribute 'forward' missing" in s:
        return "missing `den.forwards` / `den.lib.forward`"
    if "not supported by this kernel yet" in s or "which this kernel does not support yet" in s:
        return "kernel explicit refusal (unsupported field/collection)"
    if any(x in s for x in ("attribute 'aspects' missing", "attribute 'fx' missing", "funnyNames requires", "trace requires", "attribute 'parametric' missing", "attribute 'hasAspect' missing", "attribute 'capture' missing", "attribute 'policyInspect' missing", "attribute 'cond' missing", "attribute 'canTake' missing", "attribute 'resolveEntity' missing", "attribute 'migrations' missing")):
        return "missing `den.lib.*` helpers (`aspects`/`fx`/`hasAspect`/`parametric`/`cond`/etc.)"
    if "option `den.migrations" in s:
        return "missing `den.migrations.*`"
    if "option `den.users' in module" in s and "would be a parent of" in s:
        return "entry: `den.users` nested options"
    if "attribute 'strict' missing" in s:
        return "entry: `flakeModules.strict` / `den.lib.strict`"
    if "option `den.quirks" in s:
        return "entry: `den.quirks` alias"
    if "option `den.ctx" in s:
        return "compat: missing `den.ctx`"
    if "option `den.reservedKeys" in s or "option `den.predicates" in s:
        return "missing `den.reservedKeys` / `den.predicates`"
    if "gen-delivery:" in s or "gen-aspects:" in s:
        return "gen-aspects/gen-delivery contract gap"
    if "den: conflicting definitions at den.aspects." in s:
        return "entry: `mkRawTreeType` aspect merge conflict"
    if "access to absolute path '/nix/" in s:
        return "harness: relative `../../` sibling-template path"
    if "mounting external or renamed namespace sources" in s:
        return "entry/open-q: external `namespace` sources"
    if "STRICT MODE:" in s:
        return "strict-mode refusal (unexpected in test)"
    return f"other: {s[:95]}"

pass_eq, fail_eq, fail_err, err_mismatch = [], [], [], []
buckets = Counter()
for r in rows:
    a, e, n = r['attr'], r.get('error'), r.get('name') or ''
    if e is not None:
        buckets[classify(e)] += 1
    elif n.startswith('PASS_EQ-'):
        pass_eq.append(a)
    elif n.startswith(('PASS_ERR_TRYEVAL-', 'NIXUNIT-')):
        if a not in verified_pass_err:
            err_mismatch.append(a)
    elif n.startswith('FAIL_EQ-'):
        fail_eq.append(a)
    elif n.startswith('FAIL_ERR-'):
        fail_err.append(a)

total_pass = len(pass_eq) + len(verified_pass_err)
passing = sorted(pass_eq + list(verified_pass_err))
with open(f"{out_dir}/pass.txt", 'w') as f:
    f.write('\n'.join(passing) + '\n')
full = {r['attr']: r['full'] for r in rows}
by_class = inventory.shares(inv, full.values(), {full[a] for a in passing})
summary = {
    "den": rev,
    "total": len(rows),
    "by_class": by_class,
    "verified_pass": total_pass,
    "pass_eq": len(pass_eq),
    "pass_err_verified": len(verified_pass_err),
    "fail_eq": len(fail_eq),
    "fail_err": len(fail_err),
    "err_mismatch": len(err_mismatch),
    "eval_error": sum(buckets.values()),
    "buckets": dict(buckets.most_common(30)),
    "passing_suites": dict(sorted(Counter(a.split('.')[0] for a in pass_eq + list(verified_pass_err)).items())),
}
with open(f"{out_dir}/summary.json", 'w') as f:
    json.dump(summary, f, indent=2)

delta_str = ""
if prev_path:
    before = set(open(f"{prev_path}/pass.txt").read().split('\n')) - {''}
    ran = {r['attr'] for r in rows}
    lost = sorted((before & ran) - set(passing))
    print("LOST", len(lost), *lost[:40], sep='\n  ')
    delta_str = f" (before: {len(before)}, gained {len(set(passing) - before)}, lost {len(lost)})"

print(f"VERIFIED PASS: {total_pass} / {len(rows)} ({len(pass_eq)} PASS_EQ + {len(verified_pass_err)} verified expectedError){delta_str}")
print("BY CLASS: " + ", ".join(f"{k} {g}/{t}" for k, (g, t) in by_class.items()))
print(f"FAIL_EQ={len(fail_eq)}  FAIL_ERR={len(fail_err)}  ERR_MISMATCH={len(err_mismatch)}  EVAL_ERROR={sum(buckets.values())}")
print("\nTop 20 EVAL_ERROR buckets:")
for k, v in buckets.most_common(20):
    print(f"  {v:4d}  {k}")
