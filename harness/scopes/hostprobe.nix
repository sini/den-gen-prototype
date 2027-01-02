{ denTest, lib, ... }:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        host =
          if mode == "registered" then
            den.hosts.x86_64-linux.new
          else
            {
              name = "new";
              system = "x86_64-linux";
              class = "nixos";
              intoAttr = [
                "nixosConfigurations"
                "new"
              ];
            };
      in
      {
        den.hosts.x86_64-linux = lib.optionalAttrs (mode == "registered") { new = { }; };
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake.includes = [ den.policies.deploy ];
        den.policies.deploy = _: [
          (p.resolve.to "host" { inherit host; })
          (p.instantiate host)
        ];
        den.aspects.new.nixos.networking.hostName = "born";
        expr =
          if mode == "list" then
            builtins.attrNames (config.flake.nixosConfigurations or { })
          else
            config.flake.nixosConfigurations.new.config.networking.hostName;

      }
      // (
        if mode == "registered" then
          { expected = "born"; }
        else
          {
            expectedError = {
              type = "ThrownError";
              msg = "requires users";
            };
          }
      )
    );
in
{
  flake.tests.hostprobe = lib.genAttrs [ "list" "new" "registered" ] test;
}
