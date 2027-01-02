# What no host's module shows: the packages of two systems, whose content is no entity's, and sheets built from a scope below a host.
#   sys-*    <system> -> which of the packages n and m it has; an exclude is said for x86_64-linux alone
#   sheet-*  <sheet> -> its marks, or "refused"; the hosts are igloo and iceberg
{ denTest, lib, inputs, ... }:
let
  pk = n: { packages.${n} = builtins.derivation { name = n; system = "x86_64-linux"; builder = "/bin/sh"; }; };
  sys = expected: body: denTest ({ den, config, ... }: let p = den.lib.policy; q = den.policies; A = den.aspects; in {
    imports = [ inputs.den.flakeOutputs.packages (body { inherit den p q A; }) ];
    den.systems = [ "x86_64-linux" "aarch64-linux" ]; den.aspects.n = pk "n"; den.aspects.m = pk "m";
    den.policies.no = { system, ... }: lib.optional (system == "x86_64-linux") (p.exclude den.aspects.n);
    expr = builtins.toJSON (builtins.mapAttrs (_: v: builtins.filter (n: builtins.elem n [ "m" "n" ]) (builtins.attrNames v)) (lib.getAttrs [ "x86_64-linux" "aarch64-linux" ] config.flake.packages));
    expected = builtins.toJSON expected;
  });
  both = x: a: { x86_64-linux = x; aarch64-linux = a; };
  marksOf = modules: (lib.evalModules { modules = modules ++ [ { config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw; options.marks = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; }; } ]; }).config.marks;
  say = s: { sheet.marks = [ s ]; };
  sheet = expected: body: denTest ({ den, config, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ];
    den.classes.sheet.description = "a sheet"; den.schema.job.isEntity = true; den.aspects.n = say "n"; den.aspects.m = say "m";
    den.hosts.x86_64-linux = { igloo.users.tux = { }; iceberg.users.cat = { }; };
    den.policies.J = { host, ... }: [ (p.resolve.to "job" { job.name = "j-${host.name}"; }) ];
    den.policies.built = { job, ... }: [ (p.instantiate { inherit (job) name; class = "sheet"; intoAttr = [ "sheets" job.name ]; instantiate = { modules, ... }: marksOf (builtins.filter (m: !(m ? nixpkgs)) modules); }) ];
    expr = builtins.toJSON (builtins.mapAttrs (_: v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then lib.sort lib.lessThan r.value else "refused") config.flake.sheets);
    expected = builtins.toJSON expected;
  });
  # at igloo two policies exclude each other, and one of them `what` as well
  ring = what: { den, p, q, ... }: { den.schema.host.includes = [ q.a q.b ]; den.policies.a = { host, ... }: lib.optionals (host.name == "igloo") [ (p.exclude q.b) (p.exclude (what den)) ]; den.policies.b = { host, ... }: lib.optional (host.name == "igloo") (p.exclude q.a); };
  users = read: expected: body: list: denTest ({ den, config, ... }: let args = { inherit den; p = den.lib.policy; q = den.policies; }; safe = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused"; in {
    imports = [ (body args) ]; den.schema.user.includes = list args;
    den.classes.sheet.description = "a sheet"; den.aspects.n = say "n"; den.aspects.m = say "m"; den.hosts.x86_64-linux = { igloo.users.tux = { }; iceberg.users.cat = { }; };
    den.policies.U = { user, ... }: [ (args.p.include den.aspects.n) ];
    den.policies.sheetOf = { user, ... }: [ (args.p.instantiate { inherit (user) name; class = "sheet"; intoAttr = [ "sheets" user.name ]; instantiate = { modules, ... }: marksOf (builtins.filter (m: !(m ? nixpkgs)) modules); }) ];
    expr = builtins.toJSON (builtins.mapAttrs (_: safe) (read den config)); expected = builtins.toJSON expected;
  });
  userSheet = users (_: config: builtins.mapAttrs (_: lib.sort lib.lessThan) config.flake.sheets);
  userAsks = users (den: _: { tux = den.hosts.x86_64-linux.igloo.users.tux.hasAspect den.aspects.n; cat = den.hosts.x86_64-linux.iceberg.users.cat.hasAspect den.aspects.n; });
in {
  flake.tests.cps = {
    # control: said at the system itself it holds for all of it
    sys-root = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, ... }: { den.schema.flake-system.includes = [ A.n A.m q.no ]; });
    sys-part = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, ... }: { den.schema.flake-system.includes = [ { includes = [ q.no A.n A.m ]; } ]; });
    sys-part-beside = sys (both [ "m" "n" ] [ "m" "n" ]) ({ q, A, ... }: { den.schema.flake-system.includes = [ { includes = [ q.no A.m ]; } A.n ]; });
    sys-brought = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, p, ... }: { den.schema.flake-system.includes = [ q.w ]; den.policies.w = { system, ... }: [ (p.include { includes = [ q.no A.n A.m ]; }) ]; });
    sys-role = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, ... }: { den.schema.flake-system.includes = [ A.role ]; den.aspects.role.includes = [ q.no A.n A.m ]; });
    # said in what a policy brings there, of a policy; by a function that gives effects; of what an aspect holds nested; of an aspect of another flake
    sys-part-names-policy = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, p, ... }: { den.schema.flake-system.includes = [ q.w ]; den.policies.X = { system, ... }: [ (p.include A.n) ]; den.aspects.role.includes = [ q.X A.m ]; den.policies.w = { system, ... }: [ (p.include { includes = [ A.role ]; excludes = lib.optional (system == "x86_64-linux") q.X; }) ]; });
    sys-effects = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, p, ... }: { den.schema.flake-system.includes = [ A.role ]; den.aspects.role.includes = [ ({ system, ... }: lib.optional (system == "x86_64-linux") (p.exclude A.n)) A.n A.m ]; });
    sys-nested = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, p, ... }: { den.schema.flake-system.includes = [ A.m A.apps.provides.net q.cut ]; den.aspects.apps.provides.net = pk "n"; den.policies.cut = { system, ... }: lib.optional (system == "x86_64-linux") (p.exclude A.apps); });
    sys-far-in-role = sys (both [ "m" ] [ "m" "n" ]) ({ q, A, p, ... }: let far = pk "n" // { name = "far"; meta.denChain = [ "ns" "far" ]; }; in { den.schema.flake-system.includes = [ A.role ]; den.aspects.role.includes = [ q.w q.cut A.m ]; den.policies.w = { system, ... }: [ (p.include { includes = [ far ]; }) ]; den.policies.cut = { system, ... }: lib.optional (system == "x86_64-linux") (p.exclude far); });
    # at igloo two policies exclude each other, and one of them excludes n for what is below as well: whether n stands in the job is as open
    sheet-below-a-ring = sheet { j-iceberg = [ "m" "n" ]; j-igloo = "refused"; } ({ den, p, q, ... }: { den.schema.host.includes = [ q.J q.a q.b ]; den.schema.job.includes = [ den.aspects.n den.aspects.m q.built ];
      den.policies.a = { host, ... }: lib.optionals (host.name == "igloo") [ (p.exclude q.b) (p.exclude den.aspects.n) ]; den.policies.b = { host, ... }: lib.optional (host.name == "igloo") (p.exclude q.a); });
    sheet-part = sheet { j-iceberg = [ "m" "n" ]; j-igloo = [ "m" ]; } ({ den, p, q, ... }: { den.schema.host.includes = [ q.J ]; den.schema.job.includes = [ { includes = [ q.no den.aspects.n den.aspects.m ]; } q.built ]; den.policies.no = { host, ... }: lib.optional (host.name == "igloo") (p.exclude den.aspects.n); });
    # The same ring, and what is below is a user with a list of his own: the host's build refuses first, so only what the user has without the host
    # shows it: a sheet of his, and a question from outside. He says who of tux (igloo) and cat (iceberg) has what
    sheet-ring-user = userSheet { cat = [ "m" "n" ]; tux = "refused"; } (ring (den: den.aspects.n)) ({ den, q, ... }: [ den.aspects.n den.aspects.m q.sheetOf ]);
    sheet-ring-user-policy = userSheet { cat = [ "m" "n" ]; tux = "refused"; } (ring (den: den.policies.U)) ({ den, q, ... }: [ q.U den.aspects.m q.sheetOf ]);
    ask-ring-user = userAsks { cat = true; tux = "refused"; } (ring (den: den.aspects.n)) ({ den, ... }: [ den.aspects.n den.aspects.m ]);
    ask-ring-user-policy = userAsks { cat = true; tux = "refused"; } (ring (den: den.policies.U)) ({ den, q, ... }: [ q.U den.aspects.m ]);
  };
}
