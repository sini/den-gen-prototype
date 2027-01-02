let
  mk = x: { name="p";fn = {host,...}: x; };
  p = mk 1;
  sameTextA = { name="p";fn = {host,...}: 1; };
  sameTextB = { name="p";fn = {host,...}: 1; };
  copy = q: q // {};
  rebuild = q: {inherit (q) name fn;};
  fresh = q: {inherit (q) name;fn = ctx: q.fn ctx;};
  slot = q: builtins.intersectAttrs {fn=null;} q;
  cases = {
    twice = [p p];
    texts = [sameTextA sameTextB];
    factory = [(mk 1) (mk 1)];
    capture = [p (mk 2)];
    overlay = [p (copy p)];
    rebuild = [p (rebuild p)];
    closure = [p (fresh p)];
    direct = [p { inherit (p) name; fn=p.fn; }];
  };
in builtins.mapAttrs (_: pair: {
  same = slot (builtins.head pair)==slot (builtins.elemAt pair 1);
  values = map (q: q.fn {host={};}) pair;
  sites = map (q: let loc=builtins.unsafeGetAttrPos "fn" q; in if loc==null then null else [loc.line loc.column]) pair;
}) cases
