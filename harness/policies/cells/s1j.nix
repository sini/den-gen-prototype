# One joint decision: names, firing, excludes, places. Delivery (kernelParams) and a real question (hasAspect in the host's own class module).
{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  mk = body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ]; den.hosts.x86_64-linux.igloo.users.tux = { };
    den.schema.job.isEntity = true; den.schema.audit.description = "a second kind";
    den.aspects.n = say "n"; den.aspects.other = say "other"; den.aspects.got = { nixos = { }; };
    den.aspects.igloo.nixos = { host, ... }: { boot.kernelParams = [ "x-has-${if host.hasAspect den.aspects.n then "yes" else "no"}" ]; };
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
  bind = p: n: { host, ... }: [ (p.resolve { ${n} = n; }) ];
  H = l: { den.schema.host.includes = l; };
  cycle = p: q: { a = bind p "x"; b = bind p "y"; no = { y, ... }: [ (p.exclude q.a) ]; r = { x, ... }: [ (p.include q.nn) ]; };
in {
  flake.tests.s1j = {
    joint = mk ({ den, p, q, ... }: { imports = [ (H [ q.a q.b q.no q.r den.aspects.other ]) ]; den.policies.a = bind p "x"; den.policies.b = bind p "y"; den.policies.no = { y, ... }: [ (p.exclude q.a) ]; den.policies.r = { x, ... }: [ (p.include den.aspects.n) ]; });
    joint-turned = mk ({ den, p, q, ... }: { imports = [ (H [ den.aspects.other q.r q.no q.b q.a ]) ]; den.policies.a = bind p "x"; den.policies.b = bind p "y"; den.policies.no = { y, ... }: [ (p.exclude q.a) ]; den.policies.r = { x, ... }: [ (p.include den.aspects.n) ]; });
    joint-withdrawn = mk ({ den, p, q, ... }: { imports = [ (H [ q.a q.b q.no q.nono q.r den.aspects.other ]) ]; den.policies.a = bind p "x"; den.policies.b = bind p "y"; den.policies.no = { y, ... }: [ (p.exclude q.a) ]; den.policies.nono = { host, ... }: [ (p.exclude q.b) ]; den.policies.r = { x, ... }: [ (p.include den.aspects.n) ]; });
    joint-broken = mk ({ den, p, q, ... }: { imports = [ (H [ q.a q.b q.no q.bad q.r den.aspects.other ]) ]; den.policies.a = bind p "x"; den.policies.b = bind p "y"; den.policies.no = { y, ... }: [ (p.exclude q.a) ]; den.policies.bad = { x, ... }: throw "BROKEN"; den.policies.r = { x, ... }: [ (p.include den.aspects.n) ]; });
    late = mk ({ den, p, q, ... }: { imports = [ (H [ q.r q.c q.b ]) ]; den.policies.b = bind p "y"; den.policies.c = { y, ... }: [ (p.resolve { x = y; }) ]; den.policies.r = { x, ... }: [ (p.include den.aspects.n) ]; });
    # routes: `a` excludes x below itself; `b` brings s without that; a policy stands in x; another policy takes b away
    routes = mk ({ den, p, q, ... }: { imports = [ (H [ den.aspects.ra den.aspects.rb q.no ]) ]; den.aspects.ra = { excludes = [ den.aspects.rx ]; includes = [ den.aspects.rs ]; }; den.aspects.rb.includes = [ den.aspects.rs ]; den.aspects.rs.includes = [ den.aspects.rx ]; den.aspects.rx = say "rx" // { includes = [ q.P ]; }; den.policies.P = { host, ... }: [ (p.include den.aspects.n) ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.rb) ]; });
    routes-control = mk ({ den, p, q, ... }: { imports = [ (H [ den.aspects.ra den.aspects.rb ]) ]; den.aspects.ra = { excludes = [ den.aspects.rx ]; includes = [ den.aspects.rs ]; }; den.aspects.rb.includes = [ den.aspects.rs ]; den.aspects.rs.includes = [ den.aspects.rx ]; den.aspects.rx = say "rx" // { includes = [ q.P ]; }; den.policies.P = { host, ... }: [ (p.include den.aspects.n) ]; });
    # a policy that stands in a role excludes what the host lists itself
    role-excludes = mk ({ den, p, q, ... }: { imports = [ (H [ den.aspects.n den.aspects.role ]) ]; den.aspects.role.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    # opened scopes
    opens = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.a ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.a = bind p "x"; den.schema.job.includes = [ q.r ]; den.policies.r = { job, x, ... }: [ (p.include (say "${job.name}-${x}")) ]; });
    opens-waits = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.r ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.r = { job, ... }: [ (p.include (say "w-${job.name}")) ]; });
    opens-nearest = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.a ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.a = bind p "x"; den.schema.job.includes = [ q.r q.near ]; den.policies.near = { job, ... }: [ (p.resolve { x = "near"; }) ]; den.policies.r = { job, x, ... }: [ (p.include (say "${x}")) ]; });
    opener-excluded = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.no den.aspects.other ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.no = { host, ... }: [ (p.exclude q.open) ]; den.schema.job.includes = [ (say "job") ]; });
    opener-excludes = mk ({ den, p, q, ... }: { imports = [ (H [ q.open ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) (p.exclude q.r) ]; den.schema.job.includes = [ q.r (say "job") ]; den.policies.r = { job, ... }: [ (p.include (say "r")) ]; });
    below-excludes = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.r ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.job.includes = [ q.no (say "job") ]; den.policies.no = { job, ... }: [ (p.exclude q.r) ]; den.policies.r = { host, ... }: [ (p.include (say "r")) ]; });
    two-openers = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.open2 q.no ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.open2 = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.policies.no = { host, ... }: [ (p.exclude q.open) ]; den.schema.job.includes = [ (say "job") ]; });
    # one policy at two distances
    twice-listed = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.r ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.job.includes = [ q.r ]; den.policies.r = { job, ... }: [ (p.include (say "r")) ]; });
    twice-near-cut = mk ({ den, p, q, ... }: { imports = [ (H [ q.open q.r ]) ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.job.includes = [ q.r (say "job") ]; den.schema.job.excludes = [ q.r ]; den.policies.r = { job, ... }: [ (p.include (say "r")) ]; });
    # a second kind at one place: its exclude holds for what it brings
    second-kind = mk ({ den, p, q, ... }: { imports = [ (H [ q.toAudit q.r ]) ]; den.policies.toAudit = { host, ... }: [ (p.resolve.to "audit" { inherit host; }) ]; den.schema.audit.includes = [ q.s q.no ]; den.policies.no = { host, ... }: [ (p.exclude q.r) (p.exclude q.s) ]; den.policies.r = { host, ... }: [ (p.include (say "r")) ]; den.policies.s = { host, ... }: [ (p.include (say "s")) ]; });
    second-kind-names = mk ({ den, p, q, ... }: { imports = [ (H [ q.toAudit q.r ]) ]; den.policies.toAudit = { host, ... }: [ (p.resolve.to "audit" { inherit host; }) ]; den.schema.audit.includes = [ q.s ]; den.policies.s = { host, ... }: [ (p.resolve { x = "audited"; }) ]; den.policies.r = { x, ... }: [ (p.include (say x)) ]; });
  };
}
