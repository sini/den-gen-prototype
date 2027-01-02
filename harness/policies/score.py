# score.py <readings.jsonl> [suite-]...: the readings of nix-eval-jobs over cells/ against witnesses.tsv.
# A right answer is a value (JSON), or `refused: <text the message holds>`. A cell that was not read is NOT MEASURED, never a pass.
import json, os, re, sys
want = {}
for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'witnesses.tsv')):
    if l.strip() and not l.startswith('#'):
        k, v, *_ = l.rstrip('\n').split('\t'); want[k] = v
got = {}
for l in open(sys.argv[1]):
    j = json.loads(l); a = j['attr'].strip('"')
    got[a] = ('V', j['meta']['got']) if j.get('meta') else ('E', re.sub(r'\x1b\[[0-9;]*m', '', j.get('error', '')).split('error:')[-1].strip())
only = sys.argv[2:]; n = dict(right=0, wrong=0, unread=0)
for k, v in want.items():
    if only and not any(k.startswith(o) for o in only): continue
    if k not in got: n['unread'] += 1; print('NOT MEASURED', k); continue
    t, g = got[k]
    ok = t == 'E' and v[8:].strip() in g if v.startswith('refused:') else t == 'V' and json.loads(g) == json.loads(v)
    n['right' if ok else 'wrong'] += 1
    if not ok: print('WRONG', k, '\n   right', v, '\n   read ', t, g[:300].replace('\n', ' '))
print(n); sys.exit(0 if n['right'] and not n['wrong'] and not n['unread'] else 1)
