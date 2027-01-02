# What is written under `settings` stands outside the tree: nobody opens what nobody reads, and an aspect there is one as any other. The host igloo
# has the users tux and amy. Wrong programs first.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; };
  with' = f: _: { mod = [ { den.hosts.x86_64-linux.igloo.users.amy.classes = [ "homeManager" ]; den.aspects.n = m "n"; den.policies = { }; } (s@{ den, config, ... }: f { inherit config; A = den.aspects; q = den.policies; p = den.lib.policy; }) ];
    ask = { cfg, host, ... }: let t = v: let r = builtins.tryEval v; in if r.success then r.value else "refused"; in { h = t host; names = t (toString (builtins.attrNames cfg.flake.nixosConfigurations)); }; };
  # `settings` of the aspect w, and what the host lists and excludes
  one = settings: list: cut: with' (a: { den.aspects.w = { inherit settings; }; den.aspects.igloo = { includes = lib.toList (list a.A); excludes = lib.toList (cut a.A); }; });
  listed = settings: one settings (A: A.w.settings) (_: [ ]);
  unread = settings: one settings (A: A.n) (_: [ ]);
  has = settings: asked: with' ({ A, ... }: { den.aspects.w = { inherit settings; }; den.aspects.igloo.includes = [ A.w.settings { nixos = { host, ... }: { marks = [ (if host.hasAspect (asked A) then "has" else "not") ]; }; } ]; });
in
{
  # a misspelt class or argument, a wrong name, a path somebody wrote, what is no aspect
  wrong-class = listed { nixoss.marks = [ "x" ]; };
  wrong-argument = listed ({ hots, ... }: m "x");
  wrong-call = one ({ name }: m name) (A: A.w.settings { nme = "x"; }) (_: [ ]);
  wrong-name = listed (m "r" // { name = 3; });
  wrong-chain = listed (m "r" // { meta.aspect-chain = [ "z" ]; });
  wrong-value = listed 3;
  wrong-two = with' ({ A, ... }: { imports = [ { den.aspects.w.settings = m "r"; } { den.aspects.w.settings = 3; } ]; den.aspects.igloo.includes = [ A.w.settings ]; });
  wrong-include = listed (m "r" // { includes = [ "nobody" ]; });
  # what nobody reads
  unread-value = unread { k = throw "READ"; };
  unread-deep = unread { k.l.m = throw "READ"; };
  unread-whole = unread (throw "READ");
  unread-option = unread { k = lib.mkOption { type = lib.types.int; }; j = throw "READ"; };
  unread-finished = with' ({ A, config, ... }: { den.aspects.w.settings.n = builtins.length config.flake.nixosConfigurations.igloo.config.marks; den.aspects.igloo.includes = [ A.n ]; });
  unread-beside = one { b = m "sb"; k = throw "READ"; } (A: A.w.settings.b) (_: [ ]);
  unread-in-it = listed (m "r" // { k = throw "READ"; });
  unread-cut = one { b = m "sb"; k = throw "READ"; } (A: [ A.n A.w.settings.b ]) (A: A.w);
  # a set there that says nothing itself is the place its aspects stand at
  place-cut = one { a = m "sa"; } (A: [ A.n A.w.settings.a ]) (A: A.w.settings);
  place-cut-beside = one { a = m "sa"; k = throw "READ"; } (A: [ A.n A.w.settings.a ]) (A: A.w.settings);
  place-has = has { a = m "sa"; } (A: A.w.settings);
  has = has (m "r") (A: A.w.settings);
  has-not = has (m "r") (A: A.w);
  # assigned to another aspect, given by all that the aspect has, changed beside itself
  alias = with' ({ A, ... }: { den.aspects.w.settings = m "r"; den.aspects.z = A.w.settings; den.aspects.igloo.includes = [ A.z ]; });
  alias-cut = with' ({ A, ... }: { den.aspects.w.settings = m "r"; den.aspects.z = A.w.settings; den.aspects.igloo = { includes = [ A.n A.z ]; excludes = [ A.w ]; }; });
  bundle = with' ({ A, ... }: { den.aspects.w = { settings = m "r"; o = m "o"; }; den.aspects.igloo.includes = [ A.w._ ]; });
  copy-beside = one (m "r") (A: [ A.w.settings (A.w.settings // m "ed") ]) (_: [ ]);
  # a function, several, one beside a set; what two roles list, and what each user brings, with what it includes
  function = one ({ host, ... }: m "r-${host.name}") (A: [ A.n A.w.settings ]) (_: [ ]);
  function-cut = one ({ host, ... }: m "r-${host.name}") (A: [ A.n A.w.settings ]) (A: A.w);
  function-beside = with' ({ A, ... }: { imports = [ { den.aspects.w.settings = { host, ... }: m "r1"; } { den.aspects.w.settings = m "r2"; } ]; den.aspects.igloo.includes = [ A.w.settings ]; });
  function-roles = with' ({ A, ... }: { den.aspects.w.settings = { host, ... }: m "r"; den.aspects.r1.includes = [ A.w.settings ]; den.aspects.r2.includes = [ A.w.settings ]; den.aspects.igloo.includes = [ A.r1 A.r2 ]; });
  users = with' ({ A, q, p, ... }: { den.aspects.w.settings = m "r" // { includes = [ A.n ]; }; den.policies.pu = { user, ... }: [ (p.include A.w.settings) ]; den.schema.user.includes = [ q.pu ]; });
  attribute = with' ({ A, ... }: { den.attributes.q.description = "q"; den.aspects.w.settings.q = [ "v" ]; den.aspects.igloo = { includes = [ A.w.settings ]; nixos = { q, ... }: { marks = map (v: "q-${v}") q; }; }; });
  # an aspect there that holds a policy: an exclude of what it stands in takes the policy too
  policy-cut = with' ({ A, q, p, ... }: { den.policies.gk = { host, ... }: [ (p.resolve { k = "v"; }) ]; den.policies.wk = { k, ... }: [ (p.include (m "wk")) ]; den.policies.no = { host, ... }: [ (p.exclude A.w) ]; den.aspects.w.settings = m "r" // { includes = [ q.gk ]; }; den.aspects.igloo.includes = [ A.n q.no q.wk A.w.settings ]; });
}
