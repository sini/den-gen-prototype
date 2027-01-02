# Cells for one decision at every place. By delivery (kernelParams, or a sheet built from the place) and
# by question (hasAspect in the host's own module: x-has-*). One right answer each: witnesses.tsv beside this file.
{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  base = users: body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.hosts.x86_64-linux.igloo.users = lib.genAttrs users (_: { });
    den.schema.job.isEntity = true; den.schema.audit.description = "a second kind";
    den.aspects.n = say "n"; den.aspects.other = say "other";
    den.aspects.igloo.nixos = { host, ... }: { boot.kernelParams = [ "x-has-${if host.hasAspect den.aspects.n then "yes" else "no"}" ]; };
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
  mk = base [ "tux" ];
  two = base [ "tux" "amy" ];
  bind = p: n: v: { host, ... }: [ (p.resolve { ${n} = v; }) ];
  ask = p: n: { host, ... }: [ (p.include n) ];
  # a sheet: what is built from a place, without a system
  marksOf = modules: lib.sort lib.lessThan (lib.evalModules { modules = (builtins.filter (m: !(m ? nixpkgs)) modules) ++ [ { config._module.check = false; options.marks = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; }; } ]; }).config.marks;
  mark = s: { sheet.marks = [ s ]; };
  sheet = p: n: p.instantiate { name = n; class = "sheet"; intoAttr = [ "out" n ]; instantiate = { modules, ... }: marksOf modules; };
  out = body: denTest ({ den, config, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.classes.sheet.description = "a sheet"; den.schema.job.isEntity = true;
    den.hosts.x86_64-linux.igloo.users = { tux = { }; amy = { }; };
    expr = builtins.mapAttrs (_: v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "REFUSED") (config.flake.out or { });
  });
  numbers = n: map toString (lib.range 1 n);
in {
  flake.tests.u = {
    # ── an exclude acts below its place ──
    role-excludes = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.n den.aspects.role ]; den.aspects.role.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    role-excludes-turned = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.n ]; den.aspects.role.includes = [ q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    role-excludes-own = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role ]; den.aspects.role.includes = [ den.aspects.n q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    # the role brings n too, and the root lists it: the root's stays, one delivery
    role-excludes-both = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.n ]; den.aspects.role.includes = [ den.aspects.n q.no ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    # another role brings it by its own road
    role-excludes-other-road = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.role2 ]; den.aspects.role.includes = [ den.aspects.n q.no ]; den.aspects.role2.includes = [ den.aspects.n ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    # deeper below the role
    role-excludes-deep = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role ]; den.aspects.role.includes = [ den.aspects.mid q.no ]; den.aspects.mid.includes = [ den.aspects.n den.aspects.other ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });
    # a policy excluded from inside a role: the host's own listing of it stays
    role-excludes-policy = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.give den.aspects.role ]; den.aspects.role.includes = [ q.no ]; den.policies.give = ask p den.aspects.n; den.policies.no = { host, ... }: [ (p.exclude q.give) ]; });
    role-excludes-policy-own = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.other ]; den.aspects.role.includes = [ q.give q.no ]; den.policies.give = ask p den.aspects.n; den.policies.no = { host, ... }: [ (p.exclude q.give) ]; });
    # the host's own exclude stays machine-wide
    host-excludes = mk ({ den, p, q, ... }: { den.schema.host.includes = [ den.aspects.role den.aspects.n q.no den.aspects.other ]; den.aspects.role.includes = [ den.aspects.n ]; den.policies.no = { host, ... }: [ (p.exclude den.aspects.n) ]; });

    # ── a whole context is one application to the closed scope ──
    whole-reads = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w ]; den.policies.w = args: [ (p.include (say args.host.name)) ]; });
    whole-reads-late = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.g ]; den.policies.g = bind p "a" "1"; den.policies.w = args: [ (p.include (say (if args ? a then "there" else "absent"))) ]; });
    whole-reads-late-turned = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.g q.w ]; den.policies.g = bind p "a" "1"; den.policies.w = args: [ (p.include (say (if args ? a then "there" else "absent"))) ]; });
    whole-named-reads-late = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.g ]; den.policies.g = bind p "a" "1"; den.policies.w = args@{ host, ... }: [ (p.include (say (args.a or "absent"))) ]; });
    whole-user-reads-hosts = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.g ]; den.schema.user.includes = [ q.w ]; den.policies.g = bind p "a" "1"; den.policies.w = args: lib.optional (args ? user) (p.include (say (if args ? a then "there" else "absent"))); });
    whole-binds = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = args: [ (p.resolve { a = "1"; }) ]; den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    whole-binds-unread = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w den.aspects.other ]; den.policies.w = args: [ (p.resolve { a = "1"; }) ]; });
    whole-named-binds = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = args@{ host, ... }: [ (p.resolve { a = "1"; }) ]; den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    dots-binds = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = { ... }: [ (p.resolve { a = "1"; }) ]; den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    whole-binds-unless = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = args: lib.optional (!(args ? a)) (p.resolve { a = "1"; }); den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    whole-excludes-giver = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.g q.r ]; den.policies.g = bind p "a" "1"; den.policies.w = args: lib.optional (args ? a) (p.exclude q.g); den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    whole-excludes-other = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.h q.g ]; den.policies.g = bind p "a" "1"; den.policies.h = ask p den.aspects.n; den.policies.w = args: [ (p.exclude q.h) (p.include (say (args.a or "absent"))) ]; });
    whole-includes = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w ]; den.policies.w = args: [ (p.include den.aspects.n) ]; });
    whole-includes-giver = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.aspects.carrier.includes = [ q.g ]; den.policies.g = bind p "a" "1"; den.policies.w = args: [ (p.include den.aspects.carrier) ]; den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
    whole-opens = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w ]; den.policies.w = args: lib.optional (!(args ? job)) (p.resolve.to "job" { job.name = "j"; }); den.schema.job.includes = [ ({ job, ... }: say "job-${job.name}") ]; });
    kept-by-itself = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.Q q.T2 q.T q.rd ]; den.policies.Q = { a ? null, ... }: lib.optional (a == null) (p.resolve { s = "1"; }); den.policies.T2 = args: lib.optional (args ? s) (p.resolve { s = "1"; }); den.policies.T = args: [ (p.resolve { a = "1"; }) ]; den.policies.rd = { s, ... }: [ (p.include (say "s-stands")) ]; });
    # a primop and a published header that names less than the body reads: neither may pass for a policy that reads nothing
    published-less = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.g ]; den.policies.g = bind p "a" "1"; den.policies.w = lib.setFunctionArgs ({ host, a ? "absent", ... }: [ (p.include (say a)) ]) { host = false; }; });

    # ── C1: a value named to one user; C3: a scope that opens itself; C2: discarded bodies ──
    to-user = two ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.g ]; den.policies.g = { host, ... }: map (n: p.resolve.to "user" { user = host.users.${n}; team = "team-${n}"; }) [ "tux" "amy" ]; den.schema.user.includes = [ q.u ]; den.policies.u = { user, team, ... }: [ (p.include (say "${user.name}-${team}")) ]; });
    to-user-one = two ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.g ]; den.policies.g = { host, ... }: [ (p.resolve.to "user" { user = host.users.tux; team = "t"; }) ]; den.schema.user.includes = [ q.u ]; den.policies.u = { user, team, ... }: [ (p.include (say "${user.name}-${team}")) ]; });
    opens-itself = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.open den.aspects.other ]; den.policies.open = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.schema.job.includes = [ q.again (say "job") ]; den.policies.again = { job, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; });
    aspect-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.excludes = [ den.aspects.role ]; den.schema.host.includes = [ den.aspects.role den.aspects.other ]; den.aspects.role.includes = [ q.bad ]; den.policies.bad = { host, ... }: { }.missing; });
    kind-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.excludes = [ q.bad ]; den.schema.host.includes = [ q.bad den.aspects.other ]; den.policies.bad = { host, ... }: { }.missing; });
    above-excluded-broken = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.no den.aspects.other ]; den.policies.no = { host, ... }: [ (p.exclude q.bad) ]; den.schema.user.includes = [ q.bad ]; den.policies.bad = { user, ... }: { }.missing; });

    # ── C5: a ring refuses what depends on it; C6: what is undecided above is refused below ──
    ring-and-unrelated = out ({ den, p, q, ... }: { den.schema.host.includes = [ q.P q.Q q.o q.d ]; den.policies.P = { host, ... }: [ (p.exclude q.Q) (p.resolve { v = "p"; }) ]; den.policies.Q = { host, ... }: [ (p.exclude q.P) ]; den.policies.o = { host, ... }: [ (p.instantiate { name = "o"; class = "sheet"; intoAttr = [ "out" "o" ]; instantiate = _: "served"; }) ]; den.policies.d = { v, ... }: [ (p.instantiate { name = "d"; class = "sheet"; intoAttr = [ "out" "d" ]; instantiate = _: "served-${v}"; }) ]; });
    waiting-under-ring = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.P q.Q q.w ]; den.policies.P = { host, ... }: [ (p.exclude q.Q) (p.exclude q.w) ]; den.policies.Q = { host, ... }: [ (p.exclude q.P) ]; den.policies.w = { user, ... }: [ (p.include (say "w")) ]; den.schema.user.includes = [ q.o ]; den.policies.o = { user, ... }: [ (p.include (say "o")) ]; });

    # the same, asked at the user's own place: not "only o"
    waiting-under-ring-user = out ({ den, p, q, ... }: { den.schema.host.includes = [ q.P q.Q q.w ]; den.policies.P = { host, ... }: [ (p.exclude q.Q) (p.exclude q.w) ]; den.policies.Q = { host, ... }: [ (p.exclude q.P) ]; den.policies.w = { user, ... }: [ (p.include (mark "w")) ];
      den.schema.user.includes = [ (mark "o") q.s ]; den.policies.s = { user, ... }: [ (sheet p "s-${user.name}") ]; });
    waiting-under-ring-control = out ({ den, p, q, ... }: { den.schema.host.includes = [ q.P q.Q q.w ]; den.policies.P = { host, ... }: [ ]; den.policies.Q = { host, ... }: [ ]; den.policies.w = { user, ... }: [ (p.include (mark "w")) ];
      den.schema.user.includes = [ (mark "o") q.s ]; den.policies.s = { user, ... }: [ (sheet p "s-${user.name}") ]; });
    # what a policy gives only without a name goes when somebody gives the name, in both list orders
    view-withdrawn = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.Q q.g q.rd ]; den.policies.Q = { a ? null, ... }: lib.optional (a == null) (p.resolve { s = "1"; }); den.policies.g = bind p "a" "1"; den.policies.rd = { s, ... }: [ (p.include (say "s-stands")) ]; });
    view-withdrawn-turned = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.rd q.g q.Q ]; den.policies.Q = { a ? null, ... }: lib.optional (a == null) (p.resolve { s = "1"; }); den.policies.g = bind p "a" "1"; den.policies.rd = { s, ... }: [ (p.include (say "s-stands")) ]; });

    # ── counts: the ladder of 12, and the maximum of optional names ──
    ladder = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.s0 q.end ] ++ lib.concatMap (i: [ q."a${i}" q."b${i}" ]) (numbers 12);
      den.policies = { s0 = bind p "k0" "0"; end = { k12, ... }: [ (p.include (say k12)) ]; } // lib.listToAttrs (lib.concatMap (i: map (l: { name = "${l}${toString i}"; value = lib.setFunctionArgs (a: [ (p.resolve { "k${toString i}" = toString i; }) ]) { "k${toString (i - 1)}" = false; }; }) [ "a" "b" ]) (lib.range 1 12)); });
    ten-optional = mk ({ den, p, q, ... }: { den.schema.host.includes = map (i: q."g${i}") (numbers 10) ++ [ q.many ];
      den.policies = lib.listToAttrs (map (i: { name = "g${i}"; value = bind p "k${i}" i; }) (numbers 10)) // { many = lib.setFunctionArgs (a: [ (p.include (say (toString (builtins.length (builtins.attrNames a))))) ]) (lib.genAttrs (map (i: "k${i}") (numbers 10)) (_: true) // { host = false; }); }; });

    # ── B5: one policy at a host and at its user fires once, and every place that lists it brings its own sheet ──
    listed-twice = out ({ den, p, q, ... }: { den.schema.host.includes = [ q.s (mark "host") ]; den.schema.user.includes = [ ({ user, ... }: mark user.name) ({ user, ... }: { includes = lib.optional (user.name == "tux") q.s; }) ]; den.policies.s = { host, ... }: [ (sheet p "s") ]; });
    # ── B6: what a policy adds to a declared user reaches that user's own content ──
    declared-user = out ({ den, p, q, ... }: { den.schema.host.includes = [ q.one q.two ]; den.policies.one = { host, ... }: [ (p.resolve.to.withIncludes "user" [ (mark "from-one") ] { user = host.users.tux; }) ]; den.policies.two = { host, ... }: [ (p.resolve.to.withIncludes "user" [ (mark "from-two") ] { user = host.users.tux; }) ];
      den.schema.user.includes = [ ({ user, ... }: mark user.name) q.s ]; den.policies.s = { user, ... }: [ (sheet p "s-${user.name}") ]; });
    # ── unlike records of one scope ──
    unlike-openers = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.one q.two den.aspects.other ]; den.policies.one = { host, ... }: [ (p.resolve.to "job" { job = { name = "j"; size = 1; }; }) ]; den.policies.two = { host, ... }: [ (p.resolve.to "job" { job = { name = "j"; size = 2; }; }) ]; den.schema.job.includes = [ ({ job, ... }: say "job-${toString job.size}") ]; });
    # ── laziness: an unrelated broken policy that waits for ever stays unread ──
    broken-neighbour = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.bad q.r q.g ]; den.policies.bad = { nobody, ... }: { }.missing; den.policies.g = bind p "a" "1"; den.policies.r = { a, ... }: [ (p.include (say a)) ]; });
  };
}
