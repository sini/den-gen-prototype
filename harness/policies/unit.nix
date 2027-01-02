# What the delivery cells cannot show: how a header is read, and how often a body is applied.
#   header   { h }: expr/expected, one evaluation
#   counted  { api; lib; arm; }: a fleet of two hosts whose bodies trace APPLIED; count.zsh counts the traces
{
  header =
    { h }:
    let
      place = import (h.root + "/core/decide.nix") { lib = h.np; gen = h.r; };
      of = fn: let p = place.headerOf { policy.fn = fn; }; in [ p.whole p.less (builtins.attrNames p.formals) ];
    in
    {
      expr = {
        named = of ({ host, ... }: [ ]);
        dots = of ({ ... }: [ ]);
        closed = of ({ }: [ ]);
        # a binder by any name is one
        bare = of (args: [ ]);
        renamed = of (_: [ ]);
        both = of (args@{ host, ... }: [ ]);
        after = of ({ host, ... }@c: [ ]);
        self = of ({ self, host, ... }: [ ]);
        # a primop is handed everything, and its pattern says nothing
        primop = of builtins.attrNames;
        primopBehind = of { __functor = _: builtins.attrNames; };
        # a header published by hand is all that is handed over; one that names fewer than the function takes is told
        published = of (h.np.setFunctionArgs (a: [ ]) { host = false; });
        publishedLess = of (h.np.setFunctionArgs ({ host, secret ? null, ... }: [ ]) { host = false; });
        # what stands behind a forwarding wrapper is not seen
        publishedBehind = of (h.np.setFunctionArgs (a: ({ host, secret ? null, ... }: [ ]) a) { host = false; });
      };
      expected = {
        named = [ false false [ "host" ] ];
        dots = [ false false [ ] ];
        closed = [ false false [ ] ];
        bare = [ true false [ ] ];
        renamed = [ true false [ ] ];
        both = [ true false [ "host" ] ];
        after = [ true false [ "host" ] ];
        self = [ true false [ "host" ] ];
        primop = [ true false [ ] ];
        primopBehind = [ true false [ ] ];
        published = [ false false [ "host" ] ];
        publishedLess = [ false true [ "host" ] ];
        publishedBehind = [ false false [ "host" ] ];
      };
    };

  counted =
    { api, lib, nixpkgs, arm }:
    let
      x = "x86_64-linux"; steps = lib.range 1 12; s = toString; is = a: arm == a;
      free.config._module.freeformType = lib.types.lazyAttrsOf (lib.types.listOf lib.types.str);
      np = { lib = lib // { nixosSystem = a: lib.evalModules { modules = a.modules ++ [ free ]; }; }; outPath = nixpkgs.outPath; legacyPackages.${x} = { }; };
      say = m: { nixos.marks = [ m ]; };
      told = n: builtins.trace "APPLIED ${n}";
      out = (lib.evalModules {
        specialArgs.inputs = { nixpkgs = np; den = api np; self = { }; };
        modules = [ (api np).flakeModule ({ den, ... }: let p = den.lib.policy; q = den.policies; in {
          den.hosts.${x} = { h1.users.tux = { }; h2.users.tux = { }; };
          den.aspects = { h1 = say "h1"; h2 = say "h2"; m = say "m"; fn = { host, ... }: told "fn" (say "fn"); role.includes = [ den.aspects.fn q.inRole ]; };
          den.schema.host.includes = [ den.aspects.role den.aspects.m q.k0 q.reads ] ++ lib.optional (is "excludes") q.no ++ lib.optional (is "whole") q.whole
            ++ lib.optionals (is "ladder") (lib.concatMap (i: [ q."a${s i}" q."b${s i}" ]) steps);
          den.policies = {
            inRole = { host, ... }: told "inRole" [ ]; k0 = { host, ... }: told "k0" [ (p.resolve { k0 = "v"; }) ]; reads = { k0, ... }: told "reads" [ (p.include (say k0)) ];
            no = { host, ... }: told "no" [ (p.exclude den.aspects.m) ]; whole = args: told "whole" [ (p.include (say (args.k0 or "absent"))) ];
          } // lib.listToAttrs (lib.concatMap (i: map (l: { name = "${l}${s i}"; value = lib.setFunctionArgs (a: told "step" [ (p.resolve { "k${s i}" = "v"; }) ]) { "k${s (i - 1)}" = false; }; }) [ "a" "b" ]) steps);
        }) ];
      }).config.flake.nixosConfigurations;
    in
    map (n: builtins.sort builtins.lessThan out.${n}.config.marks) [ "h1" "h2" ];
}
