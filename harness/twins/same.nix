# When are two things that policies bring the same one (core/same.nix)? Read beside Den 614dec5e. `sweep-*`: one thing the rule's
# code can reach throws, and nobody asks for it.
{ denTest, lib, inputs, ... }:
let
  list = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
  hm = x: { homeManager.home.sessionPath = [ "x-${x}" ]; };
  s = x: { nixos.seen = [ x ]; };
  bad = what: throw "unread ${what}";
  bad' = bad;
  other = f: (denTest (a@{ den, ... }: { imports = [ (f a) ]; config.expr = { inherit (den) aspects policies ful; }; })).expr;
  see = h: { seen = builtins.sort builtins.lessThan h.seen; tux = builtins.sort builtins.lessThan (builtins.filter (lib.hasPrefix "x-") (h.home-manager.users.tux.home.sessionPath or [ ])); };
  t = f: denTest (a@{ den, igloo, iceberg, ... }: let r = f a; in {
    imports = r.files or [ ] ++ [ { den = removeAttrs r [ "files" "expr" ]; } ];
    den.hosts.x86_64-linux.igloo.users.tux = { };
    den.default.nixos.options.seen = list;
    den.default.nixos.options.lazy = lib.mkOption { type = lib.types.lazyAttrsOf lib.types.raw; default = { }; };
    expr = r.expr or (see igloo);
  });
  P = den: name: xs: den.lib.policy.mkPolicy name ({ host, ... }: map den.lib.policy.include xs);
  U = den: name: xs: den.lib.policy.mkPolicy name ({ host, user, ... }: map den.lib.policy.include xs);
  pv = den: x: { host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ x ]; }) ];
  pi = den: x: { host, ... }: [ (den.lib.policy.include (s x // hm x)) ];
  l = xs: { aspects.igloo.includes = xs; };
in
{
  flake.tests.cs = {
    # one source by many roads: once
    diamond = t ({ den, ... }: { aspects.b = s "b"; aspects.p.includes = [ den.aspects.b ]; aspects.z = den.aspects.b; aspects.igloo.includes = [ den.aspects.b den.aspects.p den.aspects.z (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.p den.aspects.z ]) ]; });
    diamond-fn = t ({ den, ... }: { aspects.b = { host, ... }: s host.name; aspects.p.includes = [ den.aspects.b ]; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.p ]) ]; });
    diamond-fn-policies = t ({ den, ... }: { aspects.b = { host, ... }: s host.name; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    diamond-fn-parts = t ({ den, ... }: { aspects.b = { host, ... }: s "top" // { includes = [ (s "part") { includes = [ (s "deep") ]; } [ (s "l1") (s "l2") ] (s "last") ]; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    diamond-fn-parts-policies = t ({ den, ... }: { aspects.b = { host, ... }: s "top" // { includes = [ (s "part") [ (s "l1") (s "l2") ] (s "last") (P den "v" [ (s "v") ]) ({ host, ... }: s "fn") ]; }; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    diamond-several = t ({ den, ... }: { files = [ { den.aspects.b = s "plain"; } { den.aspects.b = { host, ... }: s "fn1"; } { den.aspects.b = { host, ... }: s "fn2"; } ]; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    diamond-fan = t ({ den, ... }: { hosts.x86_64-linux.igloo.users.pingu = { }; aspects.b = { user, ... }: s user.name // hm user.name; aspects.igloo.includes = [ den.aspects.b ]; aspects.tux.includes = [ (P den "t" [ den.aspects.b ]) ]; });
    diamond-parts = t ({ den, ... }: { aspects.b.includes = [ (s "part") { includes = [ (s "deep") ]; } (P den "v" [ (s "v") ]) ({ host, ... }: s "fn") ]; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    diamond-excluded-elsewhere = t ({ den, ... }: { hosts.x86_64-linux.iceberg = { }; aspects.iceberg.excludes = [ den.aspects.b ]; aspects.b = s "b"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) ]; });
    diamond-excluded-parts = t ({ den, ... }: { hosts.x86_64-linux.iceberg = { }; aspects.iceberg.excludes = [ den.aspects.b ]; aspects.b = s "b" // { includes = [ (s "part") ]; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) ]; });
    guard-adds = t ({ den, ... }: { classes.ca.description = "a"; aspects.igloo.ca.seen = [ "a" ]; aspects.igloo.includes = [ (den.batteries.forward { each = [ true ]; fromClass = _: "ca"; intoClass = _: "nixos"; intoPath = _: [ ]; fromAspect = _: den.aspects.igloo; guard = _: _: c: c // { lazy.x = 1; }; }) ]; });
    guard-drops = t ({ den, ... }: { classes.ca.description = "a"; aspects.igloo.ca.seen = [ "a" ]; aspects.igloo.includes = [ (den.batteries.forward { each = [ true ]; fromClass = _: "ca"; intoClass = _: "nixos"; intoPath = _: [ ]; fromAspect = _: den.aspects.igloo; guard = { config, ... }: _: c: lib.mkMerge [ (lib.mkIf (config.lazy ? never) c) (lib.optionalAttrs false c) ]; }) ]; });
    list-shift = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ { includes = [ [ (s "1") (s "2") ] (s "3") (lib.mkIf true (s "4")) (s "5") ]; } ]) ]; });
    renamed-one-list = t ({ den, ... }: { aspects.b = s "b"; aspects.igloo.includes = [ (P den "t" [ { includes = [ den.aspects.b (den.aspects.b // s "bb" // { name = "bb"; }) ]; } ]) ]; });
    fn-other-file = t ({ den, ... }: let o = other ({ ... }: { imports = [ { _file = "theirs.nix"; den.aspects.b.nixos.seen = [ "other" ]; } ]; }); in { aspects.b = s "own"; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) (P den "u" [ o.aspects.b ]) ]; });
    diamond-home = t ({ den, ... }: { aspects.b = hm "b"; aspects.tux.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (U den "u" [ den.aspects.b ]) ]; });
    diamond-fn-home = t ({ den, ... }: { aspects.b = { user, ... }: hm user.name; aspects.tux.includes = [ den.aspects.b (U den "u" [ den.aspects.b ]) ]; });
    diamond-policy = t ({ den, ... }: { aspects.a.policies.d = pi den "d"; aspects.p.includes = [ den.aspects.a.policies.d ]; aspects.igloo.includes = [ den.aspects.a.policies.d den.aspects.p { includes = [ den.aspects.a.policies.d ]; } (P den "t" [ den.aspects.a.policies.d ]) ]; });
    diamond-policy-user = t ({ den, ... }: { aspects.a.policies.d = pi den "d"; aspects.tux.includes = [ den.aspects.a.policies.d { includes = [ den.aspects.a.policies.d ]; } (P den "t" [ den.aspects.a.policies.d ]) ]; });
    policy-host-user = t ({ den, ... }: { aspects.a.policies.d = { host, user, ... }: [ (den.lib.policy.include (s "d" // hm "d")) ]; aspects.igloo.includes = [ den.aspects.a.policies.d ]; aspects.tux.includes = [ den.aspects.a.policies.d ]; });
    policy-host-provides = t ({ den, ... }: { aspects.a.policies.d = { host, user, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ user.name ]; }) ]; aspects.igloo.includes = [ den.aspects.a.policies.d ]; });
    returned-at-user = t ({ den, ... }: { aspects.a.policies.d = pi den "d"; aspects.igloo.includes = [ den.aspects.a.policies.d ]; aspects.tux.includes = [ (U den "u" [ den.aspects.a.policies.d ]) ]; });
    default-accepted = t ({ den, ... }: { default.includes = [ (P den "t" [ (s "b" // hm "b") ]) ]; schema.host.includes = [ den.batteries.user-aspects ]; });
    default-accepted-aspect = t ({ den, ... }: { default.includes = [ (P den "t" [ den.aspects.b ]) ]; aspects.b = s "b" // hm "b"; schema.host.includes = [ den.batteries.user-aspects ]; });
    default-binds = t ({ den, ... }: { default.includes = [ (den.lib.policy.mkPolicy "t" ({ host, ... }: [ (den.lib.policy.resolve { site = "w"; }) ])) ]; aspects.igloo.nixos = { site, ... }: { seen = [ site ]; }; aspects.tux.homeManager = { site, ... }: { home.sessionPath = [ "x-${site}" ]; }; });
    # told apart: both
    namespace = t ({ den, ... }: { files = [ (inputs.den.namespace "eg" true) { eg.b = s "ns"; } ]; aspects.b = s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.ful.eg.b ]) ]; });
    namespace-policies = t ({ den, ... }: { files = [ (inputs.den.namespace "eg" true) { eg.b = s "ns"; } ]; aspects.b = s "own"; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) (P den "u" [ den.ful.eg.b ]) ]; });
    namespace-other = t ({ den, ... }: let o = other ({ ... }: { imports = [ (inputs.den.namespace "eg" true) ]; eg.b = s "other"; }); in { aspects.b = s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ o.ful.eg.b ]) ]; });
    namespace-policy = t ({ den, ... }: { files = [ (inputs.den.namespace "eg" true) { eg.a.policies.d = pv den "ns"; } ]; aspects.a.policies.d = pv den "own"; aspects.igloo.includes = [ den.aspects.a.policies.d { includes = [ den.ful.eg.a.policies.d ]; } ]; });
    namespace-fn = t ({ den, ... }: { files = [ (inputs.den.namespace "eg" true) { eg.b = { host, ... }: s "ns"; } ]; aspects.b = { host, ... }: s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.ful.eg.b ]) ]; });
    other-path-fn = t ({ den, ... }: let o = other ({ ... }: { den.aspects.c = { host, ... }: s "other"; }); in { aspects.b = { host, ... }: s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ o.aspects.c ]) ]; });
    renamed-fn = t ({ den, ... }: { aspects.b = { host, ... }: s "b"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ (den.aspects.b // { name = "bb"; }) ]) ]; });
    policy-other-name = t ({ den, ... }: let o = other ({ ... }: { den.aspects.a.policies.theirs = pv den "other"; }); in { aspects.a.policies.d = pv den "own"; aspects.igloo.includes = [ den.aspects.a.policies.d { includes = [ o.aspects.a.policies.theirs ]; } ]; });
    policy-other-prefix = t ({ den, ... }: let o = other ({ ... }: { imports = [ (inputs.den.namespace "eg" true) ]; eg.a.policies.d = pv den "other"; }); in { aspects.a.policies.d = pv den "own"; aspects.igloo.includes = [ den.aspects.a.policies.d { includes = [ o.ful.eg.a.policies.d ]; } ]; });
    undeclared-twice = t ({ den, ... }: let u = P den "u" [ (s "u") ]; in { aspects.igloo.includes = [ u u ]; });
    other-path = t ({ den, ... }: let o = other ({ ... }: { den.aspects.c = s "other"; }); in { aspects.b = s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ o.aspects.c ]) ]; });
    other-named = t ({ den, ... }: let o = other ({ ... }: { den.aspects.b = s "other" // { name = "theirs"; }; }); in { aspects.b = s "own"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ o.aspects.b ]) ]; });
    renamed = t ({ den, ... }: { aspects.b = s "b"; aspects.igloo.includes = [ den.aspects.b (P den "t" [ (den.aspects.b // s "bb" // { name = "bb"; }) ]) ]; });
    renamed-home = t ({ den, ... }: { aspects.b = hm "b"; aspects.tux.includes = [ den.aspects.b (P den "t" [ (den.aspects.b // hm "bb" // { name = "bb"; }) ]) ]; });
    # one name written at two places: both, or refused by name
    conflict = t ({ den, ... }: let o = other ({ ... }: { den.aspects.b = s "other" // { name = "n"; }; }); in { aspects.b = s "own" // { name = "n"; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ o.aspects.b ]) ]; });
    conflict-inline = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ (s "1" // { name = "n"; }) ]) (P den "u" [ (s "2" // { name = "n"; }) ]) ]; });
    conflict-policy = t ({ den, ... }: { aspects.a.policies.d = pv den "1"; aspects.igloo.includes = [ den.aspects.a.policies.d (den.lib.policy.mkPolicy "d" (pv den "2")) ]; });
    declared-again = t ({ den, ... }: { aspects.a.policies.d = pv den "1"; policies.e = den.aspects.a.policies.d; aspects.igloo.includes = [ { includes = [ den.policies.e ]; } { includes = [ den.policies.e ]; } ]; });
    registry-parts = t ({ den, ... }: { policies.e = _: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "e" ]; }) ]; policies.f = pv den "f"; aspects.igloo.includes = [ { includes = [ den.policies.e den.policies.f ]; } { includes = [ den.policies.e den.policies.f ]; } (P den "t" [ den.policies.e den.policies.f ]) ]; });
    one-helper = t ({ den, ... }: { aspects.a.policies.d = pv den "1"; aspects.c.policies.d = pv den "2"; aspects.igloo.includes = [ den.aspects.a.policies.d { includes = [ den.aspects.c.policies.d ]; } ]; });
    # one edited copy alone: its edit
    edit-alone = t ({ den, ... }: { aspects.b = s "b"; aspects.igloo.includes = [ (P den "t" [ (den.aspects.b // s "edit") ]) ]; });
    edit-alone-home = t ({ den, ... }: { aspects.b = hm "b"; aspects.tux.includes = [ (P den "t" [ (den.aspects.b // hm "edit") ]) ]; });
    edit-alone-policy = t ({ den, ... }: { aspects.a.policies.d = pv den "d"; aspects.igloo.includes = [ (den.aspects.a.policies.d // { fn = pv den "edit"; }) ]; });
    edit-alone-graph = t ({ den, ... }: { aspects.b = s "b"; aspects.igloo.includes = [ (den.aspects.b // s "edit") ]; });
    # a class module that names an entity is another one for each
    class-user = t ({ den, ... }: { hosts.x86_64-linux.igloo.users.pingu = { }; aspects.b.nixos = { user, ... }: { seen = [ user.name ]; }; schema.host.includes = [ den.batteries.user-aspects ]; schema.user.includes = [ (U den "t" [ den.aspects.b ]) ]; });
    class-user-graph = t ({ den, ... }: { hosts.x86_64-linux.igloo.users.pingu = { }; aspects.b.nixos = { user, ... }: { seen = [ user.name ]; }; schema.host.includes = [ den.batteries.user-aspects ]; aspects.pingu.includes = [ den.aspects.b ]; aspects.tux.includes = [ (U den "t" [ den.aspects.b ]) ]; });
    class-user-home = t ({ den, ... }: { aspects.b.homeManager = { user, ... }: { home.sessionPath = [ "x-${user.name}" ]; }; aspects.tux.includes = [ den.aspects.b (U den "t" [ den.aspects.b ]) ]; });
    class-host = t ({ den, ... }: { aspects.b.nixos = { host, ... }: { seen = [ host.name ]; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) (P den "u" [ den.aspects.b ]) ]; });
    class-host-pkgs = t ({ den, ... }: { aspects.b.nixos = { host, pkgs, ... }: { seen = [ host.name ]; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) ]; });
    class-host-user = t ({ den, ... }: { aspects.b.nixos = { host, ... }: { seen = [ host.name ]; }; default.includes = [ (P den "t" [ den.aspects.b ]) ]; schema.host.includes = [ den.batteries.user-aspects ]; });
    # what another host reached is nothing to this one, whichever host comes first
  } // lib.listToAttrs (lib.concatMap (h: let
    o = other ({ den, ... }: { den.aspects.a.policies.i = pi den "third"; }); u = other ({ den, ... }: { den.aspects.a.policies.i = pi den "other"; });
    own = f: t (a@{ den, ... }: let r = f a; in { aspects.a.policies.i = pi den "own"; hosts.x86_64-linux.${h} = { }; aspects.igloo.includes = [ den.aspects.a.policies.i ]; } // removeAttrs r [ "at" "tux" "igloo" ] // { aspects = { a.policies.i = pi den "own"; igloo.includes = r.igloo or [ den.aspects.a.policies.i ]; tux.includes = r.tux or [ ]; ${h}.includes = r.at; }; });
    bad = what: other ({ den, ... }: { den.aspects.a.policies = what den; });
  in lib.mapAttrsToList (n: v: lib.nameValuePair "sibling-${n}-${h}" v) {
    body = own (_: { at = [ o.aspects.a.policies.i ]; });
    triple = own (_: { at = [ o.aspects.a.policies.i ]; tux = [ u.aspects.a.policies.i ]; });
    reverse = own ({ den, ... }: { at = [ o.aspects.a.policies.i ]; igloo = [ u.aspects.a.policies.i ]; tux = [ den.aspects.a.policies.i ]; });
    alone = own (_: { at = [ o.aspects.a.policies.i ]; igloo = [ ]; tux = [ u.aspects.a.policies.i ]; });
    arguments = own (_: { at = [ (bad (den: { i = { host, user, ... }: [ (den.lib.policy.include (s "third")) ]; })).aspects.a.policies.i ]; });
    sweep-content = own (_: { at = [ (bad (den: { i = pi den (bad' "content"); })).aspects.a.policies.i ]; });
    sweep-effects = own (_: { at = [ (bad (den: { i = { host, ... }: bad' "effects"; })).aspects.a.policies.i ]; });
    sweep-undeclared = own ({ den, ... }: { at = [ (den.lib.policy.mkPolicy "i" ({ host, ... }: bad' "effects")) ]; });
    sweep-aspect = own ({ den, ... }: { at = [ (P den "t" [ (s (bad' "aspect") // { name = "n"; }) ]) ]; });
    sweep-name = own ({ den, ... }: { at = [ (P den "t" [ (s "a" // { name = bad' "name"; }) ]) ]; });
  }) [ "aaa" "zzz" ]) // {
    # each host its own
    two-hosts = t ({ den, igloo, iceberg, ... }: { hosts.x86_64-linux.iceberg = { }; aspects.a.policies.d = { host, ... }: [ (den.lib.policy.include (s host.name)) ]; default.includes = [ den.aspects.a.policies.d ]; expr = [ igloo.seen iceberg.seen ]; });

    sweep-class = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ (s "a" // { homeManager = bad "class"; }) ]) ]; });
    sweep-class-declared = t ({ den, ... }: { aspects.b = s "a" // { homeManager = bad "class"; }; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) ]; });
    sweep-class-user = t ({ den, ... }: { aspects.tux.includes = [ (P den "t" [ (hm "a" // { nixos = bad "class"; }) ]) ]; });
    sweep-class-os = t ({ den, ... }: { aspects.tux.includes = [ (P den "t" [ (hm "a" // { os = bad "class"; }) ]) ]; });
    sweep-inside = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ { nixos.seen = [ "a" ]; nixos.lazy.z = bad "value"; } ]) ]; });
    sweep-config = t ({ den, igloo, ... }: { aspects.igloo.includes = [ (P den "t" [ { nixos.seen = [ "a" ]; nixos.lazy.z = igloo.seen; } ]) ]; });
    sweep-config-class = t ({ den, igloo, ... }: { aspects.igloo.includes = [ (P den "t" [ { nixos = { config, ... }: { seen = [ "a" ]; lazy.z = config.seen; }; homeManager.home.sessionPath = igloo.seen; } ]) ]; });
    sweep-description = t ({ den, ... }: { aspects.b = s "a" // { description = bad "description"; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) ]; });
    sweep-meta = t ({ den, ... }: { aspects.b = s "a" // { meta.note = bad "meta"; }; aspects.igloo.includes = [ den.aspects.b (P den "t" [ den.aspects.b ]) ]; });
    sweep-meta-whole = t ({ den, ... }: { aspects.b = s "a"; aspects.igloo.includes = [ (P den "t" [ (den.aspects.b // { meta = bad "meta"; }) ]) ]; });
    sweep-meta-inline = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ (s "a" // { meta = bad "meta"; }) ]) ]; });
    sweep-name = t ({ den, ... }: { aspects.b = s "a"; aspects.igloo.includes = [ (P den "t" [ (den.aspects.b // { name = bad "name"; }) ]) ]; });
    sweep-name-inline = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ (s "a" // { name = bad "name"; }) ]) ]; });
    sweep-unselected = t ({ den, ... }: { aspects.b = s "a"; aspects.unused = { name = "unused"; nixos = bad "aspect"; includes = bad "includes"; }; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) ]; });
    sweep-unselected-meta = t ({ den, ... }: { aspects.b = s "a"; aspects.unused.meta.note = bad "meta"; aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) ]; });
    sweep-sibling-policy = t ({ den, ... }: { aspects.a.policies.d = pv den "a"; aspects.a.policies.e = bad "policy"; aspects.a.nixos = bad "class"; policies.u = bad "policy"; aspects.igloo.includes = [ den.aspects.a.policies.d ]; });
    sweep-policy-name = t ({ den, ... }: { aspects.igloo.includes = [ (den.lib.policy.mkPolicy (bad "name") (pv den "a")) ]; });
    sweep-policy-extra = t ({ den, ... }: { aspects.a.policies.d = pv den "a"; aspects.igloo.includes = [ (den.aspects.a.policies.d // { note = bad "extra"; }) ]; });
    sweep-repeated = t ({ den, ... }: { default.includes = [ (den.lib.policy.mkPolicy "t" ({ host, ... }: [ (den.lib.policy.include (hm "a")) (den.lib.policy.provide { class = "nixos"; module = { seen = [ "a" ]; lazy.z = bad "module"; }; }) ])) ]; });
    sweep-unfired = t ({ den, ... }: { aspects.a.policies.d = { nobody, ... }: bad "policy"; aspects.igloo.includes = [ den.aspects.a.policies.d (P den "t" [ (s "a") ]) ]; });
    sweep-mkif = t ({ den, ... }: { aspects.igloo.includes = [ (P den "t" [ { nixos = lib.mkMerge [ { seen = [ "a" ]; } (lib.mkIf false (bad "mkIf")) ]; } ]) ]; });
    sweep-mkif-class = t ({ den, ... }: { aspects.b.nixos.seen = [ "a" ]; aspects.b.homeManager = lib.mkIf false (bad "mkIf"); aspects.igloo.includes = [ (P den "t" [ den.aspects.b ]) ]; });
    sweep-provided = t ({ den, ... }: { aspects.igloo.includes = [ (den.lib.policy.mkPolicy "t" ({ host, ... }: [ (den.lib.policy.provide { class = "nixos"; module.seen = [ "a" ]; }) (den.lib.policy.provide { class = "homeManager"; module = bad "module"; }) ])) ]; });
  };
}
