{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  mk = body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.hosts.x86_64-linux.igloo.users = { tux = { }; amy = { }; };
    den.aspects.n = say "n"; den.aspects.f = say "f"; den.aspects.g = say "g"; den.aspects.role = { includes = [ den.aspects.n ]; nixos.boot.kernelParams = [ "x-role" ]; };
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
  bind = p: n: v: { host, ... }: [ (p.resolve { ${n} = v; }) ];
  yn = p: a: { host, ... }: [ (p.include (say (if host.hasAspect a then "host-yes" else "host-no"))) ];
in {
  flake.tests.gt = {
    user-cuts-inside-role = mk ({ den, p, q, ... }: { den.aspects.tux.includes = [ den.aspects.role q.uno den.batteries.user-aspects ]; den.policies.uno = { user, ... }: [ (p.exclude den.aspects.n) ]; den.schema.host.includes = [ q.ask ]; den.policies.ask = yn p den.aspects.n; });
    user-role-control = mk ({ den, p, q, ... }: { den.aspects.tux.includes = [ den.aspects.role den.batteries.user-aspects ]; den.schema.host.includes = [ q.ask ]; den.policies.ask = yn p den.aspects.n; });
    policy-in-role-cuts = mk ({ den, p, q, ... }: { den.aspects.role2.includes = [ den.aspects.f q.c ]; den.policies.c = { host, ... }: [ (p.exclude den.aspects.n) ]; den.schema.host.includes = [ den.aspects.role2 den.aspects.n ]; });
    policy-in-role-cuts-below = mk ({ den, p, q, ... }: { den.aspects.role2.includes = [ den.aspects.n q.c ]; den.policies.c = { host, ... }: [ (p.exclude den.aspects.n) ]; den.schema.host.includes = [ den.aspects.role2 ]; });
    name-two-levels = mk ({ den, p, q, ... }: { den.policies.h = bind p "greeting" "host"; den.policies.u = { user, ... }: [ (p.resolve { greeting = "user"; }) ]; den.policies.r = { user, greeting, ... }: [ (p.include (say "${user.name}-${greeting}")) ]; den.schema.host.includes = [ q.h ]; den.schema.user.includes = [ q.r ]; den.aspects.tux.includes = [ q.u ]; });
    name-two-givers = mk ({ den, p, q, ... }: { den.policies.a = bind p "greeting" "one"; den.policies.b = bind p "greeting" "two"; den.policies.r = { greeting, ... }: [ (p.include (say greeting)) ]; den.schema.host.includes = [ q.a q.b q.r ]; });
    name-two-givers-reversed = mk ({ den, p, q, ... }: { den.policies.a = bind p "greeting" "one"; den.policies.b = bind p "greeting" "two"; den.policies.r = { greeting, ... }: [ (p.include (say greeting)) ]; den.schema.host.includes = [ q.r q.b q.a ]; });
    header-only = mk ({ den, p, q, ... }: { den.policies.s = { host, env ? null, ... }: [ (p.resolve { env = "dev"; }) ]; den.policies.r = { env, ... }: [ (p.include (say env)) ]; den.schema.host.includes = [ q.s q.r ]; });
    own-opens-row = mk ({ den, p, q, ... }: { den.policies.s = { host, env ? null, ... }: [ (p.resolve { env = "dev"; }) ] ++ lib.optional (env != null) (p.include den.aspects.n); den.schema.host.includes = [ q.s q.ask ]; den.policies.ask = yn p den.aspects.n; });
    user-assert-two = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.n den.aspects.g ]; den.schema.user.includes = [ q.a ]; den.policies.a = { host, user, ... }: assert host.hasAspect den.aspects.n; assert host.hasAspect den.aspects.g; [ (p.include (say "m-${user.name}")) ]; });
    host-assert-two = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.n den.aspects.g q.a ]; den.policies.a = { host, ... }: assert host.hasAspect den.aspects.n; assert host.hasAspect den.aspects.g; [ (p.include (say "m")) ]; });
    user-ten-questions = mk ({ den, p, q, ... }: { imports = [ { den.aspects = lib.genAttrs (map (i: "q${toString i}") (lib.range 1 10)) (n: say n); } ]; den.schema.host.includes = map (i: den.aspects."q${toString i}") (lib.range 1 10); den.schema.user.includes = [ q.a ]; den.policies.a = { host, user, ... }: lib.concatMap (i: lib.optional (host.hasAspect den.aspects."q${toString i}") (p.include (say "m${toString i}"))) (lib.range 1 10); });
    # a policy of the host makes a user that holds n; a policy of the host asks
    created-answers-host = mk ({ den, p, q, ... }: { den.schema.job.isEntity = true; den.schema.job.includes = [ den.aspects.n ]; den.policies.toJob = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.host.includes = [ q.toJob q.ask ]; den.policies.ask = yn p den.aspects.n; });
    bare = mk ({ den, p, q, ... }: { den.policies.e = bind p "env" "prod"; den.policies.b = _: [ (p.include (say "bare")) ]; den.policies.c = args: [ (p.include (say "args-${args.env or "none"}")) ]; den.policies.d = args@{ ... }: [ (p.include (say "open-${args.env or "none"}")) ]; den.schema.host.includes = [ q.b q.c q.d q.e ]; });
  };
  flake.tests.gt2 = {
    # second phase, the forwarding battery in place
    name-two-levels = mk ({ den, p, q, ... }: { den.policies.h = bind p "greeting" "host"; den.policies.u = { user, ... }: [ (p.resolve { greeting = "user"; }) ]; den.policies.r = { user, greeting, ... }: [ (p.include (say "${user.name}-${greeting}")) ]; den.schema.host.includes = [ q.h ]; den.aspects.tux.includes = [ q.u q.r den.batteries.user-aspects ]; den.aspects.amy.includes = [ q.r den.batteries.user-aspects ]; });
    name-two-levels-aspect = mk ({ den, p, q, ... }: { den.policies.h = bind p "greeting" "host"; den.policies.u = { user, ... }: [ (p.resolve { greeting = "user"; }) ]; den.schema.host.includes = [ q.h ]; den.aspects.tux.includes = [ q.u ({ user, greeting, ... }: say "${user.name}-${greeting}") den.batteries.user-aspects ]; });
    user-cuts-content = mk ({ den, p, q, ... }: { den.aspects.tux.includes = [ den.aspects.role q.uno den.batteries.user-aspects ]; den.policies.uno = { user, ... }: [ (p.exclude den.aspects.n) ]; });
    user-cuts-control = mk ({ den, p, q, ... }: { den.aspects.tux.includes = [ den.aspects.role den.batteries.user-aspects ]; });
    user-cuts-direct = mk ({ den, p, q, ... }: { den.aspects.tux.includes = [ den.aspects.n q.uno den.batteries.user-aspects ]; den.policies.uno = { user, ... }: [ (p.exclude den.aspects.n) ]; den.schema.host.includes = [ q.ask ]; den.policies.ask = yn p den.aspects.n; });
    ten-questions = mk ({ den, p, q, ... }: { imports = [ { den.aspects = lib.genAttrs (map (i: "q${toString i}") (lib.range 1 10)) (n: say n); } ]; den.schema.host.includes = map (i: den.aspects."q${toString i}") (lib.range 1 10) ++ [ q.a ]; den.policies.a = { host, ... }: lib.concatMap (i: lib.optional (host.hasAspect den.aspects."q${toString i}") (p.include (say "m${toString i}"))) (lib.range 1 10); });
    form3 = mk ({ den, p, q, ... }: { den.policies.s = { env ? "dev", ... }: [ (p.resolve { inherit env; }) ]; den.policies.r = { env, ... }: [ (p.include (say env)) ]; den.schema.host.includes = [ q.s q.r (say "other") ]; });
    all-wait = mk ({ den, p, q, ... }: { den.policies.a = { nobody, ... }: [ (p.include (say "m")) ]; den.schema.host.includes = [ den.aspects.n q.a ]; });
    catches = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.n q.a ]; den.policies.a = { host, ... }: let t = builtins.tryEval (host.hasAspect den.aspects.n); in lib.optional (t.success && t.value) (p.include (say "m")); });
    created-not = mk ({ den, p, q, ... }: { den.schema.job.isEntity = true; den.schema.job.includes = [ den.aspects.n ]; den.policies.toJob = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.host.includes = [ q.toJob q.ask ]; den.policies.ask = { host, ... }: lib.optional (!(host.hasAspect den.aspects.n)) (p.include (say "m")); });
    inline-nested = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.g q.w q.ask ]; den.policies.w = { host, ... }: [ (p.include { includes = lib.optional (host.hasAspect den.aspects.g) den.aspects.n; }) ]; den.policies.ask = yn p den.aspects.n; });
  };
  flake.tests.gt3 = {

    levels = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.policies.h = bind p "greeting" "host"; den.policies.u = { user, ... }: lib.optional (user.name == "tux") (p.resolve { greeting = "user"; }); den.policies.r = { user, greeting, ... }: [ (p.include (say "${user.name}-${greeting}")) ]; den.schema.host.includes = [ q.h ]; den.schema.user.includes = [ q.u q.r ]; });
    levels-aspect = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.policies.h = bind p "greeting" "host"; den.policies.u = { user, ... }: lib.optional (user.name == "tux") (p.resolve { greeting = "user"; }); den.schema.host.includes = [ q.h ]; den.schema.user.includes = [ q.u ]; den.aspects.tux.includes = [ ({ user, greeting, ... }: say "${user.name}-${greeting}") ]; den.aspects.amy.includes = [ ({ user, greeting, ... }: say "${user.name}-${greeting}") ]; });
    user-cuts = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.aspects.tux.includes = [ den.aspects.role q.uno ]; den.policies.uno = { user, ... }: [ (p.exclude den.aspects.n) ]; den.schema.host.includes = [ q.ask ]; den.policies.ask = yn p den.aspects.n; });
    user-cuts-control = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.aspects.tux.includes = [ den.aspects.role ]; den.schema.host.includes = [ q.ask ]; den.policies.ask = yn p den.aspects.n; });
  };
}
