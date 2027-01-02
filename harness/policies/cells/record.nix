# A policy of a fleet hands over its hosts with a changed record, and asks for them: everything that stands at the host reads the change, and
# the registry and a neighbour that asks it do not. `answers`: ours, and Den's beside it; null is a refusal. Den keeps the record of the first
# policy whole; here two changes stand together, and one field with two values is refused where it is read.
{ denTest, lib, ... }:
let
  x = "x86_64-linux"; T = lib.types;
  slim = tag: { modules, ... }: (lib.evalModules { modules = builtins.filter (m: !(m ? nixpkgs)) modules ++ [ { config._module.freeformType = T.lazyAttrsOf T.raw; options.says = lib.mkOption { type = T.attrsOf (T.listOf T.str); default = { }; }; } ]; });
  say = k: v: { nixos.says.${k} = [ v ]; };
  tagOf = h: h.tag or "lost";
  # `hand`: what the policies hand over, host by host
  fleet = { hand, host ? { }, more ? (_: { }), policies ? [ "hosts" ], read ? (o: lib.mapAttrs (_: lib.sort lib.lessThan) o.a.config.says) }: denTest ({ den, config, ... }@s: let p = den.lib.policy; q = den.policies; h = den.hosts.${x}; in {
    imports = [ (more (s // { inherit p q h; })) ];
    den.schema.fleet.isEntity = true; den.schema.host.parent = "fleet";
    den.hosts.${x} = { a = { users.tux.classes = [ "user" ]; instantiate = slim "a"; } // host; b = { instantiate = slim "b"; }; };
    den.policies = lib.genAttrs policies (n: { fleet, ... }: lib.concatMap (r: [ (p.resolve.to "host" { host = r; }) (p.instantiate r) ]) (hand h n)) // { toFleet = _: [ (p.resolve.to "fleet" { fleet.name = "f"; }) ];
      atHost = { host, ... }: [ (p.include (say "policy" (tagOf host))) ]; atUser = { user, host, ... }: [ (p.include (say "user-policy" (tagOf host))) ]; };
    den.schema.flake.includes = [ q.toFleet ]; den.schema.fleet.includes = map (n: q.${n}) policies; den.schema.flake-system.excludes = [ q.system-to-os-outputs q.system-to-hm-outputs ];
    den.schema.host.includes = [ q.atHost ({ host, ... }: say "function" (tagOf host)) { nixos = { host, ... }: { says.module = [ (tagOf host) ]; }; } ]; den.schema.user.includes = [ q.atUser ];
    den.aspects.tux.user = { host, ... }: { };
    den.aspects.b.nixos = { host, ... }: { says.neighbour = [ (tagOf h.a) ]; };
    expr = read (config.flake.nixosConfigurations // { registry = tagOf h.a; neighbour = config.flake.nixosConfigurations.b.config.says.neighbour; });
  });
  both = f: h: _: [ (f h.a) h.b ]; tag = t: h: h // { tag = t; };
  answers = {
    aspect = [ ''{"asp":["env"],"function":["lost"],"module":["lost"],"policy":["lost"]}'' ''{"asp":["env"],"function":["lost"],"module":["lost"],"policy":["lost"]}'' ];
    below = [ ''{"function":["env"],"job":["env"],"module":["env"],"policy":["env"]}'' ''{"function":["env"],"job":["env"],"module":["env"],"policy":["env"]}'' ];
    builder = [ ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ];
    changed = [ ''{"function":["env"],"module":["env"],"policy":["env"]}'' ''{"function":["env"],"module":["env"],"policy":["env"]}'' ];
    includes = [ ''{"function":["lost"],"inc":["env"],"module":["lost"],"policy":["lost"]}'' ''{"function":["lost"],"inc":["env"],"module":["lost"],"policy":["lost"]}'' ];
    mapped = [ ''{"function":["env"],"module":["env"],"policy":["env"]}'' ''{"function":["env"],"module":["env"],"policy":["env"]}'' ];
    over = [ ''{"function":["env"],"module":["env"],"policy":["env"]}'' ''{"function":["env"],"module":["env"],"policy":["env"]}'' ];
    path = [ ''{"names":["b","z"]}'' ''{"names":["b","z"]}'' ];
    plain = [ ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ];
    poison = [ ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ];
    registry = [ ''{"neighbour":["lost"],"registry":"lost"}'' ''{"neighbour":["lost"],"registry":"lost"}'' ];
    two-alike = [ ''{"function":["one"],"module":["one"],"policy":["one"]}'' ''{"function":["one"],"module":["one"],"policy":["one"]}'' ];
    two-apart = [ ''{"function":["one"],"module":["one"],"policy":["one"],"zone":["two"]}'' ''{"function":["one"],"module":["one"],"policy":["one"],"zone":["none"]}'' ];
    two-clash = [ null ''{"function":["one"],"module":["one"],"policy":["one"]}'' ];
    two-one-plain = [ ''{"function":["one"],"module":["one"],"policy":["one"]}'' ''{"function":["one"],"module":["one"],"policy":["one"]}'' ];
    typed = [ ''{"function":["lost"],"module":["lost"],"name":["changed"],"policy":["lost"]}'' ''{"function":["lost"],"module":["lost"],"name":["changed"],"policy":["lost"]}'' ];
    unread-clash = [ ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ''{"function":["lost"],"module":["lost"],"policy":["lost"]}'' ];
    user = [ ''{"function":["env"],"module":["env"],"of-user":["env"],"policy":["env"]}'' ''{"function":["env"],"module":["env"],"of-user":["env"],"policy":["env"]}'' ];
    users = [ null ''{"function":["lost"],"module":["lost"],"policy":["lost"],"user-policy":["lost"]}'' ];
  };
in
{
  flake.tests.record = builtins.mapAttrs (n: c: let a = builtins.head answers.${n}; in { inherit (c) expr; } // (if a == null then { expectedError.type = "ThrownError"; } else { expected = builtins.fromJSON a; })) {
    plain = fleet { hand = both (h: h); }; changed = fleet { hand = both (tag "env"); };
    over = fleet { hand = both (tag "env"); host.tag = "own"; };
    registry = fleet { hand = both (tag "env"); read = o: { inherit (o) registry neighbour; }; };
    mapped = fleet { hand = both (h: h // builtins.mapAttrs (_: _: "env") { name' = null; tag = null; }); };
    typed = fleet { hand = both (h: h // { hostName = "changed"; }); more = _: { den.aspects.a.nixos = { host, ... }: { says.name = [ host.hostName ]; }; }; };
    two-apart = fleet { policies = [ "p1" "p2" ]; hand = h: n: if n == "p1" then [ (tag "one" h.a) h.b ] else [ (h.a // { zone = "two"; }) ]; more = _: { den.aspects.a.nixos = { host, ... }: { says.zone = [ (host.zone or "none") ]; }; }; };
    two-clash = fleet { policies = [ "p1" "p2" ]; hand = h: n: if n == "p1" then [ (tag "one" h.a) h.b ] else [ (tag "two" h.a) ]; };
    two-alike = fleet { policies = [ "p1" "p2" ]; hand = h: n: if n == "p1" then [ (tag "one" h.a) h.b ] else [ (tag "one" h.a) ]; };
    two-one-plain = fleet { policies = [ "p1" "p2" ]; hand = h: n: if n == "p1" then [ (tag "one" h.a) h.b ] else [ h.a ]; };
    unread-clash = fleet { policies = [ "p1" "p2" ]; hand = h: n: if n == "p1" then [ (h.a // { z = "1"; }) h.b ] else [ (h.a // { z = "2"; }) ]; };
    poison = fleet { hand = both (h: h // { z = throw "POISON"; }); };
    includes = fleet { hand = both (h: h // { includes = [ (say "inc" "env") ]; }); };
    aspect = fleet { hand = both (h: h // { aspect = say "asp" "env"; }); };
    builder = fleet { hand = both (h: h // { instantiate = slim "other"; intoAttr = [ "nixosConfigurations" "a" ]; }); };
    path = fleet { hand = both (h: h // { intoAttr = [ "nixosConfigurations" "z" ]; }); read = o: { names = builtins.attrNames (removeAttrs o [ "registry" "neighbour" ]); }; };
    below = fleet { hand = both (tag "env"); more = { p, ... }: { den.schema.job.isEntity = true; den.schema.host.includes = [ ({ ... }: { }) (p.mkPolicy "open" ({ host, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ])) ]; den.schema.job.includes = [ ({ host, ... }: say "job" (tagOf host)) ]; }; };
    user = fleet { hand = both (tag "env"); more = { den, ... }: { den.default.includes = [ ({ user, host, ... }: say "of-user" (tagOf host)) ]; }; };
    users = fleet { hand = both (h: h // { users = h.users // { amy = { name = "amy"; userName = "amy"; classes = [ "user" ]; }; }; }); };
  };
}
