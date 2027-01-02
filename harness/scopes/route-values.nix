{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.migrations.user-host-content.acknowledged = true;
        den.classes.fire.description = "requested ports";
        den.aspects.tux.fire.allowedTCPPorts = [ 9011 ];
        den.schema.user.includes = [ den.policies.send ];
        den.policies.send = { host, user, ... }: [
          (den.lib.policy.route (
            {
              fromClass = "fire";
              intoClass = host.class;
              path = [
                "networking"
                "firewall"
              ];
            }
            // lib.optionalAttrs (mode == "parent") { receiver = host; }
          ))
        ];
        expr = igloo.networking.firewall.allowedTCPPorts;
        expected = lib.optional (mode == "parent") 9011;
      }
    );
in
{
  flake.tests.routeValues = lib.genAttrs [ "local" "parent" ] cell;
}
