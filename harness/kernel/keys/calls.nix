# What the call of a declared aspect gives is known by that aspect and its own name: an exclude takes it, and an exclude of the aspect takes every call.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; };
  own = { den.aspects.igloo.nixos.marks = [ "own" ]; };
  x = body: _: { mod = lib.toList body ++ [ own ]; };
  ie = f: g: ({ den, ... }: { den.aspects.igloo = { includes = lib.toList (f den.aspects); excludes = lib.toList (g den.aspects); }; });
  mk = { den.aspects.a.provides.make = { name }: m name // { inherit name; }; };
  root = { den.aspects.make = { name }: m name // { inherit name; }; };
  anon = { den.aspects.make = { n }: m n; };
  lety = { n }: m n // { name = "let-${n}"; };
  # as a policy brings and takes it
  brings = f: g: _: { mod = [ own mk { den.aspects.st = m "st"; } ({ den, ... }: { den.policies.pi = { host, ... }: map den.lib.policy.include (f den); den.policies.px = { host, ... }: map den.lib.policy.exclude (g den); den.schema.host.includes = [ den.policies.pi den.policies.px ]; }) ]; };
  c = den: den.aspects.a.provides.make;
  # whether the host has it
  q = f: ({ den, ... }: { den.schema.host.includes = [ { nixos = { host, ... }: { marks = map (r: if host.hasAspect r then "has" else "not") (f den); }; } ]; });
  asks = f: g: _: { mod = [ mk (q g) ({ den, ... }: { den.aspects.igloo.includes = f den; }) ]; };
  # without a name nothing tells two calls apart
  refuses = f: _: { mod = [ own anon ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.make { n = "x"; }) ]; }) f ]; ask = { host, ... }: { r = if (builtins.tryEval host).success then "served" else "refused"; }; };
in {
  prov-two = x [ mk (ie (A: [ (A.a.provides.make { name = "x"; }) (A.a.provides.make { name = "y"; }) ]) (A: A.a.provides.make { name = "x"; })) ];
  prov-nested = x [ mk ({ den, ... }: { den.aspects.b.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) (ie (A: A.b) (A: A.a.provides.make { name = "x"; })) ];
  prov-maker = x [ mk (ie (A: A.a.provides.make { name = "x"; }) (A: A.a.provides.make)) ];
  prov-parent = x [ mk (ie (A: A.a.provides.make { name = "x"; }) (A: A.a)) ];
  root-call = x [ root (ie (A: A.make { name = "x"; }) (A: A.make { name = "x"; })) ];
  root-maker = x [ root (ie (A: A.make { name = "x"; }) (A: A.make)) ];
  nested-named = x [ { den.aspects.a.make = { n }: m n // { name = "k-${n}"; }; } (ie (A: [ (A.a.make { n = "x"; }) (A.a.make { n = "y"; }) ]) (A: A.a.make { n = "x"; })) ];
  same-name = x [ mk { den.aspects.x = m "decl"; } (ie (A: [ A.x (A.a.provides.make { name = "x"; }) ]) (A: A.a.provides.make { name = "x"; })) ];
  by-user = x [ mk ({ den, ... }: { den.aspects.tux.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; den.aspects.igloo.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  by-policy = x [ mk ({ den, ... }: { den.policies.px = { host, ... }: [ (den.lib.policy.exclude (den.aspects.a.provides.make { name = "x"; })) ]; den.schema.host.includes = [ den.policies.px ]; den.aspects.igloo.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  curried = x [ { den.aspects.a.provides.make = s: m s // { name = s; }; } (ie (A: [ (A.a.provides.make "x") (A.a.provides.make "y") ]) (A: A.a.provides.make "x")) ];
  includes-result = x [ { den.aspects.a.provides.make = { name }: { inherit name; includes = [ (m "in-${name}") ]; }; } (ie (A: A.a.provides.make { name = "x"; }) (A: A.a.provides.make { name = "x"; })) ];
  renamed = x [ mk (ie (A: (A.a.provides.make { name = "x"; }) // { name = "z"; }) (A: A.a.provides.make { name = "x"; })) ];
  renamed-both = x [ mk (ie (A: (A.a.provides.make { name = "x"; }) // { name = "z"; }) (A: (A.a.provides.make { name = "x"; }) // { name = "z"; })) ];
  battery = x [ ({ den, ... }: { den.batteries.mm = { name }: m name // { inherit name; }; den.aspects.igloo.includes = [ (den.batteries.mm { name = "x"; }) (den.batteries.mm { name = "y"; }) ]; den.aspects.igloo.excludes = [ (den.batteries.mm { name = "x"; }) ]; }) ];
  ful = x [ { den.ful.ns.make = { name }: m name // { inherit name; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.ful.ns.make { name = "x"; }) ]; den.aspects.igloo.excludes = [ (den.ful.ns.make { name = "x"; }) ]; }) ];
  policy-maker = x [ mk ({ den, ... }: { den.policies.px = { host, ... }: [ (den.lib.policy.exclude den.aspects.a.provides.make) ]; den.schema.host.includes = [ den.policies.px ]; den.aspects.igloo.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  policy-pair = x [ mk ({ den, ... }: { den.policies.pi = { host, ... }: [ (den.lib.policy.include (den.aspects.a.provides.make { name = "x"; })) (den.lib.policy.include (den.aspects.a.provides.make { name = "y"; })) ]; den.policies.px = { host, ... }: [ (den.lib.policy.exclude (den.aspects.a.provides.make { name = "x"; })) ]; den.schema.host.includes = [ den.policies.pi den.policies.px ]; }) ];
  policy-pair-maker = x [ mk ({ den, ... }: { den.policies.pi = { host, ... }: [ (den.lib.policy.include (den.aspects.a.provides.make { name = "x"; })) ]; den.policies.px = { host, ... }: [ (den.lib.policy.exclude den.aspects.a.provides.make) ]; den.schema.host.includes = [ den.policies.pi den.policies.px ]; }) ];
  in-fn = x [ mk ({ den, ... }: { den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ]; den.aspects.igloo.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  in-aspect = x [ mk ({ den, ... }: { den.aspects.r.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; den.aspects.r.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; den.aspects.igloo.includes = [ den.aspects.r (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  default-ex = x [ mk ({ den, ... }: { den.default.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; den.aspects.igloo.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  when = x [ mk ({ den, ... }: { den.aspects.igloo.includes = [ (den.lib.policy.when ({ host, ... }: true) (den.aspects.a.provides.make { name = "x"; })) ]; den.aspects.igloo.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  throwing-name = x [ { den.aspects.a.make = { name }: m name // { name = throw "unread"; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.aspects.a.make { name = "x"; }) ]; }) ];
  parent = x [ mk (ie (A: A.a.provides.make { name = "x"; }) (A: A.a)) ];
  ful-two = x [ { den.ful.ns.make = { name }: m name // { inherit name; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.ful.ns.make { name = "x"; }) (den.ful.ns.make { name = "y"; }) ]; den.aspects.igloo.excludes = [ (den.ful.ns.make { name = "x"; }) ]; }) ];
  ful-maker = x [ { den.ful.ns.make = { name }: m name // { inherit name; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.ful.ns.make { name = "x"; }) ]; den.aspects.igloo.excludes = [ den.ful.ns.make ]; }) ];
  ful-nested = x [ { den.ful.ns.a.make = { name }: m name // { inherit name; }; } ({ den, ... }: { den.aspects.igloo.includes = [ (den.ful.ns.a.make { name = "x"; }) ]; den.aspects.igloo.excludes = [ (den.ful.ns.a.make { name = "x"; }) ]; }) ];
  kind = x [ mk ({ den, ... }: { den.schema.host.includes = [ (den.aspects.a.provides.make { name = "x"; }) ]; den.aspects.igloo.excludes = [ (den.aspects.a.provides.make { name = "x"; }) ]; }) ];
  policy-two = brings (den: [ (c den { name = "x"; }) (c den { name = "y"; }) ]) (den: [ (c den { name = "x"; }) ]);
  policy-two-maker = brings (den: [ (c den { name = "x"; }) (c den { name = "y"; }) ]) (den: [ (c den) ]);
  policy-stat = brings (den: [ den.aspects.st (c den { name = "x"; }) ]) (den: [ den.aspects.st ]);
  has-named = asks (den: [ (den.aspects.a.provides.make { name = "x"; }) ]) (den: [ (den.aspects.a.provides.make { name = "x"; }) ]);
  has-other = asks (den: [ (den.aspects.a.provides.make { name = "x"; }) ]) (den: [ (den.aspects.a.provides.make { name = "y"; }) ]);
  has-maker = asks (den: [ (den.aspects.a.provides.make { name = "x"; }) ]) (den: [ den.aspects.a.provides.make ]);
  has-battery = asks (den: [ (den.batteries.unfree [ "a" ]) ]) (den: [ (den.batteries.unfree [ "a" ]) ]);
  has-battery-other = asks (den: [ (den.batteries.unfree [ "a" ]) ]) (den: [ (den.batteries.unfree [ "b" ]) ]);
  has-battery-maker = asks (den: [ (den.batteries.unfree [ "a" ]) ]) (den: [ den.batteries.unfree ]);
  has-battery-policy = _: { mod = [ (q (den: [ (den.batteries.unfree [ "a" ]) ])) ({ den, ... }: { den.policies.pp = { host, ... }: [ (den.lib.policy.include (den.batteries.unfree [ "a" ])) ]; den.aspects.igloo.includes = [ den.policies.pp ]; }) ]; };
  unnamed-excluded = refuses ({ den, ... }: { den.aspects.igloo.excludes = [ (den.aspects.make { n = "x"; }) ]; });
  unnamed-asked = refuses (q (den: [ (den.aspects.make { n = "x"; }) ]));
  unnamed-beside = refuses { };
}
