# Names at a declared host and its users; and what an exclude does to a name.
{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  mk = body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.hosts.x86_64-linux.igloo.users = { tux = { }; amy = { }; };
    den.aspects.n = say "n"; den.aspects.other = say "other"; den.aspects.role = { };
    den.aspects.tux.includes = [ den.batteries.user-aspects ]; den.aspects.amy.includes = [ den.batteries.user-aspects ];
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
  bind = p: n: v: { host, ... }: [ (p.resolve { ${n} = v; }) ];
  read = p: { x ? "0", ... }: [ (p.include (say "got-${x}")) ];
  at = l: { den.schema.host.includes = l; };
in {
  flake.tests.s1n = {
    # an exclude reaches a giver
    cut-plain = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.no q.r ]) ]; den.policies.a = bind p "x" "1"; den.policies.no = { host, ... }: [ (p.exclude q.a) ]; den.policies.r = { x, ... }: [ (p.include (say x)) ]; den.policies.o = { host, ... }: [ ]; });
    cut-plain-optional = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.no q.r ]) ]; den.policies.a = bind p "x" "1"; den.policies.no = { host, ... }: [ (p.exclude q.a) ]; den.policies.r = read p; });
    cut-by-name = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.b q.no q.r den.aspects.other ]) ]; den.policies.a = bind p "x" "1"; den.policies.b = bind p "y" "1"; den.policies.no = { y, ... }: [ (p.exclude q.a) ]; den.policies.r = { x, ... }: [ (p.include (say x)) ]; });
    cut-by-name-control = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.b q.r den.aspects.other ]) ]; den.policies.a = bind p "x" "1"; den.policies.b = bind p "y" "1"; den.policies.r = { x, ... }: [ (p.include (say x)) ]; });
    cut-chain = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.b q.no q.r q.s den.aspects.other ]) ]; den.policies.a = bind p "x" "1"; den.policies.b = { x, ... }: [ (p.resolve { y = x; }) ]; den.policies.no = { y, ... }: [ (p.exclude q.r) ]; den.policies.r = { x, ... }: [ (p.resolve { z = x; }) ]; den.policies.s = { z, ... }: [ (p.include (say z)) ]; });
    cut-itself = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.no den.aspects.other ]) ]; den.policies.a = bind p "x" "1"; den.policies.no = { x, ... }: [ (p.exclude q.a) ]; });
    cut-role = mk ({ den, p, q, ... }: { imports = [ (at [ den.aspects.role q.no q.r den.aspects.other ]) ]; den.aspects.role.includes = [ q.a ]; den.policies.a = bind p "x" "1"; den.policies.no = { host, ... }: [ (p.exclude den.aspects.role) ]; den.policies.r = { x, ... }: [ (p.include (say x)) ]; });
    # names
    levels = mk ({ den, p, q, ... }: { imports = [ (at [ q.h ]) ]; den.policies.h = bind p "g" "host"; den.policies.u = { user, ... }: [ (p.resolve { g = "user"; }) ]; den.policies.r = { user, g, ... }: [ (p.include (say "${user.name}-${g}")) ]; den.aspects.tux.includes = [ q.u q.r ]; den.aspects.amy.includes = [ q.r ]; });
    levels-host = mk ({ den, p, q, ... }: { imports = [ (at [ q.h ]) ]; den.policies.h = bind p "g" "host"; den.policies.r = { user, g, ... }: [ (p.include (say "${user.name}-${g}")) ]; den.aspects.tux.includes = [ q.r ]; den.aspects.amy.includes = [ q.r ]; });
    twice-unequal = mk ({ den, p, q, ... }: { imports = [ (at [ q.a q.b q.r ]) ]; den.policies.a = bind p "x" "1"; den.policies.b = bind p "x" "2"; den.policies.r = { x, ... }: [ (p.include (say x)) ]; });
    header-only = mk ({ den, p, q, ... }: { imports = [ (at [ q.s q.r ]) ]; den.policies.s = { host, env ? null, ... }: [ (p.resolve { env = "dev"; }) ]; den.policies.r = { env, ... }: [ (p.include (say env)) ]; });
    header-default = mk ({ den, p, q, ... }: { imports = [ (at [ q.s q.t den.aspects.other ]) ]; den.policies.s = { env ? "dev", ... }: [ (p.resolve { inherit env; }) ]; den.policies.t = { env, ... }: [ (p.include (say "present")) ]; });
    all-wait = mk ({ den, p, q, ... }: { imports = [ (at [ den.aspects.n q.a ]) ]; den.policies.a = { nobody, ... }: [ (p.include (say "m")) ]; });
    ladder = mk ({ den, p, q, ... }: { den.policies = { z = bind p "x0" "v"; r = { x3, ... }: [ (p.include (say x3)) ]; a0 = { x0, ... }: [ (p.resolve { x1 = x0; }) ]; b0 = { x0, ... }: [ (p.resolve { x1 = x0; }) ]; a1 = { x1, ... }: [ (p.resolve { x2 = x1; }) ]; b1 = { x1, ... }: [ (p.resolve { x2 = x1; }) ]; a2 = { x2, ... }: [ (p.resolve { x3 = x2; }) ]; b2 = { x2, ... }: [ (p.resolve { x3 = x2; }) ]; }; den.schema.host.includes = [ q.z q.a0 q.b0 q.a1 q.b1 q.a2 q.b2 q.r ]; });
    bare = mk ({ den, p, q, ... }: { imports = [ (at [ q.s q.w ]) ]; den.policies.s = bind p "x" "1"; den.policies.w = _: [ (p.include (say "bare")) ]; });
  };
}
