# A question to the registry (`den.hosts.<system>.<name>.hasAspect`) reads what that entity reaches, and no list of anybody else.
# Host `a` (user amy) is asked. Another list is computed from its answer, or throws. Each cell stands twice: `a` before the other
# host by name, and after it, so an answer that hangs on who is read first shows. The ring, which must stop by name, is
# `refuse-registry-ring` (harness/refusals.json).
{ h }:
let
  lib = h.np;
  x = "x86_64-linux";
  entry = import h.root { gen.lib.roster = h.r; nixpkgs = h.nixpkgsPath; };
  open.config._module.freeformType = lib.types.lazyAttrsOf (lib.types.listOf lib.types.str);
  configuration =
    a: b: body:
    (lib.evalModules {
      specialArgs.inputs = {
        den = entry;
        self = { };
        nixpkgs = {
          lib = lib // { nixosSystem = args: lib.evalModules { modules = args.modules ++ [ open ]; }; };
          outPath = h.nixpkgsPath;
          legacyPackages.${x} = { };
        };
      };
      modules = [
        entry.flakeModule
        ({ den, ... }: {
          den.schema.user.classes = [ "user" ];
          den.schema.guest.isEntity = true;
          den.schema.fleet.isEntity = true;
          den.hosts.${x} = { ${a}.users.amy = { }; ${b}.users.bob = { }; };
          den.homes.${x}.cyd = { };
          den.aspects.flag.nixos.marks = [ "flag" ];
          den.aspects.told.nixos.marks = [ "told" ];
          den.aspects.role.includes = [ den.aspects.flag ];
          den.policies.guests = { host, ... }: lib.optional (host.name == a) (den.lib.policy.resolve.to "guest" { guest.name = "g"; });
          den.policies.more = { host, ... }: [ (den.lib.policy.resolve.to "user" { user = { name = "eve"; classes = [ "user" ]; }; }) ];
          den.policies.put = { host, ... }: [ (den.lib.policy.include den.aspects.role) ];
          den.policies.fleet = _: [ (den.lib.policy.resolve.to "fleet" { fleet.name = "f"; }) ];
          den.policies.places = { fleet, ... }: lib.concatMap (host: [ (den.lib.policy.resolve.to "host" { inherit host; }) (den.lib.policy.instantiate host) ]) (builtins.attrValues den.hosts.${x});
        })
        ({ den, ... }: body { inherit den a b; asked = den.hosts.${x}.${a}; flag = den.aspects.flag; })
      ];
    }).config;
  boom = throw "another entity's list was read";
  # what brings `flag` to `a`, or does not: whether `a` has it, whether amy has it
  graphs = {
    listed = [ true false (e: { den.aspects.${e.a}.includes = [ e.flag ]; }) ];
    absent = [ false false (_: { }) ];
    role = [ true false (e: { den.aspects.${e.a}.includes = [ { includes = [ e.den.aspects.role ]; } ]; }) ];
    user = [ true true (e: { den.aspects.amy.includes = [ e.flag ]; }) ];
    kind = [ true false (e: { den.schema.host.includes = [ e.flag ]; }) ];
    # known only when the function is applied: its lists are read then
    function = [ true false (e: { den.aspects.${e.a}.includes = [ e.den.aspects.fn ]; den.aspects.fn = { host, ... }: { includes = [ e.den.aspects.role ]; }; }) ];
    given = [ true true (e: { den.aspects.${e.a}.includes = [ { provides.to-users.includes = [ e.den.aspects.role ]; } ]; }) ];
    policy = [ true false (e: { den.aspects.${e.a}.includes = [ e.den.policies.put ]; }) ];
    guest = [ true false (e: { den.aspects.${e.a}.includes = [ e.den.policies.guests ]; den.schema.guest.includes = [ e.flag ]; }) ];
    granted = [ true false (e: { den.aspects.${e.a}.includes = [ e.den.policies.more ]; den.aspects.eve.includes = [ e.flag ]; }) ];
    placed = [ true false (e: { den.schema.flake.includes = [ e.den.policies.fleet ]; den.schema.fleet.includes = [ e.den.policies.places ]; den.aspects.${e.a}.includes = [ e.flag ]; }) ];
    excluded-kind = [ false false (e: { den.schema.host.excludes = [ e.flag ]; den.aspects.${e.a}.includes = [ e.den.aspects.role ]; }) ];
    excluded-host = [ false false (e: { den.aspects.${e.a} = { excludes = [ e.flag ]; includes = [ e.den.aspects.role ]; }; den.aspects.amy.includes = [ e.flag ]; }) ];
    excluded-policy = [ false false (e: { den.policies.no = { host, ... }: [ (e.den.lib.policy.exclude e.flag) ]; den.aspects.${e.a}.includes = [ e.den.policies.no e.den.aspects.role ]; }) ];
  };
  others = {
    computed = e: { den.aspects.${e.b}.includes = lib.optional (e.asked.hasAspect e.flag) e.den.aspects.told; den.aspects.nobody.includes = lib.optional (e.asked.hasAspect e.flag) e.den.aspects.told; };
    throws = e: { den.aspects.${e.b}.includes = boom; den.aspects.bob.includes = boom; den.aspects.nobody.includes = boom; };
  };
  # of `computed` the other host's own answer is read too: it was built from this one's
  read = other: want: a: b: body:
    let
      den = (configuration a b (e: { imports = [ (body e) (others.${other} e) ]; })).den;
      has = who: aspect: who.hasAspect den.aspects.${aspect};
      host = den.hosts.${x}.${a};
    in
    {
      expr = { host = has host "flag"; user = has host.users.amy "flag"; } // lib.optionalAttrs (other == "computed") { told = has den.hosts.${x}.${b} "told"; };
      expected = { host = builtins.elemAt want 0; user = builtins.elemAt want 1; } // lib.optionalAttrs (other == "computed") { told = builtins.elemAt want 0; };
    };
  home = a: b:
    let
      den = (configuration a b (e: { den.aspects.${a}.includes = [ e.flag ]; den.aspects.${b}.includes = boom; den.aspects.cyd.includes = lib.optional (e.asked.hasAspect e.flag) e.den.aspects.role; })).den;
    in
    { expr = den.homes.${x}.cyd.hasAspect den.aspects.flag; expected = true; };
  # and a home's list is no host's. (Where a policy places the hosts it is read: the walk for them looks below a home too.)
  beside = a: b:
    {
      expr = (configuration a b (e: { den.aspects.${a}.includes = [ e.flag ]; den.aspects.cyd.includes = boom; })).den.hosts.${x}.${a}.hasAspect { name = "flag"; meta.aspect-chain = [ ]; };
      expected = true;
    };
  both = n: f: { ${n} = f "one" "two"; "${n}-r" = f "zed" "abe"; };
in
lib.concatMapAttrs (g: want: lib.concatMapAttrs (o: _: both "registry-${g}-${o}" (a: b: read o want a b (builtins.elemAt want 2))) others) graphs
// both "registry-home" home
// both "registry-beside-home" beside
// {
  # what stands two steps below an entity is contained in it, of whatever kind
  registry-deep-kinds = {
    expr =
      let
        defs = value: [ { file = "cell.nix"; inherit value; } ];
        d = import (h.root + "/core/kernel.nix") {
          gen = h.r;
          inherit lib;
          transition = false;
          schema = defs {
            disk = { parent = "host"; registry = "disks"; };
            part = { parent = "disk"; registry = "parts"; includes = [ d.aspects.flag ]; };
            cluster = { registry = "clusters"; options.class = lib.mkOption { type = lib.types.str; default = "nixos"; }; };
            node = { parent = "cluster"; registry = "nodes"; };
            pod = { parent = "node"; registry = "pods"; includes = [ d.aspects.flag ]; };
          };
          registries.hosts = defs { ${x} = { one.disks.root.parts.p = { }; two = { }; }; };
          registries.clusters = defs { full.nodes.n.pods.p = { }; empty = { }; };
          aspects = defs { flag.nixos.marks = [ "flag" ]; };
        };
      in
      lib.mapAttrs (_: e: e.hasAspect d.aspects.flag) (d.registry.hosts.${x} // d.registry.clusters);
    expected = { one = true; two = false; full = true; empty = false; };
  };
  # what the entity reaches itself still stops the question
  registry-own = {
    expr = (builtins.tryEval ((configuration "one" "two" (e: { den.aspects.one.includes = [ e.den.aspects.bad ]; den.aspects.bad.includes = boom; })).den.hosts.${x}.one.hasAspect { name = "flag"; meta.aspect-chain = [ ]; })).success;
    expected = false;
  };
  refuse-registry-ring =
    let
      den = (configuration "one" "two" (e: {
        den.aspects.one.includes = lib.optional (e.den.hosts.${x}.two.hasAspect e.flag) e.den.aspects.told;
        den.aspects.two.includes = lib.optional (e.asked.hasAspect e.flag) e.den.aspects.told;
      })).den;
    in
    den.hosts.${x}.one.hasAspect den.aspects.flag;
}
