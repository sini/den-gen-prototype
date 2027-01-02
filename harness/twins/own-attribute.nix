# A user's module that lands on its host: whose attribute does it read? `expected` is Den's value, but for `returned`,
# `returned-reading` and `by-file`: there Den stops with "attribute 'ports' missing" and the core serves the user's.
{ denTest, lib, ... }:
let
  read = igloo: lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "tw-") igloo.boot.kernelParams);
  say = tag: v: { boot.kernelParams = [ "tw-${tag}-${builtins.toJSON v}" ]; };
  reads = { ports, ... }: say "user" ports;
  both = [ "tw-host-[1]" "tw-user-[3]" ];
  cell =
    mod: expected:
    denTest (
      { den, igloo, ... }:
      {
        den.attributes.ports.description = "ports";
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.host.includes = [ den.batteries.user-aspects ];
        den.aspects.igloo = {
          ports = [ 1 ];
          nixos = { ports, ... }: say "host" ports;
        };
        den.aspects.tux = { ports = [ 3 ]; } // mod;
        expr = read igloo;
        inherit expected;
      }
    );
in
{
  flake.tests.own = {
    plain = cell { nixos = reads; } both;
    defaulted = cell { nixos = { ports ? "none", ... }: say "user" ports; } both;
    included = cell { includes = [ { nixos = reads; } ]; } both;
    applied = cell { includes = [ ({ user, ... }: { nixos = reads; }) ]; } both;
    provided = cell { provides.to-hosts.nixos = reads; } both;
    imported = cell { nixos.imports = [ reads ]; } both;
    listed = cell { nixos = [ reads ]; } both;
    imported-deep = cell { nixos.imports = [ { imports = [ reads ]; } ]; } both;
    imported-defaulted = cell { nixos.imports = [ ({ ports ? "none", ... }: say "user" ports) ]; } both;
    returned = cell { nixos = { ... }: { imports = [ reads ]; }; } both;
    returned-reading = cell { nixos = { ports, ... }: { imports = [ reads ]; }; } both;
    conditional = cell { nixos = lib.mkIf true { imports = [ ]; boot.kernelParams = [ "tw-user-[3]" ]; }; } both;
    by-file = cell { nixos.imports = [ (builtins.toFile "own.nix" "{ ports, ... }: { boot.kernelParams = [ \"tw-user-\${builtins.toJSON ports}\" ]; }") ]; } both;
    # one file imported twice is one module
    by-file-twice = cell { nixos.imports = let f = builtins.toFile "own.nix" "{ ... }: { boot.kernelParams = [ \"tw-user-[3]\" ]; }"; in [ f f ]; } both;
    # the host's own module, beside it, keeps the host's
    host-imported = denTest (
      { den, igloo, ... }:
      {
        den.attributes.ports.description = "ports";
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.host.includes = [ den.batteries.user-aspects ];
        den.aspects.igloo = { ports = [ 1 ]; nixos.imports = [ ({ ports, ... }: say "host" ports) ]; };
        den.aspects.tux = { ports = [ 3 ]; nixos.imports = [ reads ]; };
        expr = read igloo;
        expected = both;
      }
    );
  };
}
