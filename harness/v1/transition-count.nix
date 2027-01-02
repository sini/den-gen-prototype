{ inputs, lib, ... }:
let
  check =
    ack:
    let
      evaluated = lib.evalModules {
        specialArgs = { inherit inputs; };
        modules = [
          inputs.den.flakeModule
          {
            den.default.nixos.system.stateVersion = "25.11";
            den.default.homeManager.home.stateVersion = "25.11";
            den.default.darwin.system.stateVersion = 6;
            den.migrations.user-host-content.acknowledged = ack;
            den.schema.user.classes = lib.mkDefault [ "homeManager" ];
            den.hosts.x86_64-linux.igloo.users = {
              tux = { };
              pingu = { };
            };
            den.hosts.aarch64-darwin.apple.users.tux = { };
            den.default.includes = [
              ({ host, ... }: {
                nixos = { pkgs, ... }: {
                  boot.kernelPackages = pkgs.linuxPackages;
                  boot.kernelParams = [ "delivery-${host.name}" ];
                };
              })
            ];
          }
        ];
      };
      igloo = evaluated.config.flake.nixosConfigurations.igloo.config;
    in
    {
      markers = builtins.filter (lib.hasPrefix "delivery-") igloo.boot.kernelParams;
      kernel = igloo.boot.kernelPackages.kernel.drvPath;
    };
in
{
  flake.tests.transition-count = {
    on.expr = check false;
    off.expr = check true;
    count.expr = (check false).markers;
  };
}
