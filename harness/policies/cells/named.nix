# a scope that a policy opened bears the name of an aspect: the aspect gives it nothing, as in Den
{ denTest, lib, ... }:
let
  marks = c: lib.sort lib.lessThan (map (lib.removePrefix "x-") (builtins.filter (lib.hasPrefix "x-") c.boot.kernelParams));
  cell = kind: expected: denTest ({ den, igloo, iceberg, ... }: let p = den.lib.policy; say = m: { nixos.boot.kernelParams = [ "x-${m}" ]; }; in {
    den.hosts.x86_64-linux = { igloo.users.tux = { }; iceberg.users.cat = { }; }; den.schema.job.isEntity = true; den.schema.guest.isEntity = true;
    den.aspects.n = say "n" // { includes = [ den.policies.of-n ]; }; den.aspects.m = say "m"; den.policies.of-n = { host, ... }: [ (p.include (say "by-n")) ];
    den.policies.open = { host, ... }: lib.optional (host.name == "igloo") (p.resolve.to kind { ${kind} = { name = "n"; } // lib.optionalAttrs (kind == "guest") { class = "nixos"; }; });
    den.schema.host.includes = [ den.policies.open ]; imports = [ { den.schema.${kind}.includes = [ den.aspects.m ]; } ];
    expr = { igloo = marks igloo; iceberg = marks iceberg; }; inherit expected;
  });
in { flake.tests.named = { job = cell "job" { igloo = [ "m" ]; iceberg = [ ]; }; guest = cell "guest" { igloo = [ "m" ]; iceberg = [ ]; }; }; }
