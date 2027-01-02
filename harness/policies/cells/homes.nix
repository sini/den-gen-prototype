# Standalone homes: ben, whom no host holds; zoe@north, whose host nobody declares; ann@igloo, beside igloo's users ann and tux. What a function in a
# list gives is theirs whatever it takes: the home, its user, the host its name binds, nothing by name, or the whole scope.
{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; homeManager.home.sessionPath = [ "x-${s}" ]; };
  marks = xs: lib.concatStringsSep " " (lib.sort lib.lessThan (map (lib.removePrefix "x-") (builtins.filter (lib.hasPrefix "x-") xs)));
  cell = expected: body: denTest ({ den, config, igloo, ... }: let of = h: let r = builtins.tryEval (marks config.flake.homeConfigurations.${h}.config.home.sessionPath); in if r.success then r.value else "REFUSED"; in {
    imports = [ (body { inherit den; p = den.lib.policy; q = den.policies; A = den.aspects; each = xs: lib.genAttrs [ "ben" "zoe" "ann" ] (_: { includes = xs; }); }) ];
    den.hosts.x86_64-linux.igloo.users = { ann.classes = [ "homeManager" ]; tux.classes = [ "homeManager" ]; };
    den.homes.x86_64-linux = { ben = { }; "zoe@north" = { }; "ann@igloo" = { }; };
    den.default = { homeManager = { home.stateVersion = "25.11"; }; nixos.system.stateVersion = "25.11"; includes = [ den.batteries.define-user ]; };
    den.aspects.n = say "n"; den.aspects.m = say "m"; den.aspects.o = say "o";
    expr = { ben = of "ben"; zoe = of "zoe@north"; ann = of "ann@igloo"; user = marks igloo.home-manager.users.ann.home.sessionPath; tux = marks igloo.home-manager.users.tux.home.sessionPath; };
    expected = { ben = ""; zoe = ""; ann = ""; user = ""; tux = ""; } // expected;
  });
  all = x: { ben = x; zoe = x; ann = x; }; told = x: all x // { user = x; };
in {
  flake.tests.cph = {
    of-home = cell (all "m n" // { user = "m"; }) ({ p, A, each, ... }: { den.aspects = each [ A.m ({ home, ... }: [ (p.include A.n) ]) ]; });
    of-user = cell (told "m n") ({ p, A, each, ... }: { den.aspects = each [ A.m ({ user, ... }: [ (p.include A.n) ]) ]; });
    of-user-name = cell { ben = "u-ben"; zoe = "u-zoe"; ann = "u-ann"; user = "u-ann"; } ({ p, each, ... }: { den.aspects = each [ ({ user, ... }: [ (p.include (say "u-${user.name}")) ]) ]; });
    of-host = cell { ben = "m"; zoe = "h-north m"; ann = "h-igloo m"; user = "h-igloo m"; } ({ p, A, each, ... }: { den.aspects = each [ A.m ({ host, ... }: [ (p.include (say "h-${host.name}")) ]) ]; });
    of-both = cell { ben = "m"; zoe = "m n"; ann = "m n"; user = "m"; } ({ p, A, each, ... }: { den.aspects = each [ A.m ({ home, host, ... }: [ (p.include A.n) ]) ]; });
    of-nothing = cell (told "m n") ({ p, A, each, ... }: { den.aspects = each [ A.m ({ ... }: [ (p.include A.n) ]) ]; });
    of-scope = cell (told "m n") ({ p, A, each, ... }: { den.aspects = each [ A.m (args: [ (p.include A.n) ]) ]; });
    of-class = cell (told "c-homeManager") ({ p, each, ... }: { den.aspects = each [ ({ class, ... }: [ (p.include (say "c-${class}")) ]) ]; });
    of-kind = cell (all "m n o") ({ p, A, ... }: { den.schema.home.includes = [ A.m ({ user, ... }: [ (p.include A.n) ]) ({ ... }: [ A.o ]) ]; });
    deep = cell (told "m n") ({ p, A, each, ... }: { den.aspects = each [ A.role ] // { role.includes = [ A.m { includes = [ ({ user, ... }: [ (p.include A.n) ]) ]; } ]; }; });
    in-a-function = cell (told "m n") ({ p, A, each, ... }: { den.aspects = each [ A.m ({ user, ... }: { includes = [ ({ ... }: [ (p.include A.n) ]) ]; }) ]; });
    under-an-exclude = cell (told "m o") ({ p, A, each, ... }: { den.aspects = builtins.mapAttrs (_: a: a // { excludes = [ A.n ]; }) (each [ A.m ({ user, ... }: [ (p.include A.n) (p.include A.o) ]) ]); });
    beside-an-exclude = cell { ben = "m o"; zoe = "m n o"; ann = "m n o"; user = "m n o"; } ({ p, q, A, each, ... }: { den.policies.no = { home, ... }: lib.optional (home.userName == "ben") (p.exclude A.n); den.aspects = each [ A.m q.no ({ user, ... }: [ (p.include A.n) (p.include A.o) ]) ]; });
    brings-a-policy = cell (told "m o") ({ p, q, A, each, ... }: { den.policies.Q = { user, ... }: [ (p.include A.o) ]; den.aspects = each [ A.m ({ user, ... }: [ (p.include q.Q) ]) ]; });
    one-of-them = cell { ben = "m"; zoe = "m n"; ann = "m"; user = "m"; } ({ A, each, ... }: { den.aspects = each [ A.m ({ user, ... }: lib.optional (user.name == "zoe") A.n) ]; });
    # an exclude rests on a name's absence and takes away who would give it, whom a function brings: refused at each home by itself
    two-models = cell (all "REFUSED") ({ p, q, A, each, ... }: { den.policies.g = { home, ... }: [ (p.resolve { k = "v"; }) ]; den.policies.x = { home, k ? null, ... }: lib.optional (k == null) (p.exclude q.g); den.schema.home.includes = [ q.x ({ user, ... }: [ (p.include q.g) ]) ({ k, ... }: A.n) ]; });
    list-in-a-list = cell { zoe = "n"; ann = "n"; user = "n"; } ({ p, A, each, ... }: { den.aspects = each [ ({ host, ... }: [ (lib.optional true (p.include A.n)) null ]) ]; });
  };
}
