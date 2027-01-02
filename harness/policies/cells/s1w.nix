# Policies that take the whole scope, and one that says it takes nothing.
{ denTest, lib, ... }:
let
  say = s: { nixos.boot.kernelParams = [ "x-${s}" ]; };
  mk = body: denTest ({ den, igloo, ... }: let p = den.lib.policy; q = den.policies; in {
    imports = [ (body { inherit den p q; }) ]; den.hosts.x86_64-linux.igloo.users.tux = { };
    den.policies.r = { a, ... }: [ (p.include (say "r-${a.v}")) ];
    expr = lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "x-") igloo.boot.kernelParams);
  });
in {
  flake.tests.s1w = {
    binds = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = args: [ (p.resolve { a = { v = "1"; }; }) ]; });
    binds-unless = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = args: lib.optional (!(args ? a)) (p.resolve { a = { v = "1"; }; }); });
    two-bind = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.v q.r ]; den.policies.w = _: [ (p.resolve { a = { v = "1"; }; }) ]; den.policies.v = _: [ (p.resolve { b = { v = "2"; }; }) ]; });
    dots = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.r ]; den.policies.w = { ... }: [ (p.resolve { a = { v = "1"; }; }) ]; });
    reads-host = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w ]; den.policies.w = args: [ (p.include (say args.host.name)) ]; });
    reads-late = mk ({ den, p, q, ... }: { den.schema.host.includes = [ q.w q.g ]; den.policies.g = { host, ... }: [ (p.resolve { a = { v = "1"; }; }) ]; den.policies.w = args: [ (p.include (say (if args ? a then "there" else "absent"))) ]; });
    user-reads-hosts = mk ({ den, p, q, ... }: { den.aspects.igloo.includes = [ den.batteries.user-aspects ]; den.schema.host.includes = [ q.g ]; den.schema.user.includes = [ q.w ]; den.policies.g = { host, ... }: [ (p.resolve { a = { v = "1"; }; }) ]; den.policies.w = args: lib.optional (args ? user) (p.include (say (if args ? a then "there" else "absent"))); });
  };
}
