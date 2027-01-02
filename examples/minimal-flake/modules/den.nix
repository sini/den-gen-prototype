{ inputs, ... }:
{
  imports = [ inputs.den.flakeModule ];

  den.hosts.x86_64-linux.igloo.users.tux = {
    classes = [ "user" ];
  };

  den.aspects.igloo = {
    includes = [
      "base"
      "param"
    ];
    nixos = {
      networking.hostName = "igloo";
      boot.loader.grub.enable = false;
      fileSystems."/".device = "/dev/null";
      fileSystems."/".fsType = "auto";
      system.stateVersion = "25.11";
    };
  };

  den.aspects.base.nixos.time.timeZone = "UTC";
  den.aspects.param.nixos =
    { host, ... }:
    {
      networking.domain = "${host.name}.example";
    };

  den.aspects.tux = {
    user = {
      isNormalUser = true;
      description = "Tux";
    };
  };
}
