# A host takes what its users write for it by a battery it lists, and not otherwise (Den #694 has ended). The host igloo has the users tux and amy.
# Wrong programs first.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; };
  # `f`: the batteries U (`user-aspects`) and M (`mutual-provider`), and a policy that excludes, or brings, what it is given
  with' = f: _: {
    accepting = false;
    mod = [ (s@{ den, ... }: let p = den.lib.policy; in { imports = [ (f { inherit den p; A = den.aspects; q = den.policies; U = den.batteries.user-aspects; M = den.batteries.mutual-provider;
        ex = x: p.mkPolicy "ex" ({ host, ... }: [ (p.exclude x) ]); br = x: p.mkPolicy "br" ({ host, ... }: [ (p.include x) ]); }) ];
      den.hosts.x86_64-linux.igloo.users.amy.classes = [ "homeManager" ]; den.aspects.amy = m "amy"; den.aspects.tux = m "own" // { provides.to-hosts = m "prov"; }; }) ];
    ask = { host, tux, ... }: let t = v: let r = builtins.tryEval v; in if r.success then r.value else "refused"; in { h = t host; t = t tux; };
  };
  listed = list: with' (a: { den.aspects.igloo.includes = list a; });
  kind = list: with' (a: { den.schema.host.includes = list a; });
  flag = value: with' (_: { den.migrations.user-host-content.acknowledged = value; });
in
{
  # the setting of the migration, either way, and the one Den's own tests had
  wrong-acknowledged = flag true;
  wrong-acknowledged-not = flag false;
  wrong-internal = with' (_: { den.internal.transitionDefaults = true; });
  # a policy cannot bring what is settled before it speaks; where the host lists it as well nothing is missing
  wrong-brought = listed ({ U, br, ... }: [ (br U) ]);
  wrong-brought-provider = listed ({ M, br, ... }: [ (br M) ]);
  wrong-brought-call = listed ({ U, br, ... }: [ (br (U { users = [ "amy" ]; })) ]);
  wrong-brought-in-a-role = with' ({ A, U, br, ... }: { den.aspects.rl.includes = [ U ]; den.aspects.igloo.includes = [ (br A.rl) ]; });
  brought-and-listed = listed ({ U, br, ... }: [ U (br U) ]);
  denied = with' ({ U, ... }: { den.schema.host = { admits.default = "deny"; includes = [ U ]; }; });
  nothing = with' (_: { });
  deny-alone = with' (_: { den.schema.host.admits.default = "deny"; });
  provider = kind ({ M, ... }: [ M ]);
  users = kind ({ U, ... }: [ U ]);
  default = with' ({ U, ... }: { den.default.includes = [ U ]; });
  one-user = kind ({ U, ... }: [ (U { users = [ "amy" ]; }) ]);
  # where a function or an aspect of the host lists it
  in-a-function = listed ({ U, ... }: [ ({ host, ... }: { includes = [ U ]; }) ]);
  in-a-role = with' ({ A, U, ... }: { den.aspects.rl.includes = [ U ]; den.aspects.igloo.includes = [ A.rl ]; });
  # an exclude stops it, whoever says it
  cut = with' ({ U, ... }: { den.aspects.igloo = { includes = [ U ]; excludes = [ U ]; }; });
  cut-policy = listed ({ U, ex, ... }: [ U (ex U) ]);
  cut-policy-kind = with' ({ U, ex, ... }: { den.aspects.igloo.includes = [ U ]; den.schema.host.includes = [ (ex U) ]; });
  cut-policy-provider = listed ({ M, ex, ... }: [ M (ex M) ]);
  cut-policy-provider-kind = with' ({ M, ex, ... }: { den.aspects.igloo.includes = [ M ]; den.schema.host.includes = [ (ex M) ]; });
  cut-policy-one = listed ({ U, M, ex, ... }: [ U M (ex U) ]);
  cut-policy-role = with' ({ A, U, ex, ... }: { den.aspects.rl.includes = [ U ]; den.aspects.igloo.includes = [ A.rl (ex A.rl) ]; });
  cut-policy-call = listed ({ U, ex, ... }: [ (U { users = [ "amy" ]; }) (U { users = [ "tux" ]; }) (ex (U { users = [ "amy" ]; })) ]);
  cut-policy-beside = with' ({ A, U, ex, ... }: { den.aspects.rl.includes = [ U (ex U) ]; den.aspects.igloo.includes = [ A.rl U ]; });
  cut-policy-brings = with' ({ U, ex, p, q, ... }: { den.aspects.igloo.includes = [ U (ex U) ]; den.policies.pu = { user, ... }: [ (p.include (m "pu")) ]; den.schema.user.includes = [ q.pu ]; });
  # an exclude of the user's meets a function that a function of his gave
  cut-user-function = with' ({ A, U, p, q, ... }: { den.schema.host.includes = [ U ]; den.aspects.n = m "n"; den.policies.no = { user, ... }: [ (p.exclude A.n) ]; den.schema.user.includes = [ q.no A.n ({ user, ... }: { nixos.marks = [ "a" ]; includes = [ ({ ... }: [ (m "b") ]) ({ k2, ... }: [ [ (m "c") ] null ]) ]; }) ]; });
  # On purpose: an aspect of `den.default` that takes the host stands there once, so a value that two definitions cannot join is served; Den hands it over
  # again for each user and refuses it as defined several times
  default-once = with' ({ U, ... }: { den.schema.host.includes = [ U ]; den.default.includes = [ ({ host, ... }: { nixos = { ... }: { only = x: x; }; }) ];
    den.aspects.igloo.nixos = { config, ... }: { options.only = lib.mkOption { type = lib.types.raw; }; config.marks = [ (if builtins.isFunction config.only then "only" else "no") ]; }; });
}
