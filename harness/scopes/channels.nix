{
  denTest,
  lib,
  inputs,
  ...
}:
let
  cell =
    mode:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        channel = {
          enable = true;
          module.wsl.defaultUser = "carried";
        };
        spec = {
          name = "new";
          system = "x86_64-linux";
          hostName = "new";
          class = "nixos";
          users = { };
          home-manager.enable = false;
          intoAttr = [
            "nixosConfigurations"
            "new"
          ];
          instantiate = inputs.nixpkgs.lib.nixosSystem;
        };
        host =
          if mode == "declared" then
            den.hosts.x86_64-linux.new
          else
            spec // lib.optionalAttrs (mode == "created") { wsl = channel; };
        cfg = config.flake.nixosConfigurations.new.config;
      in
      {
        den.hosts.x86_64-linux = lib.optionalAttrs (mode == "declared") { new.wsl = channel; };
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake.includes = [ den.policies.deploy ];
        den.policies.deploy = _: [
          (p.resolve.to "host" { inherit host; })
          (p.instantiate host)
        ];
        den.default.nixos = { lib, ... }: {
          options.wsl = {
            enable = lib.mkEnableOption "probe";
            defaultUser = lib.mkOption {
              type = lib.types.str;
              default = "inactive";
            };
          };
        };
        expr = [
          cfg.wsl.enable
          cfg.wsl.defaultUser
        ];
        expected =
          if mode == "missing" then
            [
              false
              "inactive"
            ]
          else
            [
              true
              "carried"
            ];
      }
    );
in
{
  flake.tests.channel = lib.genAttrs [ "missing" "created" "declared" ] cell;
}
