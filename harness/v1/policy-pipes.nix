{ denTest, lib, ... }:
let
  arm =
    reverse:
    denTest (
      { den, igloo, ... }:
      let
        inherit (den.lib.policy) pipe;
        order = if reverse then lib.reverseList else lib.id;
      in
      {
        den.attributes.ports.description = "endpoint";
        den.hosts.x86_64-linux = {
          igloo.users.tux = { };
          iceberg = { };
        };
        den.policies.pool = { host, ... }: [
          (pipe.from "ports" [
            (pipe.collectAll ({ host, ... }: true))
            pipe.withProvenance
          ])
        ];
        den.schema.host.includes = order [
          den.policies.pool
          (den.batteries.user-attributes { attributes = [ "ports" ]; })
        ];
        den.aspects.igloo.ports = [ 1 ];
        den.aspects.tux.ports = [ 2 ];
        den.aspects.iceberg.ports = [ 3 ];
        den.aspects.igloo.nixos = { ports, ... }: {
          networking.hostName = lib.concatStringsSep "-" (
            lib.sort lib.lessThan (map (p: (p.source.user.name or p.source.host.name) + toString p.value) ports)
          );
        };
        expr = igloo.networking.hostName;
        expected = "iceberg3-igloo1-tux2";
      }
    );
in
{
  flake.tests.policy-pipes = {
    forward = arm false;
    reverse = arm true;
  };
}
