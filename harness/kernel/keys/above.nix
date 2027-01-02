# What a host lists is its own: it is not applied for a name that its user alone gives. The host igloo has the user tux.
{ lib }:
let
  m = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  with' = f: _: { mod = [ (s@{ den, ... }: let a = { A = den.aspects; q = den.policies; p = den.lib.policy; }; in { imports = [ (f a) ];
      den.aspects.n = m "n"; den.aspects.o = m "o"; den.schema.job.isEntity = true;
      den.policies.g = { host, ... }: [ (a.p.resolve { k = "h"; }) ]; den.policies.gu = { user, ... }: [ (a.p.resolve { k = "u"; }) ];
      den.policies.wk = { k, ... }: [ (a.p.include (m "wk-${k}")) ];
      den.policies.hk = { host, k, ... }: [ (a.p.include (m "hk-${k}")) ]; den.policies.hu = { host, user, ... }: [ (a.p.include (m "hu")) ]; }) ];
    ask = { host, tux, ... }: let t = v: let r = builtins.tryEval v; in if r.success then r.value else "refused"; in { h = t host; t = t tux; }; };
  # the host's kind lists these, the user's kind a policy that gives k
  above = more: list: with' (a: { imports = [ (more a) ]; den.schema.host.includes = list a; den.schema.user.includes = [ a.q.gu ]; });
  none = _: { };
in
{
  # what a host lists, and what that brings, where its user alone gives k
  policy = above none ({ q, ... }: [ q.hk ]);
  name = above none ({ q, ... }: [ q.wk ]);
  user = above ({ p, ... }: { den.policies.z = { host, user, k, ... }: [ (p.include (m "z")) ]; }) ({ q, ... }: [ q.z ]);
  function = above none (_: [ ({ host, user, k, ... }: m "f") ]);
  part = above ({ q, ... }: { den.aspects.box.includes = [ q.hk ]; }) ({ A, ... }: [ A.box ]);
  brings = above ({ q, p, ... }: { den.policies.z = { host, user, ... }: [ (p.include q.hk) ]; }) ({ q, ... }: [ q.z ]);
  excludes = above ({ q, p, ... }: { den.policies.z = { host, k, ... }: [ (p.exclude q.hu) ]; }) ({ q, ... }: [ q.hu q.z ]);
  nobody = with' ({ q, p, ... }: { den.policies.z = { host, k, ... }: [ (p.exclude q.hu) ]; den.schema.host.includes = [ q.hu q.z ]; });
  # A name he can do without is the one bound where he is applied: at the host nothing, whatever a user of his binds below, and once; at
  # each user, for one that asks for him, what is bound there. Den gives both the default
  optional-at-host = above ({ p, ... }: { den.policies.z = { host, k ? "none", ... }: [ (p.include (m "z-${k}")) ]; }) ({ q, ... }: [ q.z ]);
  optional-at-user = above ({ p, ... }: { den.policies.z = { host, user, k ? "none", ... }: [ (p.include (m "z-${k}")) ]; }) ({ q, ... }: [ q.z ]);
  # the user lists it too; the host gives the name; a scope is opened with it
  and-user = with' ({ q, ... }: { den.schema.host.includes = [ q.hk ]; den.schema.user.includes = [ q.gu q.hk ]; });
  given = with' ({ q, ... }: { den.schema.host.includes = [ q.hk q.g ]; });
  opened = with' ({ q, p, ... }: { den.policies.j = { host, ... }: [ (p.resolve.to "job" { job.name = "j"; k = "j"; }) ]; den.schema.host.includes = [ q.hk q.j ]; });
}
