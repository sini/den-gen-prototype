import json,sys,os,glob
# score.py <dir> [-v]: one verdict per cell under <dir>/<group>/<tag>.{json,err,rc} (written by cells.zsh). An `arm-*` cell
# must read another value than its expected one, and one that errors is BROKEN; a `refuse-*` cell must fail with its text in harness/refusals.json; every other cell
# must read its expected value. No cells is a failure to measure.
def diff(a,b,p=''):
    if isinstance(a,dict) and isinstance(b,dict): return ' '.join(x for k in sorted({*a,*b}) for x in [diff(a.get(k),b.get(k),p+'.'+k) if a.get(k)!=b.get(k) else ''] if x)
    return f'{p}: {json.dumps(a)[:80]} != {json.dumps(b)[:80]}' if p and a!=b else ''
D=sys.argv[1]; M=json.load(open(os.path.dirname(os.path.abspath(__file__))+'/refusals.json'))['messages']; bad=[]; n={}; import re
O=json.load(open(os.path.dirname(os.path.abspath(__file__))+'/open.json'))['open']
for rc in sorted(glob.glob(D+'/*/*.rc')):
    g,t=rc[len(D)+1:-3].split('/',1); f=rc[:-3]
    if open(rc).read().strip()!='0':
        e=[l.strip() for l in open(f+'.err') if 'error:' in l]; s='ERROR'; d=(e or ['?'])[-1][:300]
        if t.startswith('arm-'): s='BROKEN'  # a wrong build must give another value; one that does not evaluate shows nothing
        w=M.get(g+'.'+t)
        if t.startswith('refuse-') and w and w in ' '.join(open(f+'.err').read().split()): s='PASS'
    else:
        v=json.load(open(f+'.json')); d=''
        if isinstance(v,dict) and 'pass' in v: s='PASS' if v['pass'] else 'WRONG'; d=json.dumps(v)[:500]
        elif isinstance(v,dict) and 'expr' in v and 'expected' in v:
            ok=v['expr']==v['expected']; s='PASS' if ok!=t.startswith('arm-') else 'WRONG'; d=diff(v['expr'],v['expected']) or 'got '+json.dumps(v['expr'])[:300]+' want '+json.dumps(v['expected'])[:200]
        else: s='WRONG' if t.startswith('refuse-') else 'READ'; d='answered '+json.dumps(v)[:200]
    if any(re.fullmatch(p,g+'.'+t) for p in O): s='CLOSED' if s=='PASS' else 'OPEN'
    n.setdefault(g,{}).setdefault(s,0); n[g][s]+=1
    if s not in('PASS','OPEN') and (s!='READ' or '-v' in sys.argv): bad.append(f'{s} {g}.{t} {d}')
print(*bad,sep='\n'); print(n)
if not n: sys.exit('no cells read')
sys.exit(any(k not in('PASS','OPEN') for v in n.values() for k in v))
