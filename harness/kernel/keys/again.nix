# A function in an aspect's list is content: where the aspect stands at a host, and a policy brings it to one of its users, it is applied there too. A policy that fired above is not
{ lib, ... }:
let
  c = s: { nixos.marks = [ s ]; homeManager.marks = [ s ]; };
  b = { den, lib, p, q, A }: { den.policies.g = { host, ... }: [ (p.resolve { k = "v"; }) ]; den.policies.b = { ... }: [ (p.include A.a) ]; den.policies.w = { k, ... }: [ (p.include (c "w")) ];
    den.policies.gu = { user, ... }: [ (p.resolve { k = user.name; }) ]; den.schema.host.includes = [ q.g ]; den.aspects.igloo.includes = [ A.a ]; };
  t = a: f: _: { mod = [ ({ den, ... }: let s = { inherit den lib; p = den.lib.policy; q = den.policies; A = den.aspects; }; in { imports = [ (b s) { den.aspects.a = a s; } (f s) ]; }) ]; };
  user = { q, ... }: { den.aspects.tux.includes = [ q.b ]; }; kind = { q, ... }: { den.schema.user.includes = [ q.b ]; };
  k = { k, ... }: c "f-${k}"; A' = is: x: c "a" // { includes = is x; };
in {
  fn = t (A' (_: [ k ])) user;
  fn-kind = t (A' (_: [ k ])) kind;
  fn-two = t (A' (_: [ k ({ k, ... }: c "g") ])) user;
  fn-user = t (A' (_: [ ({ k, user, ... }: c "u-${user.name}") ])) user;
  fn-host = t (A' (_: [ ({ k, host, ... }: c "h-${host.name}") ])) user;
  fn-nested = t (A' ({ A, ... }: [ A.in' ])) ({ q, ... }: { den.aspects.in'.includes = [ k ]; den.aspects.tux.includes = [ q.b ]; });
  fn-inline = t (A' (_: [ { includes = [ k ]; } ])) user;
  when = t (A' ({ p, ... }: [ (p.when ({ k, ... }: true) (c "f")) ])) user;
  when-pol = t (A' ({ p, q, ... }: [ (p.when ({ k, ... }: true) q.w) ])) user;
  pol = t (A' ({ q, ... }: [ q.w ])) user;
  fn-gives-pol = t (A' ({ q, ... }: [ ({ k, ... }: { includes = [ q.w ]; }) ])) user;
  fn-nearer = t (A' (_: [ k ])) ({ q, ... }: { den.aspects.tux.includes = [ q.b q.gu ]; });
  fn-list = t (A' ({ p, ... }: [ ({ k, ... }: [ (p.include (c "l")) ]) ])) user;
  fn-excluded = t (A' (_: [ k ])) ({ q, A, ... }: { den.aspects.tux.includes = [ q.b ]; den.aspects.tux.excludes = [ A.a ]; });
  fn-binds = t (A' ({ p, ... }: [ ({ k, ... }: [ (p.resolve { m = k; }) ]) ({ m, ... }: c "m-${m}") ])) user;
  fn-cuts = t (A' ({ p, A, ... }: [ ({ k, ... }: [ (p.exclude A.z) ]) ])) ({ q, A, ... }: { den.aspects.z = c "z"; den.aspects.igloo.includes = [ A.z ]; den.aspects.tux.includes = [ q.b A.z ]; });
  fn-both = t (A' (_: [ k ])) ({ q, A, ... }: { den.aspects.tux.includes = [ q.b A.a ]; });
  fn-unnamed = t (A' (_: [ k ])) ({ p, A, ... }: { den.aspects.tux.includes = [ ({ user, ... }: [ (p.include A.a) ]) ]; });
  fn-job = t (A' (_: [ k ])) ({ q, p, ... }: { den.schema.job.isEntity = true; den.policies.J = { user, ... }: [ (p.resolve.to "job" { job.name = "j"; }) ]; den.aspects.tux.includes = [ q.J ]; den.schema.job.includes = [ q.b ]; });
  fn-hostpol = t (A' (_: [ k ])) ({ q, p, A, ... }: { den.policies.hb = { host, ... }: [ (p.include A.a) ]; den.schema.host.includes = [ q.hb ]; });
}
