import json,sys,pathlib
p=pathlib.Path(sys.argv[1])
x=json.loads(p.read_text());r=x['reference'];m=x['mutants']
assert len(r)==21 and all(t['pass'] for t in r.values())
for k,c in x['disk'].items(): assert c['expr']==c['expected']==r['custom' if k=='forward' else 'customReverse']['got']['igloo']
reds={k:[n for n,v in a.items() if not v] for k,a in m.items()}
assert all(reds.values()) and set(sum(reds.values(),[]))==set(r)
assert set(k for k in r if k.startswith('test-'))<=set(reds['collapse'])
assert 'repeated' in reds['ordinal'] and 'claims-own' in reds['output']
for k in ('forward','reverse','renamedTwin'):
 assert all(k in reds[t] for t in ('noProvide','noResolve','pending'))
print(p.name,len(r),'green',reds)
for name,v in x['outputs'].items(): assert r['claims-'+name]['got']==v
assert 'foreignAt' in reds['badAt'] and 'includeAt' in reds['noProvide']
p=x['positions']
assert p['full']==p['only'] and p['includeAt']==r['includeAt']['got']
assert {(k,a) for k,v in p['today'].items() for a,t in v.items() if p['only'][k][a]!=t}=={('wrapped','fired')}
assert p['only']['yes']['fired']==['tag-ctl','tag-when'] and p['only']['no']['fired']==['tag-ctl']
assert p['pinned']['named']['static']==p['pinned']['literal']['fired']==['tag-ctl','tag-raw']
