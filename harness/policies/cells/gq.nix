{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  mk = body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.hosts.x86_64-linux.igloo.users = { tux = { }; amy = { }; };
    den.schema.job.isEntity = true;
    den.aspects.n = say "n"; den.aspects.other = say "other";
    den.aspects.igloo.nixos = { host, ... }: { boot.kernelParams = [ "x-has-${if host.hasAspect den.aspects.n then "yes" else "no"}" ]; };
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
  bind = p: n: v: { host, ... }: [ (p.resolve { ${n} = v; }) ];
in {
  flake.tests.gq = {
    # a policy in a role excludes what the host lists itself, both list orders, and at a depth
    role-excludes = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.n den.aspects.role ]; den.aspects.role.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    role-excludes-turned = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.n ]; den.aspects.role.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    role-excludes-own = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role ]; den.aspects.role.includes = [ den.aspects.n q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    aspect-excludes-static = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.n ]; den.aspects.role = { includes = [ den.aspects.other ]; excludes = [ den.aspects.n ]; }; });
    # an aspect excludes a POLICY below itself; the policy is also reached by another road
    aspect-excludes-policy = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.ra ]; den.aspects.ra = { includes = [ den.aspects.rs ]; excludes = [ q.P ]; }; den.aspects.rs.includes = [ q.P den.aspects.other ]; den.policies.P = { host, ... }: [ (p.include den.aspects.n) ]; });
    aspect-excludes-policy-two-roads = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.ra den.aspects.rb ]; den.aspects.ra = { includes = [ den.aspects.rs ]; excludes = [ q.P ]; }; den.aspects.rb.includes = [ den.aspects.rs ]; den.aspects.rs.includes = [ q.P den.aspects.other ]; den.policies.P = { host, ... }: [ (p.include den.aspects.n) ]; });
    # bodies that an exclude discards
    static-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.excludes = [ q.bad ]; den.schema.host.includes = [ q.bad den.aspects.other ]; den.policies.bad = { host, ... }: [ (p.include { }.missing) ]; });
    policy-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.no q.bad den.aspects.other ]; den.policies.no = { host, ... }: [ (p.exclude q.bad) ]; den.policies.bad = { host, ... }: { }.missing; });
    policy-excluded-broken-turned = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.bad q.no den.aspects.other ]; den.policies.no = { host, ... }: [ (p.exclude q.bad) ]; den.policies.bad = { host, ... }: { }.missing; });
    aspect-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.excludes = [ den.aspects.role ]; den.schema.host.includes = [ den.aspects.role den.aspects.other ]; den.aspects.role.includes = [ q.bad ]; den.policies.bad = { host, ... }: { }.missing; });
    # a scope that opens itself
    opens-itself = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.open den.aspects.other ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.job.includes = [ q.again (say "job") ]; den.policies.again = { job, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; });
    # a value for one user
    to-user = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.g ]; den.policies.g = { host, ... }: map (n: p.resolve.to "user" { user = host.users.${n}; team = "team-${n}"; }) [ "tux" "amy" ]; den.schema.user.includes = [ q.u ]; den.policies.u = { user, team, ... }: [ (p.include (say "${user.name}-${team}")) ]; });
    # user with two classes: an aspect function that asks for its class
    two-classes = mk ({ den, p, q, ... }: { den.hosts.x86_64-linux.igloo.users.tux.classes = lib.mkForce [ "homeManager" "user" ]; den.aspects.tux.includes = [ ({ class, ... }: say "class-${class}") ]; den.aspects.igloo.includes = [ den.batteries.user-aspects ]; });
    host-class = mk ({ den, p, q, ... }: { den.schema.host.includes = [ ({ class, ... }: say "class-${class}") ]; });
  };
}
