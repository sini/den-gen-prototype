{
  lib,
  inputs,
  policy,
}:
let
  enabled = host: host.wsl.enable or false;
  module = inputs.nixos-wsl.nixosModules.default or { };
in
{
  hostOptions.options.wsl = {
    enable = lib.mkEnableOption "WSL on a NixOS host";
    module = lib.mkOption {
      type = lib.types.deferredModule;
      default = module;
    };
  };
  hostPolicy =
    { host, ... }:
    lib.optionals (host.class == "nixos" && enabled host) [
      (policy.resolve.to "wsl-host" {
        inherit host;
        wsl-host.name = host.name;
      })
      (policy.include {
        nixos = {
          imports = [ (host.wsl.module or module) ];
          wsl.enable = true;
        };
      })
    ];
  default =
    { host, ... }:
    lib.optional (enabled host) (
      policy.route {
        fromClass = "wsl";
        intoClass = host.class;
        "path" = [ "wsl" ];
        guard = { options, ... }: options ? wsl;
      }
    );
}
