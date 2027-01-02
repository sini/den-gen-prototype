{ denTest, lib, ... }:
let
  arm =
    reverse:
    denTest (
      { den, igloo, ... }:
      let
        one = offset: { host, disk, ... }: [
          (den.lib.policy.provide {
            receiver = host;
            class = host.class;
            module.networking.firewall.allowedTCPPorts = [ (offset + disk.size) ];
          })
        ];
      in
      {
        imports = [
          {
            den.schema.host.includes = [ den.policies.disks ];
            den.schema.disk = {
              inherits = [ den.schema.conf ];
              parent = "host";
              includes = (if reverse then lib.reverseList else lib.id) [
                den.policies.a
                den.policies.b
              ];
            };
          }
        ];
        den.schema.disk = { ... }: {
          options.size = lib.mkOption {
            type = lib.types.int;
            default = 1;
          };
        };
        den.schema.host = { host, ... }: {
          options.disks = lib.mkOption {
            default = { };
            type = lib.types.attrsOf (
              den.lib.schema.mkInstanceType {
                extraModules = [ { _module.args.host = host; } ];
              } den.schema.disk
            );
          };

        };
        den.policies.disks =
          { host, ... }:
          map (disk: den.lib.policy.resolve { inherit disk; }) (builtins.attrValues host.disks);
        den.policies.a = one 0;
        den.policies.b = one 10;
        den.hosts.x86_64-linux.igloo = {
          users.tux = { };
          disks = {
            root.size = 2;
            swap.size = 3;
          };
        };
        expr = lib.sort lib.lessThan igloo.networking.firewall.allowedTCPPorts;
        expected = [
          2
          3
          12
          13
        ];
      }
    );
in
{
  flake.tests.disk = {
    forward = arm false;
    reversed = arm true;
  };
}
