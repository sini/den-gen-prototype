{
  inputs,
  den,
  lib,
  ...
}:
let
  iglooHost = den.hosts.x86_64-linux.igloo;
  tuxHome = den.homes.x86_64-linux."tux@igloo";
  aliceHome = den.homes.x86_64-linux.alice;
in
{
  imports = [ inputs.den.flakeModule ];

  # Host with embedded Home Manager user `tux`.
  den.hosts.x86_64-linux.igloo.users.tux = { };

  # Standalone home WITH declared host (`osConfig` wired to `nixosConfigurations.igloo.config`).
  den.homes.x86_64-linux."tux@igloo" = { };

  # Standalone hostless home (no `osConfig`).
  den.homes.x86_64-linux.alice = { };

  den.aspects.igloo = {
    nixos = {
      networking.hostName = "igloo";
      time.timeZone = "UTC";
      boot.loader.grub.enable = false;
      fileSystems."/".device = "/dev/null";
      fileSystems."/".fsType = "auto";
      system.stateVersion = "25.11";
    };
  };

  den.aspects.tux = {
    user = {
      isNormalUser = true;
      description = "Tux";
    };
    homeManager =
      { osConfig, ... }:
      {
        home.username = "tux";
        home.homeDirectory = "/home/tux";
        home.stateVersion = "25.11";
        home.sessionVariables.DEN_HOST_NAME = osConfig.networking.hostName;
      };
  };

  den.aspects.alice = {
    homeManager = {
      home.username = "alice";
      home.homeDirectory = "/home/alice";
      home.stateVersion = "25.11";
    };
  };

  # O01c: manual builds via `host.mainModule` and `home.mainModule` (Den reference/output.mdx forms).
  flake.manual = {
    igloo = iglooHost.instantiate {
      modules = [
        iglooHost.mainModule
        { nixpkgs.hostPlatform = lib.mkDefault iglooHost.system; }
      ];
    };
    tuxAtIgloo = tuxHome.instantiate {
      pkgs = tuxHome.pkgs;
      modules = [ tuxHome.mainModule ];
    };
    alice = aliceHome.instantiate {
      pkgs = aliceHome.pkgs;
      modules = [ aliceHome.mainModule ];
    };
  };
}
