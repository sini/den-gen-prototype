# Where the core answers otherwise than Den and nothing is refused: each on purpose, with Den's answer beside it. The host igloo has the users tux and amy.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  with' = f: _: { mod = [ (s@{ den, ... }: { imports = [ (f { A = den.aspects; q = den.policies; p = den.lib.policy; }) ]; den.hosts.x86_64-linux.igloo.users.amy.classes = [ "homeManager" ]; den.aspects.n = m "n"; den.schema.job.isEntity = true;
    den.policies.j = { user, ... }: [ (den.lib.policy.resolve.to "job" { job.name = "j-${user.name}"; }) ]; den.policies.h = { host, ... }: [ (den.lib.policy.include (m "h")) ]; }) ]; };
  # a policy of each user's brings `gives`, the host lists `list`, or says it in an aspect, and excludes `cut`
  stops = gives: list: cut: f: let r = with' (a: { imports = [ (let l = list a; in if builtins.isList l then { den.aspects.igloo.includes = l; } else l) ]; den.aspects.o = m "o"; den.aspects.m = m "m";
    den.policies.p0 = { user, ... }: map a.p.include (gives a); den.policies.zz = { user, ... }: [ (a.p.resolve { zz = "z"; }) ]; den.schema.user.includes = [ a.q.zz ]; den.aspects.igloo.excludes = [ (cut a.A) ]; }) f;
    in r // { ask = { host, tux, ... }: let t = v: let r = builtins.tryEval v; in if r.success then r.value else "refused"; in { h = t host; t = t tux; }; };
in
{
  # what a job opened at a user gives a home reaches that user's; Den loses it
  job-home = with' ({ A, q, ... }: { den.schema.user.includes = [ q.j ]; den.schema.job.includes = [ A.n ]; });
  # Content that every entity or every user lists is at the host once; Den has it there once for each that lists it. What a policy of theirs brings is
  # there once for each who asks; Den has it once.
  default-content = with' (_: { den.default.includes = [ (m "c") ]; });
  default-function = with' (_: { den.default.includes = [ ({ host, ... }: m "f") ]; });
  users-function = with' (_: { den.schema.user.includes = [ ({ host, ... }: m "f") ]; });
  default-policy = with' ({ q, ... }: { den.default.includes = [ q.h ]; });
  users-policy = with' ({ q, ... }: { den.schema.user.includes = [ q.h ]; });
  # an aspect that says nothing is there
  has-empty = with' ({ A, ... }: { den.aspects.e = { }; den.aspects.igloo = { includes = [ A.e ]; nixos = { host, ... }: { marks = [ (if host.hasAspect A.e then "has" else "not") ]; }; }; });
  has-role = with' ({ A, ... }: { den.aspects.e.includes = [ A.n ]; den.aspects.igloo = { includes = [ A.e ]; nixos = { host, ... }: { marks = [ (if host.hasAspect A.e then "has" else "not") ]; }; }; });
  # STOPPED BY NAME, as `brings-itself` (occurrences.nix), where Den answers: a policy that brings itself, or the aspect it is
  # listed by, where a user gives a name and the host excludes something. It goes when Gen settles the policies
  stops-itself = stops ({ A, q, ... }: [ A.o q.p0 ]) ({ q, ... }: [ q.p0 ]) (A: A.n);
  stops-role = stops ({ A, ... }: [ A.b ]) ({ A, q, ... }: { den.aspects.b.includes = [ q.p0 A.o ]; den.aspects.igloo.includes = [ A.b ]; }) (A: A.n);
  stops-role-two = stops ({ A, ... }: [ A.b A.o ]) ({ A, q, ... }: { den.aspects.b.includes = [ q.p0 ]; den.aspects.igloo.includes = [ A.b ]; }) (A: A.n);
  stops-excluded = stops ({ A, q, ... }: [ A.o A.m q.p0 ]) ({ q, ... }: [ q.p0 ]) (A: A.o);
}
