# A fleet whose hosts a policy places, each with a user that a policy gives: what a further host costs (cost.py).
# h hosts; a declared aspects, of which every host lists ten; p policies at every host, each includes one thing; `collect`: a policy reads an
# attribute of all hosts; `home`: each host reads its own alone; `accepts`: every host takes what its users write for it. mode: the names of the outputs, or the last host's content
{ den, h ? 4, a ? 40, p ? 4, grant ? true, place ? true, extra ? "none", collect ? false, home ? false, accepts ? false, says ? "include", mode ? "names" }:
let
  f = builtins.getFlake den; np = f.inputs.nixpkgs.outPath;
  lib = import (np + "/lib"); x = "x86_64-linux"; s = toString; names = pre: n: map (i: "${pre}${s i}") (lib.range 1 n);
  slim = q: lib.evalModules { specialArgs = q.specialArgs or { }; modules = q.modules ++ [ { options.marks = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; }; config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw; } ]; };
  nixpkgs = { lib = lib // { nixosSystem = slim; }; outPath = np; legacyPackages.${x} = { }; };
  say = m: { nixos.marks = [ m ]; };
  body = { den, ... }: let inherit (den.lib) policy; in {
    den.hosts.${x} = lib.genAttrs (names "h" h) (_: { });
    den.aspects = lib.genAttrs (names "x" a) say // { u = say "u"; } // lib.genAttrs (names "h" h) (k: say k // { includes = map (n: den.aspects.${n}) (names "x" 10) ++ lib.optionals (says == "aspect") (map (n: den.policies.${n}) (names "p" p)) ++ lib.optional (extra == "aspect" && k == "h1") den.policies.more; } // lib.optionalAttrs (collect || home) { q = [ k ]; nixos = { q, ... }: { marks = [ k ] ++ map (v: "from-${v}") q; }; });
    den.quirks = lib.optionalAttrs (collect || home) { q.description = "d"; };
    den.policies = lib.genAttrs (names "p" p) (n: { host, ... }: [ (if says == "bind" then policy.resolve { "v-${n}" = n; } else if says == "exclude" then policy.exclude den.aspects.x40 else if says == "cut" then policy.exclude den.policies.none else if says == "cut-each" then policy.exclude den.policies."none-${n}" else policy.include (say "${n}-${host.name}")) ])
      // lib.optionalAttrs (says == "cut-each") (lib.genAttrs' (names "p" p) (n: lib.nameValuePair "none-${n}" ({ host, ... }: [ ])))
      // { none = { host, ... }: [ ]; give = { host, ... }: [ (policy.resolve.to "user" { user = { name = "u"; userName = "u"; classes = [ "user" ]; aspect = den.aspects.u; }; }) ]; }
      // lib.optionalAttrs (extra != "none") { more = { host, ... }@c: [ (policy.instantiate { name = "more-${host.name}"; class = "nixos"; system = x; intoAttr = [ "nixosConfigurations" "more-${host.name}" ]; instantiate = slim; }) ]; }
      // lib.optionalAttrs collect { all = { host, ... }: [ (policy.pipe.from "q" [ (policy.pipe.collect ({ host, ... }: true)) ]) ]; }
      // lib.optionalAttrs place {
        to-fleet = _: [ (policy.resolve.to "fleet" { fleet = { name = "fleet"; aspect = { }; }; }) ];
        put = { fleet, ... }: lib.concatMap (n: let host = den.hosts.${x}.${n}; in [ (policy.resolve.to "host" { inherit host; }) (policy.instantiate host) ]) (names "h" h);
      };
    den.schema.user.includes = lib.optional (extra == "user") den.policies.more;
    den.schema.flake.includes = lib.optional place den.policies.to-fleet;
    den.schema.fleet.includes = lib.optional place den.policies.put;
    den.schema.flake-system.excludes = lib.optionals place [ den.policies.system-to-os-outputs den.policies.system-to-hm-outputs ];
    den.schema.host.includes = lib.optionals accepts [ den.batteries.user-aspects den.batteries.mutual-provider ] ++ lib.optionals (says != "aspect") (map (n: den.policies.${n}) (names "p" p)) ++ lib.optional grant den.policies.give ++ lib.optional (extra == "host") den.policies.more ++ lib.optional collect den.policies.all;
  };
  out = (lib.evalModules { specialArgs.inputs = { inherit nixpkgs; den = f; self = { }; }; modules = [ f.flakeModules.default body ]; }).config.flake.nixosConfigurations;
in if mode == "names" then builtins.attrNames out else builtins.sort builtins.lessThan out.${"h${s h}"}.config.marks
