{ denTest, lib, ... }:
let
  check =
    named:
    denTest (
      { den, igloo, ... }: {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.migrations.user-host-content.acknowledged = true;
        den.schema.host.includes = [ den.batteries.mutual-provider ];
        den.aspects.tux.provides.${if named then "igloo" else "to-hosts"}.includes = [
          den.aspects.middle
        ];
        den.aspects.middle.provides.to-hosts.includes = [
          (den.lib.policy.mkPolicy "emit" (
            { host, ... }: [
              (den.lib.policy.include {
                nixos.environment.etc.route.text = host.name;
              })
            ]
          ))
        ];
        den.aspects.tux.includes = [
          (den.lib.policy.mkPolicy "own" (
            { user, ... }: [
              (den.lib.policy.include {
                nixos.environment.etc.leak.text = user.name;
              })
            ]
          ))
        ];
        expr = {
          delivered = igloo.environment.etc.route.text or null;
          leak = igloo.environment.etc ? leak;
        };
        expected = {
          delivered = "igloo";
          leak = false;
        };
      }
    );
in
{
  flake.tests.provided-policy = {
    named = check true;
    all = check false;
  };
}
