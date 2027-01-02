# Programs on a fleet whose two hosts a policy places, each with a user that a policy gives: { tree; } -> name -> { expr; expected; }.
# `names-*`: the names asked alone, and `one-*`: one host built, where exactly one thing throws that nobody asked for.
{ tree }:
let
  f = builtins.getFlake ("path:" + toString tree); lib = import (f.inputs.nixpkgs + "/lib"); x = "x86_64-linux"; t = lib.types;
  free.config._module.freeformType = t.lazyAttrsOf t.raw;
  slim = q: lib.evalModules { specialArgs = q.specialArgs or { }; modules = q.modules ++ [ free { options.marks = lib.mkOption { type = t.listOf t.str; default = [ ]; }; } ]; };
  nixpkgs = { lib = lib // { nixosSystem = slim; }; outPath = f.inputs.nixpkgs.outPath; legacyPackages.${x} = { }; };
  api = import tree { inherit nixpkgs; inherit (f.inputs) gen; };
  say = m: { nixos.marks = [ m ]; };
  run = runIn true true;
  runIn = place: grant: body: (lib.evalModules { specialArgs.inputs = { inherit nixpkgs; den = api; self = { }; }; modules = [ api.flakeModule ({ den, ... }: let inherit (den.lib) policy; in {
    imports = [ (body { inherit den policy lib say; }) ];
    den.hosts.${x} = { a = { }; b = { }; };
    den.policies = {
      to-fleet = _: [ (policy.resolve.to "fleet" { fleet = { name = "fleet"; aspect = { }; }; }) ];
      put = { fleet, ... }: lib.concatMap (n: let host = den.hosts.${x}.${n}; in [ (policy.resolve.to "host" { inherit host; }) (policy.instantiate host) ]) [ "a" "b" ];
      give = { host, ... }: [ (policy.resolve.to "user" { user = { name = "u"; userName = "u"; classes = [ "user" ]; aspect = den.aspects.u; }; }) ];
    };
    den.aspects.u = say "u";
    den.schema.flake.includes = lib.optional place den.policies.to-fleet; den.schema.fleet.includes = [ den.policies.put ]; den.schema.host.includes = [ den.batteries.user-aspects den.batteries.mutual-provider ] ++ lib.optional grant den.policies.give;
    den.schema.flake-system.excludes = lib.optionals place [ den.policies.system-to-os-outputs den.policies.system-to-hm-outputs ];
  }) ]; }).config;
  marks = c: n: c.flake.nixosConfigurations.${n}.config.marks;
  names = c: builtins.concatStringsSep " " (builtins.attrNames c.flake.nixosConfigurations);
  further = { policy, ... }: n: [ (policy.instantiate { name = "more-${n}"; class = "nixos"; system = x; intoAttr = [ "nixosConfigurations" "more-${n}" ]; instantiate = slim; }) ];
  asked = { den, ... }: { den.aspects.n.nixos.marks = [ "n" ]; den.aspects.a.includes = [ den.aspects.n ]; };
  two = c: { a = marks c "a"; b = marks c "b"; };
  excluding = more: runIn true false (args@{ den, say, ... }: { imports = [ (more args) ]; den.aspects.n = say "n"; den.aspects.a = say "a" // { includes = [ den.aspects.n ]; }; den.aspects.b = say "b" // { includes = [ den.aspects.n ]; }; });
  # both hosts list `n` and `o`, and a policy that says nothing, and say whether they have `n`
  asks = { den, lib, ... }: { nixos = { host, ... }: { marks = lib.optional (host.hasAspect den.aspects.n) "has"; }; };
  lists = a: { den.policies.any = { host, ... }: [ ]; den.aspects.n = a.say "n"; den.aspects.o = a.say "o"; den.schema.host.includes = [ a.den.aspects.n a.den.aspects.o a.den.policies.any (asks a) ]; };
  sortedTwo = c: builtins.mapAttrs (_: ms: builtins.concatStringsSep " " (builtins.sort builtins.lessThan ms)) (two c);
  handing = at-a: at-b: more: sortedTwo (runIn true false (a: { imports = [ (lists a) (more a) (puts a (h: { h = h // (if h.name == "a" then at-a else at-b) a; })) ]; }));
  # each host in a scope of its own, of which the one of `a` excludes `n`
  in-scopes = { den, policy, lib, ... }: { den.schema.fleet.isEntity = true;
    den.policies.to-fleet = lib.mkForce (_: map (n: policy.resolve.to "fleet" { fleet = { name = "fleet-${n}"; aspect = { }; of = n; } // lib.optionalAttrs (n == "a") { excludes = [ den.aspects.n ]; }; }) [ "a" "b" ]);
    den.policies.put = lib.mkOverride 10 ({ fleet, ... }: let host = den.hosts.${x}.${fleet.of}; in [ (policy.resolve.to "host" { inherit host; }) (policy.instantiate host) ]); };
  user = { den, policy, ... }: n: policy.resolve.to "user" { user = { name = n; userName = n; classes = [ "user" ]; aspect = den.aspects.${n}; }; };
  # a policy that gives a user, one that gives the user a name says, and the one who binds it; one that excludes who gives
  gives = a: { den.policies.w = { host, ... }: [ (user a "w") ]; den.aspects.w = a.say "w"; };
  wants = a: { den.policies.k = { host, ... }: [ (a.policy.resolve { k = "v"; }) ]; den.policies.by-name = { host, k, ... }: [ (user a k) ]; den.aspects.v = a.say "v"; den.schema.host.includes = [ a.den.policies.by-name ]; };
  cuts = a: { den.policies.no = { host, ... }: [ (a.policy.exclude a.den.policies.give) ]; };
  # the hosts placed otherwise: `says`: a host -> { h; includes ? }
  tagged = a: { imports = [ (puts a (h: { h = h // { tag = "t-${h.name}"; }; })) ]; den.schema.host.options.tag = a.lib.mkOption { default = "-"; }; };
  puts = { den, policy, lib, ... }: says: { den.policies.put = lib.mkForce ({ fleet, ... }: lib.concatMap (n: let host = den.hosts.${x}.${n}; s = says host; in [ (policy.resolve.to.withIncludes "host" (s.includes or [ ]) { host = s.h; }) (policy.instantiate s.h) ]) [ "a" "b" ]); };
in {
  # an aspect that is a module: what its functions are registered as stands in the aspect itself
  module-function = { expr = two (run ({ say, ... }: { den.aspects.a = { config, ... }: { includes = [ ({ host, ... }: say "in-${host.name}") ]; }; })); expected = { a = [ "u" "in-a" ]; b = [ "u" ]; }; };
  module-user = { expr = two (run ({ say, ... }: { den.aspects.u = { config, ... }: { includes = [ ({ host, user, ... }: say "${user.name}-at-${host.name}") ]; }; })); expected = { a = [ "u-at-a" "u" ]; b = [ "u-at-b" "u" ]; }; };
  # the same beside an aspect an entity lists, which has one too
  module-both = { expr = two (run ({ say, ... }: { den.aspects.a = { config, ... }: { includes = [ ({ host, ... }: say "in-${host.name}") ]; }; den.schema.host.includes = [ ({ host, ... }: say "all-${host.name}") ]; })); expected = { a = [ "u" "in-a" "all-a" ]; b = [ "u" "all-b" ]; }; };
  # a class function that takes no more than it names, where policies place the hosts and where none does
  closed = { expr = two (run ({ ... }: { den.aspects.a.nixos = { host }: { marks = [ "at-${host.name}" ]; }; })); expected = { a = [ "u" "at-a" ]; b = [ "u" ]; }; };
  closed-granted = { expr = two (runIn false true ({ ... }: { den.aspects.a.nixos = { host }: { marks = [ "at-${host.name}" ]; }; })); expected = { a = [ "u" "at-a" ]; b = [ "u" ]; }; };
  closed-plain = { expr = two (runIn false false ({ ... }: { den.aspects.a.nixos = { host }: { marks = [ "at-${host.name}" ]; }; })); expected = { a = [ "at-a" ]; b = [ ]; }; };

  # A policy written in place asks for a name from above and for one output more, where no policy grants a user: it is served as a declared one is,
  # and as it is where one does. Den refuses the unnamed one by name (`den`), and serves the declared one alike
  further-of-a-host = { expr = names (runIn true false (a: { den.schema.host.includes = [ ({ host, fleet, ... }: further a host.name) ]; })); expected = "a b more-a more-b"; den = "refused"; };
  further-of-a-user = { expr = names (runIn true false (a: { den.hosts.${x}.a.users.v = { }; den.schema.user.includes = [ ({ host, user, fleet, ... }: further a user.name) ]; })); expected = "a b more-v"; den = "refused"; };
  further-declared = { expr = names (runIn true false (a: { den.policies.more = { host, fleet, ... }: further a host.name; den.schema.host.includes = [ a.den.policies.more ]; })); expected = "a b more-a more-b"; };
  # and where it stands at a host, at a user that a policy gives and at a declared one, whom the walk for the scopes does not hear
  further-everywhere = { expr = names (run (a: { den.hosts.${x}.a.users.v = { }; den.policies = { at-host = { host, ... }: further a "h-${host.name}"; at-user = { host, user, ... }: further a "${user.name}-${host.name}"; at-v = { host, ... }: further a "v"; by-default = { host, ... }: further a "d-${host.name}"; to-users = { host, ... }: further a "t"; };
    den.schema.host.includes = [ a.den.policies.at-host ]; den.schema.user.includes = [ a.den.policies.at-user ]; den.aspects.v.includes = [ a.den.policies.at-v ]; den.default.includes = [ a.den.policies.by-default ]; den.aspects.a.provides.v.includes = [ a.den.policies.to-users ]; }));
    expected = "a b more-d-a more-d-b more-h-a more-h-b more-t more-u-a more-u-b more-v more-v-a"; };
  further-granted = { expr = names (run (a: { den.schema.host.includes = [ ({ host, fleet, ... }: further a host.name) ]; })); expected = "a b more-a more-b"; den = "refused"; };

  # Two placed hosts, and one is asked what it has: in the graph of that host alone the other is no root. Den's answers
  asked-by-a-module = { expr = two (run (a: { imports = [ (asked a) ]; den.schema.host.includes = [ { nixos = { host, ... }: { marks = [ "has-${toString (host.hasAspect a.den.aspects.n)}" ]; }; } ]; })); expected = { a = [ "u" "n" "has-1" ]; b = [ "u" "has-" ]; }; };
  asked-by-a-policy = { expr = two (run (a: { imports = [ (asked a) ]; den.schema.host.includes = [ ({ host, ... }: [ (a.policy.include { nixos.marks = [ "has-${toString (host.hasAspect a.den.aspects.n)}" ]; }) ]) ]; })); expected = { a = [ "u" "n" "has-1" ]; b = [ "u" "has-" ]; }; };

  # What the whole list of a placed host says, and not its kind's part alone, decides who its users are: what `den.default` binds, gives and
  # excludes, what its own aspect does, what the policy that places it says of it. Den's answers; where it refuses, `den`
  heard-binds = { expr = two (run (a: { imports = [ (wants a) ]; den.default.includes = [ a.den.policies.k ]; })); expected = { a = [ "v" "u" ]; b = [ "v" "u" ]; }; };
  heard-binds-above = { expr = two (run (a: { imports = [ (wants a) ]; den.schema.fleet.includes = [ ({ fleet, ... }: [ (a.policy.resolve { k = "v"; }) ]) ]; })); expected = { a = [ "v" "u" ]; b = [ "v" "u" ]; }; };
  heard-gives = { expr = two (run (a: { imports = [ (gives a) ]; den.default.includes = [ a.den.policies.w ]; })); expected = { a = [ "w" "u" ]; b = [ "w" "u" ]; }; den = "refused"; };
  # once, also where a declared user stands beside him, at whom that policy stands too: what his kind says for him, and his home
  heard-gives-once = { expr = two (run (a: { imports = [ (gives a) ]; den.hosts.${x} = { a.users.d = { }; b.users.d = { }; }; den.default.includes = [ a.den.policies.w ]; den.schema.user.includes = [ ({ user, ... }: a.say "for-${user.name}") ]; })); expected = { a = [ "w" "for-w" "u" "for-u" "for-d" ]; b = [ "w" "for-w" "u" "for-u" "for-d" ]; }; den = "refused"; };
  # but not where a name it reads is bound again at the declared user: what it gives there is another one
  heard-gives-rebound = { expr = marks (runIn true false (a: { den.hosts.${x}.a.users.d = { }; den.aspects = { d.includes = [ a.den.policies.again ]; v = a.say "v"; w = a.say "w"; }; den.policies = { k = { host, ... }: [ (a.policy.resolve { k = "w"; }) ]; again = { user, ... }: [ (a.policy.resolve { k = "v"; }) ]; by = { host, k, ... }: [ (user a k) ]; }; den.default.includes = [ a.den.policies.by ]; den.schema.host.includes = [ a.den.policies.k ]; })) "a"; expected = [ "v" "w" ]; };
  heard-gives-asking = { expr = two (run (a: { imports = [ (gives a) (asked a) ]; den.policies.w = a.lib.mkForce ({ host, ... }: a.lib.optional (host.name == "b" && a.den.hosts.${x}.a.hasAspect a.den.aspects.n) (user a "w")); den.default.includes = [ a.den.policies.w ]; })); expected = { a = [ "u" "n" ]; b = [ "w" "u" ]; }; den = "refused"; };
  # the same asked by one without a name, who is heard as the list itself is read
  heard-gives-asking-unnamed = { expr = two (run (a: { imports = [ (gives a) ]; den.aspects.n = a.say "n"; den.aspects.b.includes = [ a.den.aspects.n ]; den.default.includes = [ ({ host, ... }: a.lib.optional (host.name == "a" && a.den.hosts.${x}.b.hasAspect a.den.aspects.n) (user a "w")) ]; })); expected = { a = [ "w" "u" ]; b = [ "u" "n" ]; }; den = "refused"; };
  heard-cuts = { expr = two (run (a: { imports = [ (cuts a) ]; den.default.includes = [ a.den.policies.no ]; })); expected = { a = [ ]; b = [ ]; }; };
  heard-cuts-at-home = { expr = two (run (a: { imports = [ (cuts a) ]; den.aspects.a.includes = [ a.den.policies.no ]; })); expected = { a = [ ]; b = [ "u" ]; }; };
  heard-cuts-of-the-kind = { expr = two (run (a: { imports = [ (gives a) ]; den.aspects.g = a.say "g" // { includes = [ a.den.policies.w ]; }; den.policies.no = { host, ... }: a.lib.optional (host.name == "a") (a.policy.exclude a.den.aspects.g); den.schema.host.includes = [ a.den.policies.no ]; den.aspects.a.includes = [ a.den.aspects.g ]; den.aspects.b.includes = [ a.den.aspects.g ]; })); expected = { a = [ "u" ]; b = [ "w" "u" "g" ]; }; };
  heard-beside-declared = { expr = two (run (a: { imports = [ (wants a) ]; den.hosts.${x}.a.users.d = { }; den.aspects.d = a.say "d"; den.default.includes = [ a.den.policies.k ]; })); expected = { a = [ "v" "u" "d" ]; b = [ "v" "u" ]; }; };
  heard-in-the-scope = { expr = two (run (a: { imports = [ (gives a) ]; den.aspects.a.includes = [ ({ fleet, ... }: { nixos.marks = [ fleet.name ]; includes = [ a.den.policies.w ]; }) ]; })); expected = { a = [ "w" "u" "fleet" ]; b = [ "u" ]; }; };
  # who is found is the same wherever he is read: in the registry's answer, and in the names of what his policies have built
  heard-by-the-registry = { expr = (run (a: { imports = [ (wants a) ]; den.default.includes = [ a.den.policies.k ]; flake.has = a.den.hosts.${x}.a.hasAspect a.den.aspects.v; })).flake.has; expected = true; };
  heard-by-the-outputs = { expr = names (run (a: { imports = [ (wants a) ]; den.default.includes = [ a.den.policies.k ]; den.policies.at-user = { host, user, ... }: further a "${user.name}-${host.name}"; den.schema.user.includes = [ a.den.policies.at-user ]; })); expected = "a b more-u-a more-u-b more-v-a more-v-b"; };
  # what the policy that places a host says of it, and lists for it there
  placed-with = { expr = two (run (a: { imports = [ (gives a) (puts a (h: { inherit h; includes = [ a.den.policies.w ({ host, ... }: [ (a.policy.include (a.say "i")) ]) ]; })) ]; })); expected = { a = [ "w" "u" "i" ]; b = [ "w" "u" "i" ]; }; };
  placed-includes = { expr = two (run (a: { den.hosts.${x}.a.includes = [ ({ host, ... }: [ (user a "gone") ]) ]; den.aspects.gone = a.say "gone"; imports = [ (gives a) (puts a (h: { h = h // { includes = [ a.den.policies.w (a.say "h") ]; }; })) ]; })); expected = { a = [ "w" "u" "h" ]; b = [ "w" "u" "h" ]; }; };
  placed-aspect = { expr = two (run (a: { imports = [ (gives a) (puts a (h: { h = h // { aspect = a.say "own" // { includes = [ a.den.policies.w ]; }; }; })) ]; den.aspects.a = a.say "gone"; })); expected = { a = [ "w" "u" "own" ]; b = [ "w" "u" "own" ]; }; };
  placed-field = { expr = two (run (a: { imports = [ (gives a) (puts a (h: { h = h // { zone = "w"; }; })) ]; den.policies.w = a.lib.mkForce ({ host, ... }: [ (user a host.zone) ]); den.schema.host.includes = [ a.den.policies.w ]; })); expected = { a = [ "w" "u" ]; b = [ "w" "u" ]; }; };

  # What a policy writes for a class asks the finished host, as a class function does: an aspect that another policy brings, one the other host has
  content-asks-brought = { expr = two (run (a: { den.aspects.n = a.say "n"; den.policies = { br = { host, ... }: a.lib.optional (host.name == "a") (a.policy.include a.den.aspects.n); i = { host, ... }: [ (a.policy.include { nixos.marks = [ "has-${toString (host.hasAspect a.den.aspects.n)}" ]; }) ]; }; den.schema.host.includes = [ a.den.policies.i a.den.policies.br ]; })); expected = { a = [ "u" "n" "has-1" ]; b = [ "u" "has-" ]; }; };
  content-asks-of-the-user = { expr = two (run (a: { den.policies.i = { host, ... }: [ (a.policy.include { nixos.marks = [ "has-${toString (host.hasAspect a.den.aspects.u)}" ]; }) ]; den.schema.host.includes = [ a.den.policies.i ]; })); expected = { a = [ "u" "has-1" ]; b = [ "u" "has-1" ]; }; den = "has-"; };
  content-asks-at-a-user = { expr = two (run (a: { den.aspects.n = a.say "n"; den.policies.i = { host, user, ... }: [ (a.policy.include { nixos.marks = [ "has-${toString (user.hasAspect a.den.aspects.n)}" ]; }) ]; den.schema.user.includes = [ a.den.policies.i ]; })); expected = { a = [ "u" "has-" ]; b = [ "u" "has-" ]; }; };
  # the lists are decided early all the same, and a question there that is not answered yet is refused
  list-asks-early = { expr = (builtins.tryEval (builtins.deepSeq (two (run (a: { den.aspects.n = a.say "n"; den.policies = { br = { host, ... }: [ (a.policy.include a.den.aspects.n) ]; i = { host, ... }: [ (a.policy.include { includes = a.lib.optional (host.hasAspect a.den.aspects.n) (a.say "i"); }) ]; }; den.schema.host.includes = [ a.den.policies.i a.den.policies.br ]; }))) true)).success; expected = false; };

  # and a function that is applied to the host there reads it as that policy handed it over: in what it lists, in who it gives, in an attribute others
  # collect; so with a declared user whom a policy gives again with more said about him
  told-in-the-list = { expr = two (run (a: { imports = [ (tagged a) ]; den.schema.host.includes = [ ({ host, ... }: a.say host.tag) ({ host, ... }: [ (a.policy.include (a.say "p-${host.tag}")) ]) ]; })); expected = { a = [ "u" "t-a" "p-t-a" ]; b = [ "u" "t-b" "p-t-b" ]; }; };
  told-who-is-given = { expr = (run (a: { imports = [ (tagged a) ]; den.aspects.t-a = { }; den.aspects.t-b = { }; den.schema.host.includes = [ ({ host, ... }: [ (user a host.tag) ]) { nixos = { host, ... }: { marks = [ (toString (host.hasAspect a.den.aspects.t-a)) ]; }; } ]; })).flake.nixosConfigurations.a.config.marks; expected = [ "u" "1" ]; den = "refused"; };
  told-in-an-attribute = { expr = marks (run (a: { imports = [ (tagged a) ]; den.quirks.q.description = "d"; den.policies.co = { host, ... }: [ (a.policy.pipe.from "q" [ (a.policy.pipe.collectAll ({ host, ... }: true)) ]) ]; den.schema.host.includes = [ ({ host, ... }: { q = [ host.tag ]; }) { nixos = { q, ... }: { marks = q; }; } a.den.policies.co ]; })) "a"; expected = [ "u" "t-a" "t-b" ]; };
  told-below = { expr = marks (run (a: { imports = [ (tagged a) ]; den.schema.job.includes = [ a.den.policies.at-job ({ job, host, ... }: a.say "l-${host.tag}") ]; den.policies = { j = { host, ... }: [ (a.policy.resolve.to "job" { job.name = "j"; host = host // { tag = "J"; }; }) ]; at-job = { job, ... }: [ (a.policy.include ({ job, host, ... }: a.say "b-${host.tag}")) ]; }; den.schema.host.includes = [ a.den.policies.j ]; })) "a"; expected = [ "u" "b-J" "l-J" ]; };
  told-of-a-user = { expr = marks (runIn true false (a: { den.schema.user.options.tag = a.lib.mkOption { default = "-"; }; den.hosts.${x}.a.users.v = { }; den.policies.g = { host, ... }: a.lib.optional (host.name == "a") (a.policy.resolve.to "user" { user = a.den.hosts.${x}.a.users.v // { tag = "new"; }; }); den.schema.host.includes = [ a.den.policies.g ({ user, ... }: [ (a.policy.include (a.say "${user.name}-${user.tag}")) ]) ]; })) "a"; expected = [ "v-new" ]; den = "v--"; };

  # A place that was read while the users were found is not read again, unless what stands there may ask for a user that it gave: in the list, in what a
  # policy brings, or in a question whose answer is that user's. Den applies a host's function to no such user, and refuses the question
  given-in-the-list = { expr = two (run (a: { den.policies.i = { host, ... }: [ (a.policy.include (a.say "i")) ]; den.schema.host.includes = [ ({ user, ... }: { includes = [ a.den.policies.i ]; }) ]; })); expected = { a = [ "u" "i" ]; b = [ "u" "i" ]; }; den = "u"; };
  given-writes = { expr = two (run (a: { den.policies.i = { host, ... }: [ (a.policy.include (a.say "i")) ]; den.schema.host.includes = [ a.den.policies.i ({ user, ... }: a.say "for-${user.name}") ]; })); expected = { a = [ "u" "for-u" "i" ]; b = [ "u" "for-u" "i" ]; }; den = "u i"; };
  given-in-what-is-brought = { expr = two (run (a: { den.policies.i = { host, ... }: [ (a.policy.include ({ user, ... }: a.say "for-${user.name}")) ]; den.schema.host.includes = [ a.den.policies.i ]; })); expected = { a = [ "u" "for-u" ]; b = [ "u" "for-u" ]; }; den = "u"; };
  given-in-a-question = { expr = two (run (a: { den.policies.i = { host, ... }: a.lib.optional (host.hasAspect a.den.aspects.u) (a.policy.include (a.say "i")); den.schema.host.includes = [ a.den.policies.i ]; })); expected = { a = [ "u" "i" ]; b = [ "u" "i" ]; }; den = "refused"; };
  # and one who is given only because of such a user comes too late: refused by name. Den, which applies no function to him, has `u` alone
  given-too-late = { expr = (builtins.tryEval (builtins.deepSeq (two (run (a: { imports = [ (gives a) ]; den.schema.host.includes = [ ({ user, ... }: { includes = a.lib.optional (user.name == "u") a.den.policies.w; }) ]; }))) true)).success; expected = false; den = "u"; };
  # what a function was applied to there asks as it does in the settled graph
  applied-to-the-host = { expr = two (run (a: { den.schema.host.includes = [ ({ host, ... }: [ (a.policy.include (a.say "has-${toString (host.hasAspect a.den.aspects.u)}")) ]) ]; })); expected = { a = [ "u" "has-1" ]; b = [ "u" "has-1" ]; }; den = "has-"; };
  applied-where-nobody-places = { expr = two (runIn false true (a: { den.schema.host.includes = [ ({ host, ... }: [ (a.policy.include (a.say "has-${toString (host.hasAspect a.den.aspects.u)}")) ]) ]; })); expected = { a = [ "u" "has-1" ]; b = [ "u" "has-1" ]; }; den = "has-"; };
  applied-to-a-user = { expr = two (run (a: { den.hosts.${x}.a.users.v = { }; den.aspects.n = a.say "n"; den.aspects.v.includes = [ a.den.policies.br ]; den.policies.br = { user, ... }: [ (a.policy.include a.den.aspects.n) ]; den.schema.host.includes = [ ({ host, user, ... }: [ (a.policy.include (a.say "${user.name}-${toString (user.hasAspect a.den.aspects.n)}")) ]) ]; })); expected = { a = [ "n" "u" "v-1" "u-" ]; b = [ "u" "u-" ]; }; };

  # the names asked alone: in each exactly one thing throws
  names-body = { expr = names (run ({ ... }: { den.aspects.a.nixos = _: throw "body"; den.aspects.b.nixos.marks = [ (throw "body") ]; })); expected = "a b"; };
  names-function = { expr = names (run ({ ... }: { den.aspects.a = { host, ... }: { nixos = _: throw "body"; }; })); expected = "a b"; };
  names-user = { expr = names (run ({ lib, ... }: { den.aspects.u = lib.mkForce { nixos = _: throw "user"; user = _: throw "user"; }; })); expected = "a b"; };
  names-declared-user = { expr = names (run ({ ... }: { den.hosts.${x}.a.users.v = { }; den.aspects.v.nixos = _: throw "user"; })); expected = "a b"; };
  names-included = { expr = names (run ({ policy, ... }: { den.schema.host.includes = [ ({ host, ... }: [ (policy.include { nixos = throw "content"; }) ]) ]; })); expected = "a b"; };
  names-provided = { expr = names (run ({ policy, ... }: { den.schema.host.includes = [ ({ host, ... }: [ (policy.provide { class = "nixos"; module = throw "content"; }) ]) ]; })); expected = "a b"; };
  names-attribute = { expr = names (run ({ ... }: { den.quirks.q.description = "d"; den.aspects.a.q = throw "attribute"; den.aspects.b.nixos = { q, ... }: { marks = q; }; })); expected = "a b"; };
  names-pipe = { expr = names (run ({ policy, ... }: { den.quirks.q.description = "d"; den.aspects.a.q = throw "attribute"; den.schema.host.includes = [ ({ host, ... }: [ (policy.pipe.from "q" [ (policy.pipe.collect (throw "pipe")) ]) ]) ]; })); expected = "a b"; };
  names-instantiate = { expr = names (run ({ policy, ... }: { den.hosts.${x}.a.instantiate = throw "builder"; })); expected = "a b"; };
  # a placed host that excludes an aspect where no policy stands at any host keeps the rest: nobody answers what its place asks, so there is none to take over
  placed-excludes-kind = { expr = two (excluding ({ den, ... }: { den.schema.host.excludes = [ den.aspects.n ]; })); expected = { a = [ "a" ]; b = [ "b" ]; }; };
  placed-excludes-own = { expr = two (excluding ({ den, ... }: { den.aspects.a.excludes = [ den.aspects.n ]; })); expected = { a = [ "a" ]; b = [ "n" "b" ]; }; };
  placed-excludes-record = { expr = two (excluding ({ den, ... }: { den.hosts.${x}.a.excludes = [ den.aspects.n ]; })); expected = { a = [ "a" ]; b = [ "n" "b" ]; }; };
  # What a policy hands over with one placed entity may exclude: that is gone there, and every other host keeps it, and says that it has it. `handing`: the
  # records of the two hosts, `at-home`: that of a home which stands alone
  handed-excludes = { expr = handing (a: { excludes = [ a.den.aspects.n ]; }) (_: { }) (_: { }); expected = { a = "o"; b = "has n o"; }; };
  handed-excludes-default = { expr = handing (a: { excludes = [ a.den.aspects.n ]; }) (_: { }) (a: { den.schema.host.includes = a.lib.mkForce [ a.den.policies.any (asks a) ]; den.default.includes = [ a.den.aspects.n a.den.aspects.o ]; }); expected = { a = "o"; b = "has n o"; }; };
  handed-excludes-role = { expr = handing (a: { excludes = [ a.den.aspects.n ]; }) (_: { }) (a: { den.aspects.n = a.lib.mkForce (a.say "n" // { includes = [ (a.say "in") a.den.policies.pg ]; }); den.policies.pg = { host, ... }: [ (a.policy.include (a.say "pg")) ]; }); expected = { a = "o"; b = "has in n o pg"; }; };
  # what both records exclude stays gone, and another thing beside it does not go along; one that the registry excludes and the policy hands over whole comes back
  handed-excludes-each = { expr = handing (a: { excludes = [ a.den.aspects.n ]; }) (a: { excludes = [ a.den.aspects.o ]; }) (_: { }); expected = { a = "o"; b = "has n"; }; };
  handed-excludes-none = { expr = handing (a: { excludes = [ ]; }) (_: { }) (a: { den.hosts.${x}.a.excludes = [ a.den.aspects.n ]; }); expected = { a = "has n o"; b = "has n o"; }; };
  # the same of one call of an aspect, and of a part under `settings`, which stand behind no condition
  handed-excludes-none-call = { expr = handing (a: { excludes = [ ]; }) (_: { }) (a: { den.aspects.mk = { name }: a.say "k-${name}"; den.hosts.${x}.a.excludes = [ (a.den.aspects.mk { name = "x"; }) ]; den.schema.host.includes = [ (a.den.aspects.mk { name = "x"; }) ]; }); expected = { a = "has k-x n o"; b = "has k-x n o"; }; };
  handed-excludes-none-settings = { expr = handing (a: { excludes = [ ]; }) (_: { }) (a: { den.aspects.w.settings = a.say "set"; den.hosts.${x}.a.excludes = [ a.den.aspects.w.settings ]; den.schema.host.includes = [ a.den.aspects.w.settings ]; }); expected = { a = "has n o set"; b = "has n o set"; }; };
  # an aspect that is excluded elsewhere already, by what every graph knows
  handed-excludes-known = { expr = handing (a: { excludes = [ a.den.aspects.n ]; }) (_: { }) (a: { den.schema.home.excludes = [ a.den.aspects.n ]; }); expected = { a = "o"; b = "has n o"; }; };
  # the scope a host is placed in may say it as well, of a function too
  handed-excludes-scope = { expr = handing (_: { }) (_: { }) in-scopes; expected = { a = "o"; b = "has n o"; }; };
  handed-excludes-function = { expr = handing (_: { }) (_: { }) (a: { imports = [ (in-scopes a) ]; den.schema.home.excludes = [ a.den.aspects.n ]; den.aspects.n = a.lib.mkForce ({ host, ... }: a.say "n-${host.name}"); }); expected = { a = "o"; b = "has n-b o"; }; };
  handed-excludes-home = { expr = sortedTwo (runIn false false (a: { imports = [ (lists a) ]; den.homes.${x}.h = { }; den.policies.at-home = _: let home = a.den.homes.${x}.h // { excludes = [ a.den.aspects.n ]; }; in [ (a.policy.resolve.to "home" { inherit home; }) (a.policy.instantiate home) ]; den.schema.flake-system = { includes = [ a.den.policies.at-home ]; excludes = [ a.den.policies.system-to-hm-outputs ]; }; })); expected = { a = "has n o"; b = "has n o"; }; };
  # one placed host cannot be read, and says so itself: the names and the other host do not wait for it. Den refuses all
  one-placed-fails = { expr = let c = (run (a: { den.policies.no = { host, ... }: if host.name == "b" then throw "b" else [ ]; den.default.includes = [ ({ host, user, ... }: if host.name == "b" then throw "b" else [ ]) a.den.policies.no ]; })); in { names = names c; a = marks c "a"; b = (builtins.tryEval (builtins.deepSeq (marks c "b") true)).success; }; expected = { names = "a b"; a = [ "u" ]; b = false; }; den = "refused"; };
  one-placed-includes-nothing = { expr = let c = (run (a: { den.default.includes = [ ({ host, ... }: [ (a.policy.include (if host.name == "a" then throw "a" else a.say "i")) ]) ]; })); in { names = names c; b = marks c "b"; }; expected = { names = "a b"; b = [ "u" "i" "i" ]; }; den = "refused"; };
  # and whoever reads it stops with it: a host that hears what all send, and one that collects over the users. One that asks for no attribute does not
  broken-is-read = { expr = let
      read = way: asks: (builtins.tryEval (builtins.deepSeq (marks (run (a: { imports = [ (way a) ]; den.quirks.q.description = "d"; den.policies.s = { host, ... }: [ (a.policy.pipe.from "q" [ (a.policy.pipe.broadcast ({ host, ... }: true)) ]) ];
        den.schema.host.includes = [ a.den.policies.s ({ host, ... }: { q = [ "h-${host.name}" ]; }) (if asks then { nixos = { q, ... }: { marks = q; }; } else { }) ]; })) "a") true)).success;
      at-b = says: a: { den.policies.no = { host, ... }: says a; den.aspects.b.includes = [ a.den.policies.no ]; };
      no = at-b (a: [ (a.policy.exclude (throw "E")) ]); name = at-b (a: [ (a.policy.resolve.to "user" { user = { name = throw "N"; aspect = { }; }; }) ]);
    in { well = read (_: { }) true; exclude = read no true; name = read name true; unasked = read no false; }; expected = { well = true; exclude = false; name = false; unasked = true; }; };
  # what is no aspect is refused in its words, and not by a recursion, where it is asked while a list is read
  asked-for-a-string = { expr = (builtins.tryEval (builtins.deepSeq (marks (runIn false true (a: { den.schema.host.includes = [ ({ host, ... }: a.lib.optional (host.hasAspect "nope") (a.policy.include (a.say "x"))) ]; })) "a") true)).success; expected = false; };
  # and every other question is handed on with it
  asked-for-all = { expr = marks (runIn false false (a: { den.aspects.n = a.say "n"; den.aspects.a.includes = [ a.den.aspects.n ]; den.schema.host.includes = [ ({ host, ... }: a.say (toString (map (q: if host.hasAspect ? ${q} then builtins.seq host.hasAspect.${q} "y" else "no") [ "forClass" "forAnyClass" "aspects" "allAspects" "aspectsForClass" ]))) ]; })) "a"; expected = [ "n" "y y y y y" ]; };
  # one host built: what the other says for itself stays unread
  one-other = { expr = marks (run ({ ... }: { den.aspects.b.nixos = _: throw "b"; den.aspects.a.nixos.marks = [ "a" ]; })) "a"; expected = [ "u" "a" ]; };
  # where nobody places hosts, one that cannot be read, or that opens a scope without a name, stops no other
  one-other-list = { expr = marks (runIn false true ({ ... }: { den.aspects.b.includes = [ ({ host, ... }: throw "b") ]; })) "a"; expected = [ "u" ]; };
  one-other-scope = { expr = marks (runIn false false ({ policy, den, say, ... }: { den.schema.job.includes = [ (say "j") ]; den.policies.j = { host, ... }: [ (policy.resolve.to "job" { job.name = if host.name == "b" then throw "b" else "j"; }) ]; den.schema.host.includes = [ den.policies.j ]; })) "a"; expected = [ "j" ]; };
  one-other-user = { expr = marks (run ({ policy, ... }: { den.hosts.${x}.b.users.v = { }; den.aspects.v.nixos = _: throw "b"; den.aspects.a.nixos.marks = [ "a" ]; })) "a"; expected = [ "u" "a" ]; };
  one-other-included = { expr = marks (run ({ policy, ... }: { den.schema.host.includes = [ ({ host, ... }: [ (policy.include { nixos = if host.name == "b" then throw "b" else { marks = [ "i" ]; }; }) ]) ]; })) "a"; expected = [ "u" "i" ]; };
  one-other-attribute = { expr = marks (run ({ ... }: { den.quirks.q.description = "d"; den.aspects.a.q = [ "qa" ]; den.aspects.b.q = throw "b"; den.aspects.a.nixos = { q, ... }: { marks = q; }; })) "a"; expected = [ "u" "qa" ]; };
  one-other-receiver = { expr = marks (run ({ policy, ... }: { den.schema.host.includes = [ ({ host, ... }: [ (policy.provide ({ class = "nixos"; module.marks = [ "p" ]; } // (if host.name == "b" then { receiver = "nobody"; } else { }))) ]) ]; })) "a"; expected = [ "u" "p" ]; };
}
