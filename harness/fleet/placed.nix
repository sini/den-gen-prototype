# What a policy hands over when it places a host or a home, and what must arrive there of it: { tree; } -> name -> { expr; expected; }.
# `<kind>-<where>-<field>-<way>`: each kind that can be placed, below a scope of a fleet or at a system, each field that is changed there, and each way something comes to stand at it. All of
# the entity's own content, its kind's and den.default's is there every time, so that what is lost shows.
{ tree }:
let
  f = builtins.getFlake ("path:" + toString tree); lib = import (f.inputs.nixpkgs + "/lib"); x = "x86_64-linux"; t = lib.types;
  free = { config._module.freeformType = t.lazyAttrsOf t.raw; options.marks = lib.mkOption { type = t.listOf t.str; default = [ ]; }; };
  nixpkgs = { lib = lib // { nixosSystem = q: lib.evalModules { specialArgs = q.specialArgs or { }; modules = q.modules ++ [ free ]; }; }; outPath = f.inputs.nixpkgs.outPath; legacyPackages.${x} = { }; };
  home-manager = { nixosModules.home-manager = { }; lib.homeManagerConfiguration = q: lib.evalModules { specialArgs = q.extraSpecialArgs or { }; modules = q.modules ++ [ free ]; }; };
  api = import tree { inherit nixpkgs; inherit (f.inputs) gen; };
  say = m: { nixos.marks = [ m ]; homeManager.marks = [ m ]; };
  marks = c: lib.sort lib.lessThan c.marks;
  # kind -> how its registry, its outputs and what stands at it are written
  kinds = {
    host = { at = "hosts"; out = "nixosConfigurations"; class = "nixos"; fn = g: { host, ... }: g host; };
    home = { at = "homes"; out = "homeConfigurations"; class = "homeManager"; fn = g: { home, ... }: g home; };
  };
  read = h: "${h.tag}${h.zone or ""}";
  # what is changed -> the record, and what it adds and takes
  fields = a: {
    none = h: h;
    tag = h: h // { tag = "T"; };
    zone = h: h // { zone = "Z"; };
    excludes-nobody = h: h // { excludes = [ a.den.aspects.nobody ]; };
    excludes-one = h: h // { tag = "T"; excludes = [ a.den.aspects.taken ]; };
    includes = h: h // { includes = [ (say "more") ]; };
    aspect = h: h // { tag = "T"; aspect = say "own"; };
  };
  tags = { none = "-"; tag = "T"; zone = "-Z"; excludes-nobody = "-"; excludes-one = "T"; includes = "-"; aspect = "T"; };
  # how a reader of the record comes to stand there; `r`: what it says
  ways = k: { den, policy, ... }: {
    alone = { };
    # nothing at all stands there but its own aspect
    bare = { den.schema.${k}.includes = lib.mkForce [ ]; den.default.includes = lib.mkForce [ ]; };
    listed.den.schema.${k}.includes = [ (kinds.${k}.fn (h: say "r-${read h}")) ];
    policy = { den.policies.w = kinds.${k}.fn (h: [ (policy.include (say "r-${read h}")) ]); den.default.includes = [ den.policies.w ]; };
    unnamed.den.schema.${k}.includes = [ (kinds.${k}.fn (h: [ (policy.include (say "r-${read h}")) ])) ];
    brought = { den.policies.w = kinds.${k}.fn (_: [ (policy.include (kinds.${k}.fn (h: say "r-${read h}"))) ]); den.default.includes = [ den.policies.w ]; };
    brought-below = { den.policies.w = kinds.${k}.fn (_: [ (policy.include den.aspects.holds) ]); den.aspects.holds.includes = [ (kinds.${k}.fn (h: say "r-${read h}")) ]; den.schema.${k}.includes = [ den.policies.w ]; };
    class.den.schema.${k}.includes = [ { ${kinds.${k}.class} = kinds.${k}.fn (h: { marks = [ "r-${read h}" ]; }); } ];
    asks.den.schema.${k}.includes = [ (kinds.${k}.fn (h: [ (policy.include { ${kinds.${k}.class}.marks = [ "r-${read h}" (if h.hasAspect den.aspects.kinds then "has" else "no") ]; }) ])) ];
    # a declared user beside it, and no policy at all
    user.den.hosts.${x}.a.users.d = { };
    # a user whom a policy gives beside it, and a function of the list that waits for him
    given = { den.policies.give = { host, ... }: [ (policy.resolve.to "user" { user = { name = "u"; userName = "u"; classes = [ "user" ]; aspect = { }; }; }) ]; den.schema.host.includes = [ den.policies.give ({ host, user, ... }: say "r-${read host}") ]; };
    # what a policy brings, beside a given user, and for a declared one: by the host it names, and by the user's own `host`
    brought-given = { den.policies.w = { host, ... }: [ (policy.include ({ host, ... }: say "r-${read host}")) ]; den.policies.give = { host, ... }: [ (policy.resolve.to "user" { user = { name = "u"; userName = "u"; classes = [ "user" ]; aspect = { }; }; }) ]; den.schema.host.includes = [ den.policies.w den.policies.give ]; };
    brought-waiting = { den.hosts.${x}.a.users.d = { }; den.policies.w = { host, ... }: [ (policy.include ({ host, user, ... }: say "r-${read host}")) ]; den.schema.host.includes = [ den.policies.w ]; };
    brought-user = { den.hosts.${x}.a.users.d = { }; den.policies.w = { host, ... }: [ (policy.include ({ user, ... }: say "r-${read user.host}")) ]; den.schema.host.includes = [ den.policies.w ]; };
  };
  run = where: k: field: way: marks (lib.evalModules { specialArgs.inputs = { inherit nixpkgs home-manager; den = api; self = { }; }; modules = [ api.flakeModule ({ den, ... }: let inherit (den.lib) policy; in {
    imports = [ (ways k { inherit den policy; }).${way} ];
    den.${kinds.${k}.at}.${x}.a = { }; den.schema.${k} = { options.tag = lib.mkOption { default = "-"; }; includes = [ den.aspects.kinds den.aspects.taken ]; };
    den.aspects = { a = say "a"; kinds = say "kind"; taken = say "taken"; nobody = say "nobody"; }; den.default.includes = [ (say "all") ];
    den.policies.put = (if where == "fleet" then (g: { fleet, ... }: g) else (g: { system, ... }: g)) (let h = (fields { inherit den; }).${field} den.${kinds.${k}.at}.${x}.a; in [ (policy.resolve.to k { ${k} = h; }) (policy.instantiate h) ]);
    den.policies.to-fleet = _: [ (policy.resolve.to "fleet" { fleet.name = "fleet"; }) ]; den.schema.flake.includes = lib.optional (where == "fleet") den.policies.to-fleet; den.schema.fleet.includes = lib.optional (where == "fleet") den.policies.put;
    den.schema.flake-system = { includes = lib.optional (where == "system") den.policies.put; excludes = [ den.policies.system-to-os-outputs den.policies.system-to-hm-outputs ]; };
  }) ]; }).config.flake.${kinds.${k}.out}.a.config;
  owed = field: way: lib.sort lib.lessThan ([ (if field == "aspect" then "own" else "a") ] ++ lib.optionals (way != "bare") ([ "all" "kind" ] ++ lib.optional (field != "excludes-one") "taken") ++ lib.optional (field == "includes") "more"
    ++ lib.optional (!(lib.elem way [ "alone" "bare" "user" ])) "r-${tags.${field}}" ++ lib.optional (way == "asks") "has");
in lib.listToAttrs (lib.concatMap (where: lib.concatMap (k: lib.concatMap (field: map (way: lib.nameValuePair "${k}-${where}-${field}-${way}" { expr = run where k field way; expected = owed field way; })
  ([ "alone" "bare" "listed" "policy" "unnamed" "brought" "brought-below" "class" "asks" ] ++ lib.optionals (k == "host") [ "given" "user" "brought-given" "brought-waiting" "brought-user" ])) (lib.attrNames tags)) [ "host" "home" ]) [ "fleet" "system" ])
