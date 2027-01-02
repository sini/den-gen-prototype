# Who an aspect is, is where it is declared, and for what a call gave what it was called with. The host igloo has the users tux and amy.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; };
  tree = {
    den.hosts.x86_64-linux.igloo.users.amy.classes = [ "homeManager" ];
    den.aspects.n = m "n";
    den.aspects.w = { settings = m "set"; part = m "part"; provides.settings = m "pset"; deep.settings = m "dset"; };
    den.aspects.mk = { name }: m "k-${name}";
    den.aspects.a.provides.make = { name }: m "p-${name}";
    den.aspects.one = { v }: m "o-${v}" // { name = "one"; };
    den.aspects.fa = { f }: m (f "x");
    den.aspects.ko = { name, other ? null }: m "ko-${name}";
    den.aspects.gen = { name }: { nixos.marks = [ "g-${name}" ]; includes = [ { nixos.marks = [ "in-${name}" ]; } ({ host, ... }: m "f-${name}-${host.name}") ]; };
    den.policies.g = { host, ... }: [ ];
    den.aspects.ucl = { name }: { nixos.marks = [ "uc-${name}" ]; darwin.marks = abort "READ"; };
  };
  # { mod; ask; } of a module that is given the aspects and the policies; `r`: whether the host is served
  with' = f: _: { mod = [ tree ({ den, ... }: f { A = den.aspects; q = den.policies; p = den.lib.policy; }) ]; ask = { host, ... }: let r = builtins.tryEval host; in { h = if r.success then r.value else "refused"; }; };
  # a second host, and both answers
  other = { den.hosts.x86_64-linux.beside.users.cat = { }; den.aspects.beside = m "b"; };
  asksOther = { host, cfg, ... }: let try' = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused"; in { h = try' host; b = try' (lib.concatStringsSep " " cfg.flake.nixosConfigurations.beside.config.marks); };
  takes = list: cut: with' (a: { den.aspects.igloo = { includes = lib.toList (list a.A); excludes = lib.toList (cut a.A); }; });
  two = f: with' ({ A, ... }: { den.aspects.r1.includes = [ (f A) ]; den.aspects.r2.includes = [ (f A) ]; den.aspects.igloo.includes = [ A.r1 A.r2 ]; });
  has = list: asked: with' ({ A, ... }: { den.aspects.igloo.includes = lib.toList (list A); den.schema.host.includes = [ { nixos = { host, ... }: { marks = [ (if host.hasAspect (asked A) then "has" else "not") ]; }; } ]; });
  ring = more: list: cut: with' ({ A, q, p, ... }: { imports = [ (more q) ]; den.policies.gk = { host, ... }: [ (p.resolve { k = "v"; }) ]; den.policies.no = { k, ... }: [ (p.exclude (cut A)) ]; den.aspects.igloo.includes = [ q.no (list A) ]; });
  x = A: A.mk { name = "x"; };
  # a policy of each user's that includes a part for the host and excludes `own`; the host excludes `cut`
  aside = cut: own: with' ({ A, q, p, ... }: { den.policies.pl = { host, user, ... }: [ (p.include.at host A.w.part) ] ++ map p.exclude (own A); den.default.includes = [ q.pl ]; den.aspects.igloo = { nixos.marks = [ "i" ]; excludes = cut A; }; });
  # two calls of one aspect in two roles, and what the host excludes
  src = builtins.toFile "src" "s"; src' = builtins.toFile "other" "o"; text = builtins.unsafeDiscardStringContext;
  leaf = v: if builtins.isList v then lib.last v else if builtins.isAttrs v then v.x.y else v;
  withPath = f: g: { mod = (with' f g).mod ++ [ { den.aspects.cx = { v }: m (leaf v); } ]; ask = { out, ... }: {
      h = lib.concatStringsSep " " (builtins.sort builtins.lessThan (map (x: lib.last (lib.splitString "-" (text x))) out.marks)); s = if builtins.all (x: builtins.any (y: x == y && builtins.hasContext y) out.marks) out.marks then "stands" else "text"; }; };
  paths = a: b: cut: withPath ({ A, ... }: { den.aspects.r1.includes = [ (A.cx { v = a; }) ]; den.aspects.r2.includes = [ (A.cx { v = b; }) ]; den.aspects.igloo = { includes = [ A.r1 A.r2 ]; excludes = cut A; }; });
  pathsOf = cx: a: b: f: let c = paths a b (_: [ ]) f; in c // { mod = c.mod ++ [ ({ lib, ... }: { den.aspects.cx = lib.mkForce cx; }) ]; };
  brought = list: withPath ({ A, q, p, ... }: { den.policies.p1 = { host, ... }: [ (p.include (A.cx { v = text (src + "/a"); })) ]; den.policies.p2 = { host, ... }: [ (p.include (A.cx { v = src + "/a"; })) ]; den.aspects.igloo.includes = list q; });

in
rec {
  # an exclude takes what is nested in what it names, whatever that is called
  settings-above = takes (A: A.w.settings) (A: A.w);
  settings-itself = takes (A: [ A.w.settings A.w.part ]) (A: A.w.settings);
  settings-provided = takes (A: A.w.provides.settings) (A: A.w);
  settings-deep = takes (A: A.w.deep.settings) (A: A.w.deep);
  settings-kind = with' ({ A, ... }: { den.aspects.igloo.includes = [ A.w.settings ]; den.schema.host.excludes = [ A.w ]; });
  settings-policy = with' ({ A, q, p, ... }: { den.aspects.igloo.includes = [ q.no A.w.settings ]; den.policies.no = { host, ... }: [ (p.exclude A.w) ]; });
  settings-role = with' ({ A, ... }: { den.aspects.rl = { includes = [ A.w.settings A.n ]; excludes = [ A.w ]; }; den.aspects.igloo.includes = [ A.rl ]; });
  # what both users bring is there once
  settings-users = with' ({ A, q, p, ... }: { den.policies.p0 = { user, ... }: [ (p.include A.w.settings) (p.include A.w.part) ]; den.schema.user.includes = [ q.p0 ]; });
  # a changed copy is what it copies; with a name of its own it is that one beside it
  copy-above = takes (A: A.w.part // m "ed") (A: A.w);
  copy-itself = takes (A: A.w.part // m "ed") (A: A.w.part);
  copy-includes = takes (A: A.w.part // { includes = [ A.n ]; }) (A: A.w);
  copy-has = has (A: A.w.part // m "ed") (A: A.w.part);
  copy-named-above = takes (A: A.w.part // { name = "bb"; }) (A: A.w);
  copy-named-itself = takes (A: A.w.part // { name = "bb"; }) (A: A.w.part);
  # a call is its aspect and what it was called with
  call-maker = takes x (A: A.mk);
  call-equal = takes (A: [ (x A) (A.mk { name = "y"; }) ]) x;
  call-one-name = takes (A: [ (A.one { v = "1"; }) (A.one { v = "2"; }) ]) (A: A.one { v = "1"; });
  call-has = has x (A: A.mk);
  call-has-provided = has (A: A.a.provides.make { name = "x"; }) (A: A.a.provides.make);
  call-has-equal = has x x;
  call-has-other = has x (A: A.mk { name = "y"; });
  call-kind-function = with' ({ A, ... }: { den.schema.host.excludes = [ A.mk ]; den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ (x A) ]; }) ]; });
  # where a user brings it, whom the host excludes it for as well
  call-user-policy = with' ({ A, q, p, ... }: { den.policies.p0 = { user, ... }: [ (p.include (x A)) ]; den.schema.user.includes = [ q.p0 ]; den.aspects.igloo.excludes = [ A.mk ]; });
  copy-user-policy = with' ({ A, q, p, ... }: { den.policies.p0 = { user, ... }: [ (p.include (A.w.part // m "ed")) ]; den.schema.user.includes = [ q.p0 ]; den.aspects.igloo.excludes = [ A.w ]; });
  # A policy that brings itself, beside another that gives a name at the same user: what it brings is there, or the host stops by name. The content
  # alone is served
  brings-itself = with' ({ A, q, p, ... }: { den.policies.p0 = { user, ... }: [ (p.include A.n) (p.include q.p0) ]; den.policies.zz = { user, ... }: [ (p.resolve { zz = "z"; }) ]; den.schema.user.includes = [ q.zz ]; den.aspects.igloo = { includes = [ q.p0 ]; excludes = [ A.w ]; }; });
  brings-content = with' ({ A, q, p, ... }: { den.policies.p0 = { user, ... }: [ (p.include A.n) ]; den.policies.zz = { user, ... }: [ (p.resolve { zz = "z"; }) ]; den.schema.user.includes = [ q.zz ]; den.aspects.igloo = { includes = [ q.p0 ]; excludes = [ A.w ]; }; });
  # Two are one only where all that stands in them was given the same: a scope that a policy opened, a user, a name that a policy gives
  given-jobs = with' ({ A, q, p, ... }: { den.schema.job.isEntity = true; den.aspects.ca = { v }: { includes = [ ({ job, ... }: m "f-${job.name}") ]; }; den.policies.j = { host, ... }: [ (p.resolve.to "job" { job.name = "j1"; }) (p.resolve.to "job" { job.name = "j2"; }) ]; den.schema.job.includes = [ (A.ca { v = 1; }) ]; den.aspects.igloo.includes = [ q.j ]; });
  given-users = with' ({ A, ... }: { den.aspects.up = { name }: { includes = [ ({ user, ... }: m "f-${user.name}") ]; }; den.schema.user.includes = [ ({ user, ... }: { includes = [ (A.up { name = "x"; }) ]; }) ]; });
  given-name = with' ({ A, q, p, ... }: { den.aspects.kk = { name }: { includes = [ ({ k, ... }: m "k-${k}") ]; }; den.policies.i = { user, ... }: [ (p.resolve { k = user.name; }) ]; den.schema.user.includes = [ q.i (A.kk { name = "x"; }) ]; });
  given-function = with' ({ A, ... }: { den.aspects.gw = { name }: { user, ... }: m "g-${user.name}"; den.schema.user.includes = [ ({ user, ... }: { includes = [ (A.gw { name = "x"; }) ]; }) ]; });
  # an exclude in what a call gave that names nothing declared takes nothing, and is told
  call-excludes-undeclared = with' ({ A, q, p, ... }: { den.aspects.ex = { name }: m "e-${name}" // { excludes = [ { name = "zz"; } ]; }; den.policies.i = { user, ... }: [ (p.include (A.ex { name = "x"; })) ]; den.schema.user.includes = [ q.i ]; });
  call-changed = takes (A: x A // m "ed") x;
  # equal ones are one, with all that stands in them, and a changed one is not equal
  call-two = two x;
  call-two-provided = two (A: A.a.provides.make { name = "x"; });
  call-two-parts = two (A: A.gen { name = "x"; });
  call-two-changed = with' ({ A, ... }: { den.aspects.r1.includes = [ (x A // m "ed") ]; den.aspects.r2.includes = [ (x A) ]; den.aspects.igloo.includes = [ A.r1 A.r2 ]; });
  call-two-cut = with' ({ A, ... }: { den.aspects.ge = { name }: { includes = [ A.n { nixos.marks = [ "in" ]; } ]; }; den.aspects.r1 = { includes = [ (A.ge { name = "x"; }) ]; excludes = [ A.n ]; }; den.aspects.r2.includes = [ (A.ge { name = "x"; }) ]; den.aspects.igloo.includes = [ A.r1 A.r2 ]; });
  call-users = with' ({ A, ... }: { den.aspects.igloo.includes = [ (x A) ]; den.aspects.tux.includes = [ (x A) ]; });
  call-policies = with' ({ A, q, p, ... }: { den.policies.p1 = { host, ... }: [ (p.include (x A)) ]; den.policies.p2 = { host, ... }: [ (p.include (x A)) ]; den.aspects.igloo.includes = [ q.p1 q.p2 (x A) ]; });
  call-data = with' ({ A, ... }: { den.attributes.q.description = "q"; den.aspects.qq = { v }: { q = [ v ]; }; den.aspects.r1.includes = [ (A.qq { v = "x"; }) ]; den.aspects.r2.includes = [ (A.qq { v = "x"; }) ]; den.aspects.igloo = { includes = [ A.r1 A.r2 ]; nixos = { q, ... }: { marks = map (v: "q-${v}") q; }; }; });
  call-users-own = with' ({ A, q, p, ... }: { den.aspects.by = { name }: { nixos = { user, ... }: { marks = [ "${name}-${user.name}" ]; }; }; den.policies.p0 = { user, ... }: [ (p.include (A.by { name = "x"; })) ]; den.schema.user.includes = [ q.p0 ]; });
  # what no mint takes has no identity: such calls stay apart, and who names one is told
  sealed-two = two (A: A.fa { f = s: "s-${s}"; });
  sealed-entity = with' ({ A, ... }: { den.aspects.eh = { h }: m "h-${h.name}"; den.aspects.r1.includes = [ ({ host, ... }: { includes = [ (A.eh { h = host; }) ]; }) ]; den.aspects.r2.includes = [ ({ host, ... }: { includes = [ (A.eh { h = host; }) ]; }) ]; den.aspects.igloo.includes = [ A.r1 A.r2 ]; });
  sealed-maker = takes (A: A.fa { f = s: "s-${s}"; }) (A: A.fa);
  sealed-named = takes (A: A.fa { f = s: "s-${s}"; }) (A: A.fa { f = s: "s-${s}"; });
  # the host that names it is refused, and no other; a policy's and a function's list as well
  sealed-beside = f: { mod = (sealed-named f).mod ++ [ other ]; ask = asksOther; };
  sealed-function = f: { mod = (with' ({ A, ... }: { den.aspects.igloo = { includes = [ ({ host, ... }: { includes = [ (A.fa { f = s: "s-${s}"; }) ]; }) ]; excludes = [ (A.fa { f = s: "s-${s}"; }) ]; }; }) f).mod ++ [ other ]; ask = asksOther; };
  sealed-user = f: { mod = (with' ({ A, ... }: { den.aspects.tux.includes = [ (A.fa { f = s: "s-${s}"; }) ]; den.aspects.igloo.excludes = [ (A.fa { f = s: "s-${s}"; }) ]; }) f).mod ++ [ other ]; ask = asksOther; };
  # what Nix calls equal and content can tell apart is no equal argument
  unlike-float = with' ({ A, ... }: { den.aspects.nu = { v }: m (if builtins.isFloat v then "float" else "int"); den.aspects.igloo.includes = [ (A.nu { v = 1; }) (A.nu { v = 1.0; }) ]; });
  # What a user's policy includes for his host is read aside, and no reading is made of a place that lists policies alone and where nobody excludes
  # anything. Where somebody does, one is made: the host's own exclude takes it, one that the user's policy says too, and one that says another thing leaves it
  aside-placed = aside (_: [ ]) (_: [ ]);
  aside-placed-host-excludes = aside (A: [ A.w ]) (_: [ ]);
  aside-placed-user-excludes = aside (_: [ ]) (A: [ A.w ]);
  aside-placed-other-excluded = aside (A: [ A.n ]) (_: [ ]);
  # A text with a store path in it is what it says, as `==` has it, and an exclude of one call takes it whether both, one or none stand for the store
  # object. In delivery two calls are one only where they stand for the same objects at the same places; otherwise both arrive, so what is delivered
  # holds every store object that one of them had. `h` is what came, `s` whether each text of it stands for its store object somewhere.
  path-two = paths (src + "/a") (src + "/a") (_: [ ]);
  path-other = paths (src + "/a") (src + "/b") (_: [ ]);
  path-other-object = paths (src + "/a") (src' + "/a") (_: [ ]);
  path-and-text = paths (src + "/a") (text (src + "/a")) (_: [ ]);
  path-after-text = paths (text (src + "/a")) (src + "/a") (_: [ ]);
  path-in-list = paths [ "x" (src + "/a") ] [ "x" (src + "/a") ] (_: [ ]);
  path-in-set = paths { x.y = src + "/a"; } { x.y = src + "/a"; } (_: [ ]);
  path-in-set-other = paths { x.y = src + "/a"; } { x.y = src + "/b"; } (_: [ ]);
  path-excluded = paths (src + "/a") (src + "/b") (A: [ (A.cx { v = src + "/a"; }) ]);
  path-excluded-both = paths (src + "/a") (src + "/a") (A: [ (A.cx { v = text (src + "/a"); }) ]);
  path-policies = brought (q: [ q.p1 q.p2 ]);
  path-policies-turned = brought (q: [ q.p2 q.p1 ]);
  # in a class function, in a function and in a set of the call's own list, each call with the object of another argument, and two users' policies
  path-class-function = pathsOf ({ v }: { nixos = { host, ... }: { marks = [ v ]; }; }) (src + "/a") (text (src + "/a"));
  path-inner-function = pathsOf ({ v }: { includes = [ ({ host, ... }: m v) ]; }) (src + "/a") (text (src + "/a"));
  path-class-function-turned = pathsOf ({ v }: { nixos = { host, ... }: { marks = [ v ]; }; }) (text (src + "/a")) (src + "/a");
  path-inner-function-turned = pathsOf ({ v }: { includes = [ ({ host, ... }: m v) ]; }) (text (src + "/a")) (src + "/a");
  path-inner = pathsOf ({ v }: { includes = [ (m v) ]; }) (text (src + "/a")) (src + "/a");
  path-each = pathsOf ({ v }: { nixos.marks = [ v.a v.b ]; }) { a = src + "/a"; b = text (src + "/b"); } { a = text (src + "/a"); b = src + "/b"; };
  path-users = withPath ({ A, q, p, ... }: { den.policies.p1 = { user, ... }: [ (p.include (A.cx { v = if user.name == "amy" then text (src + "/a") else src + "/a"; })) ]; den.schema.user.includes = [ q.p1 ]; });
  path-excluded-text = paths (src + "/a") (text (src + "/a")) (A: [ (A.cx { v = text (src + "/a"); }) ]);
  # what a call is given is not read while it stands alone, and not at all to take all of them
  unread-one = takes (A: A.ko { name = "x"; other = abort "READ"; }) (A: A.n);
  unread-policy = with' ({ A, q, p, ... }: { den.policies.p0 = { host, ... }: [ (p.include (A.ko { name = "x"; other = abort "READ"; })) ]; den.aspects.igloo.includes = [ q.p0 ]; });
  unread-maker = takes (A: [ (A.ko { name = "x"; other = abort "READ"; }) (A.ko { name = "y"; other = abort "READ"; }) ]) (A: A.ko);
  # nor what a call gave for a class that nobody asks for, where two meet
  unread-content = with' ({ A, ... }: { den.aspects.uc = { name }: { nixos.marks = [ "uc-${name}" ]; darwin.marks = abort "READ"; }; den.aspects.igloo.includes = [ ({ user, ... }: { includes = [ (A.uc { name = "x"; }) ]; }) ]; });
  unread-content-listed = two (A: A.ucl { name = "x"; });
  unread-two = two (A: A.ko { name = "x"; other = throw "READ"; });
  # who gives k stands only if somebody who takes k does not exclude him: no answer stands
  ring-settings = ring (q: { den.aspects.c.settings = m "r" // { includes = [ q.gk ]; }; }) (A: A.c.settings) (A: A.c);
  ring-part = ring (q: { den.aspects.c.part = m "r" // { includes = [ q.gk ]; }; }) (A: A.c.part) (A: A.c);
  ring-call = ring (q: { den.aspects.c = { z }: m "r" // { includes = [ q.gk ]; }; }) (A: A.c { z = 1; }) (A: A.c);
}
