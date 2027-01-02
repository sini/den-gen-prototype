import json, os, sys
out_dir, den_path, suite, ci = sys.argv[1:5]
rows = [json.loads(l) for l in open(f"{out_dir}/eval.jsonl")]
cells = [r['attr'] for r in rows if (r.get('name') or '').startswith(('PASS_ERR_TRYEVAL-', 'NIXUNIT-'))]
with open(f"{out_dir}/verify-cells.txt", 'w') as f:
    for c in cells:
        f.write(c + '\n')
vf = f"{out_dir}/verify-flake"
os.makedirs(vf, exist_ok=True)
entries = []
for i, c in enumerate(cells):
    full = f"{suite}.{c}" if suite else c
    parts = full.split('.')
    path_expr = ' '.join(f'"{p}"' for p in parts)
    safe = "test_{:03d}__{}".format(i, c.replace(".", "__").replace("'", "_q_"))
    entries.append(f'    "{safe}" = get [ {path_expr} ];')
flake_nix = f'''{{
  inputs = {{
    den.url = "{den_path}";
    ci = {{
      url = "{ci}";
      inputs.den.follows = "den";
    }};
  }};
  outputs = {{ ci, ... }}:
    let
      get = path: builtins.foldl' (acc: k: acc.${{k}}) ci.tests path;
    in {{
      tests = {{
{chr(10).join(entries)}
      }};
    }};
}}
'''
with open(f"{vf}/flake.nix", 'w') as f:
    f.write(flake_nix)
print(f"Prepared verify-flake with {len(entries)} cells")
