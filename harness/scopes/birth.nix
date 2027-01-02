{
  denTest,
  lib,
  inputs,
  ...
}:
let
  test =
    mode:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        record = {
          name = "new";
          hostName = "new";
          system = "x86_64-linux";
          class = "nixos";
          users = { };
          home-manager.enable = false;
          intoAttr = [
            "nixosConfigurations"
            "new"
          ];
        };
        spec = record // {
          instantiate = inputs.nixpkgs.lib.nixosSystem;
        };
        host =
          if mode == "registered" then
            den.hosts.x86_64-linux.new
          else if mode == "whole" then
            spec
          else
            record;
      in
      {
        den.hosts.x86_64-linux = lib.optionalAttrs (mode == "registered") { new = { }; };
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake.includes = [ den.policies.deploy ];
        den.policies.deploy = _: [
          (p.resolve.to "host" { inherit host; })
          (p.instantiate (if mode == "registered" then host else spec))
        ];
        den.aspects.new.nixos.networking.hostName = "born";
        expr =
          if mode == "list" then
            builtins.attrNames (config.flake.nixosConfigurations or { })
          else
            config.flake.nixosConfigurations.new.config.networking.hostName;

      }
      // ({
        expected =
          if mode == "list" then
            [ "new" ]
          else if mode == "registered" then
            "born"
          else
            "nixos";
      })
    );
in
{
  flake.tests.birth = lib.genAttrs [ "list" "new" "whole" "registered" ] test;
}
