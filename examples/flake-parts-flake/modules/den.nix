{
  den.hosts.x86_64-linux.igloo.users.tux = {
    classes = [ "user" ];
  };

  den.aspects.igloo = {
    includes = [ "base" ];
    nixos = {
      networking.hostName = "igloo";
      boot.loader.grub.enable = false;
      fileSystems."/".device = "/dev/null";
      fileSystems."/".fsType = "auto";
      system.stateVersion = "25.11";
    };
  };

  den.aspects.base.nixos.time.timeZone = "UTC";
  den.aspects.tux.user = {
    isNormalUser = true;
    description = "Tux";
  };

  perSystem =
    { system, ... }:
    {
      legacyPackages.seenSystem = system;
    };
}
