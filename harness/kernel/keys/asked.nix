# What a policy does with a name it may have: an exclude that came out without reading the name is settled, as one
# whose header does not name it. Wrong programs first. The host igloo has the user tux.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  with' = f: _: { mod = [ (s@{ den, ... }: let a = { A = den.aspects; q = den.policies; p = den.lib.policy; }; in { imports = [ (f a) ];
      den.aspects.n = m "n"; den.aspects.o = m "o"; den.schema.job.isEntity = true;
      # an aspect whose policy cannot be asked
      den.aspects.r = m "r" // { includes = [ a.q.bad ]; }; den.policies.bad = { host, ... }: abort "READ";
      den.policies.g = { host, ... }: [ (a.p.resolve { k = "h"; }) ]; 
      den.aspects.rg = m "rg" // { includes = [ a.q.g ]; }; den.policies.wk = { k, ... }: [ (a.p.include (m "wk-${k}")) ];
      den.policies.hu = { host, user, ... }: [ (a.p.include (m "hu")) ]; }) ];
    ask = { host, tux, ... }: let t = v: let r = builtins.tryEval v; in if r.success then r.value else "refused"; in { h = t host; t = t tux; }; };
  # the host lists a policy x and these
  cut = x: list: with' (a: { den.policies.x = x a; den.aspects.igloo.includes = [ a.q.x ] ++ list a; });
in
{
  # a misspelt name keeps the policy away, and its exclude; what is no aspect is refused; a ring is one, whatever the header says
  wrong-name = cut ({ A, p, ... }: { hots, k ? null, ... }: [ (p.exclude A.o) ]) ({ A, ... }: [ A.o A.n ]);
  wrong-reference = cut ({ p, ... }: { host, k ? null, ... }: [ (p.exclude "o") ]) ({ A, ... }: [ A.o A.n ]);
  wrong-effect = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.o) { nonsense = 1; } ]) ({ A, ... }: [ A.o A.n ]);
  ring-read = cut ({ A, p, ... }: { host, k ? null, ... }: lib.optional (k != null) (p.exclude A.rg)) ({ A, ... }: [ A.rg A.n ]);
  ring-needs = cut ({ A, p, ... }: { k, m ? null, ... }: [ (p.exclude A.rg) ]) ({ A, ... }: [ A.rg A.n ]);
  ring-two = with' ({ A, q, p, ... }: { den.policies.x = { host, k ? null, ... }: [ (p.exclude q.y) ]; den.policies.y = { host, k ? null, ... }: [ (p.exclude q.x) ]; den.aspects.igloo.includes = [ q.x q.y A.n ]; });
  ring-itself = cut ({ A, q, p, ... }: { host, k ? null, ... }: [ (p.exclude q.x) (p.exclude A.o) ]) ({ A, ... }: [ A.o A.n ]);
  # settled: nobody asks what it takes
  header = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) ]) ({ A, ... }: [ A.r A.n ]);
  condition = cut ({ A, p, ... }: { host, k ? null, ... }: lib.optional (host.name == "igloo") (p.exclude A.r)) ({ A, ... }: [ A.r A.n ]);
  value = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) (p.include (m (if k == null then "none" else "has"))) ]) ({ A, ... }: [ A.r A.n ]);
  beside-read = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) (p.include (if k == null then A.o else A.n)) ]) ({ A, ... }: [ A.r ]);
  beside-policy = cut ({ A, q, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) (p.include q.hu) ]) ({ A, ... }: [ A.r A.n ]);
  beside-asker = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) ]) ({ A, q, ... }: [ q.wk A.r A.n ]);
  given = cut ({ A, p, ... }: { host, k ? null, ... }: [ (p.exclude A.r) ]) ({ A, q, ... }: [ q.g q.wk A.r A.n ]);
  needs-given = cut ({ A, p, ... }: { k, l ? null, ... }: [ (p.exclude A.r) ]) ({ A, q, ... }: [ q.g A.r A.n ]);
  giver = cut ({ q, p, ... }: { host, k ? null, ... }: [ (p.exclude q.g) ]) ({ A, q, ... }: [ q.wk q.g A.n ]);
  # who says it is cut himself: what he takes stands
  chain = with' ({ A, q, p, ... }: { den.policies.x = { host, k ? null, ... }: [ (p.exclude A.rg) ]; den.policies.y = { host, k ? null, ... }: [ (p.exclude q.x) ]; den.aspects.igloo.includes = [ q.wk q.x q.y A.rg A.n ]; });
  brought = with' ({ A, q, p, ... }: { den.policies.b = { host, ... }: [ (p.include q.x) ]; den.policies.x = { host, k ? null, ... }: [ (p.exclude A.rg) ]; den.aspects.igloo.includes = [ q.b q.wk A.rg A.n ]; });
  at-user = with' ({ A, q, p, ... }: { den.policies.x = { user, k ? null, ... }: [ (p.exclude A.r) ]; den.aspects.tux.includes = [ q.x A.r A.n ]; });
}
