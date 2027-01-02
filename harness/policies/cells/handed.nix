# a changed record of a user, a home and a declared kind, as cells/record.nix has it of a host: one policy changes it, two change unlike fields, two one field
{ denTest, lib, ... }:
let
  x = "x86_64-linux"; T = lib.types; o = n: [ "out" n ];
  made = { modules, ... }: lib.sort lib.lessThan (lib.evalModules { modules = builtins.filter (m: !(m ? nixpkgs)) modules ++ [ { config._module.check = false; options.marks = lib.mkOption { type = T.listOf T.str; default = [ ]; }; } ]; }).config.marks;
  say = s: { sheet.marks = [ s ]; homeManager.marks = [ s ]; }; tagOf = r: r.tag or "lost";
  t = f: denTest ({ den, config, ... }@s: let b = f (s // { p = den.lib.policy; q = den.policies; out = config.flake.out; }); in removeAttrs b [ "expr" ] // { imports = b.imports or [ ] ++ [ { den.classes.sheet.description = "s"; } ]; inherit (b) expr; });
  sheet = p: n: p.instantiate { name = n; class = "sheet"; intoAttr = o n; instantiate = made; };
  ways = { one = r: [ (r // { tag = "env"; }) ]; plain = r: [ r ]; apart = r: [ (r // { tag = "one"; }) (r // { zone = "two"; }) ]; clash = r: [ (r // { tag = "one"; }) (r // { tag = "two"; }) ]; };
  # each record by a policy of its own
  givers = p: kind: rs: lib.listToAttrs (lib.imap0 (i: f: lib.nameValuePair "g${toString i}" f) rs);
  user = way: t ({ p, q, den, out, ... }: {
    den.hosts.${x}.igloo.users.tux.classes = [ "user" ];
    den.policies = lib.listToAttrs (lib.imap0 (i: _: lib.nameValuePair "g${toString i}" ({ host, ... }: [ (p.resolve.to "user" { user = builtins.elemAt (way host.users.tux) i; }) ])) (way { })) // { ask = { user, ... }: [ (sheet p "u") ]; atUser = { user, ... }: [ (p.include (say "policy-${tagOf user}")) ]; };
    den.schema.host.includes = lib.imap0 (i: _: q."g${toString i}") (way { }); den.schema.user.includes = [ q.ask q.atUser ({ user, ... }: say "function-${tagOf user}-${user.zone or "none"}") { sheet = { user, ... }: { marks = [ "module-${tagOf user}" ]; }; } ]; expr = out.u;
  });
  kind = kindOf { }; kindId = kindOf { id_hash = "env:${builtins.hashString "sha256" "prod"}"; };
  kindOf = id: way: t ({ p, q, den, config, out, ... }: {
    imports = [ { options.den.envs = lib.mkOption { default = { }; type = T.attrsOf (T.submodule ({ name, ... }: { freeformType = T.lazyAttrsOf T.raw; imports = [ den.schema.env ]; config.name = name; })); }; } ];
    den.schema.env.isEntity = true; den.envs.prod = id;
    den.policies = lib.listToAttrs (lib.imap0 (i: _: lib.nameValuePair "g${toString i}" ({ system, ... }: lib.optionals (system == x) [ (p.resolve.to "env" { env = builtins.elemAt (way config.den.envs.prod) i; }) ])) (way { })) // { ask = { env, ... }: [ (sheet p "e") ]; atEnv = { env, ... }: [ (p.include (say "policy-${tagOf env}")) ]; };
    den.schema.flake-system.includes = lib.imap0 (i: _: q."g${toString i}") (way { }); den.schema.env.includes = [ q.ask q.atEnv ({ env, ... }: say "function-${tagOf env}-${env.zone or "none"}") ]; expr = out.e;
  });
  home = way: t ({ p, q, den, config, out, ... }: {
    den.homes.${x}.tux = { intoAttr = o "h"; instantiate = { modules, ... }: made { inherit modules; }; pkgs = { }; };
    den.policies = lib.listToAttrs (lib.imap0 (i: _: lib.nameValuePair "g${toString i}" ({ system, ... }: lib.optionals (system == x) (let r = builtins.elemAt (way den.homes.${x}.tux) i; in [ (p.resolve.to "home" { home = r; }) (p.instantiate r) ]))) (way { })) // { atHome = { home, ... }: [ (p.include (say "policy-${tagOf home}")) ]; };
    den.schema.flake-system.excludes = [ q.system-to-hm-outputs ]; den.schema.flake-system.includes = lib.imap0 (i: _: q."g${toString i}") (way { }); den.schema.home.includes = [ q.atHome ({ home, ... }: say "function-${tagOf home}-${home.zone or "none"}") ]; expr = out.h;
  });
  # ours, and Den's beside it; null is a refusal
  answers = {
    home.apart = [ ''["function-one-two","policy-one"]'' ''["function-one-none","policy-one"]'' ];
    home.clash = [ null ''["function-one-none","policy-one"]'' ];
    home.one = [ ''["function-env-none","policy-env"]'' ''["function-env-none","policy-env"]'' ];
    home.plain = [ ''["function-lost-none","policy-lost"]'' ''["function-lost-none","policy-lost"]'' ];
    kind.apart = [ null ''["function-one-none","policy-one"]'' ];
    kind.clash = [ null ''["function-one-none","policy-one"]'' ];
    kind.one = [ ''["function-env-none","policy-env"]'' ''["function-env-none","policy-env"]'' ];
    kind.plain = [ ''["function-lost-none","policy-lost"]'' ''["function-lost-none","policy-lost"]'' ];
    kindid.apart = [ ''["function-one-two","policy-one"]'' ''["function-one-none","policy-one"]'' ];
    kindid.clash = [ null ''["function-one-none","policy-one"]'' ];
    kindid.one = [ ''["function-env-none","policy-env"]'' ''["function-env-none","policy-env"]'' ];
    kindid.plain = [ ''["function-lost-none","policy-lost"]'' ''["function-lost-none","policy-lost"]'' ];
    user.apart = [ ''["function-one-two","module-one","policy-one"]'' ''["function-one-none","module-one","policy-one"]'' ];
    user.clash = [ null ''["function-one-none","module-one","policy-one"]'' ];
    user.one = [ ''["function-env-none","module-env","policy-env"]'' ''["function-env-none","module-env","policy-env"]'' ];
    user.plain = [ ''["function-lost-none","module-lost","policy-lost"]'' ''["function-lost-none","module-lost","policy-lost"]'' ];
  };
  cells = builtins.mapAttrs (g: builtins.mapAttrs (n: c: let a = builtins.head answers.${g}.${n}; in { inherit (c) expr; } // (if a == null then { expectedError.type = "ThrownError"; } else { expected = builtins.fromJSON a; })));
in
{ flake.tests = cells ({ user = lib.mapAttrs (_: user) ways; kind = lib.mapAttrs (_: kind) ways; kindid = lib.mapAttrs (_: kindId) ways; home = lib.mapAttrs (_: home) ways; }); }
