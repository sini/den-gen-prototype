{ denTest, lib, ... }:
let
  service = lib.types.submodule {
    options.port = lib.mkOption { type = lib.types.port; };
    options.protocol = lib.mkOption {
      type = lib.types.str;
      default = "tcp";
    };
  };
  trial =
    received:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.attributes.plain.description = "source";
        den.attributes.ports = {
          type = service;
          description = "checked at the receiver";
        };
        den.aspects.igloo.plain = [ { port = 53; } ];
        den.aspects.igloo.nixos = { ports, ... }: { networking.hostName = (builtins.head ports).protocol; };
        den.policies.derive = { host, ... }: [
          (den.lib.policy.pipe.from "plain" [ (den.lib.policy.pipe.as "ports") ])
        ];
        den.schema.host.includes = [ den.policies.derive ];
        expr = igloo.networking.hostName;
        expected = received;
      }
    );
in
{
  flake.tests.attribute-boundaries = {
    test-target = trial "tcp";
    test-unread = denTest (
      { igloo, ... }: {
        den.hosts.x86_64-linux.igloo = { };
        den.attributes.ports = {
          type = service;
          description = "checked without a module reader";
        };
        den.aspects.igloo.ports = {
          port = "bad";
        };
        den.aspects.igloo.nixos.networking.hostName = "untouched";
        expr = igloo.networking.hostName;
        expectedError = {
          type = "ThrownError";
          msg = "den\\.attributes\\.ports.*port' is not of type";
        };
      }
    );
  };
}
