{
  inputs,
  den,
  lib,
  ...
}:
let
  appleHost = den.hosts.aarch64-darwin.apple;
in
{
  imports = [ inputs.den.flakeModule ];

  den.hosts.aarch64-darwin.apple.users.alice = { };

  den.aspects.apple = {
    darwin = {
      networking.hostName = "apple";
      system.stateVersion = 6;
      nix.enable = false;
    };
  };

  den.aspects.alice = {
    user = {
      home = "/Users/alice";
      description = "Alice";
    };
    homeManager =
      { osConfig, ... }:
      {
        home.username = "alice";
        home.homeDirectory = "/Users/alice";
        home.stateVersion = "25.11";
        home.sessionVariables.DEN_HOST_NAME = osConfig.networking.hostName;
      };
  };

  # O01b + O01c: build `apple` by hand through `appleHost.mainModule` and compare `drvPath`.
  flake.manual.apple = appleHost.instantiate {
    modules = [
      appleHost.mainModule
      { nixpkgs.hostPlatform = lib.mkDefault appleHost.system; }
    ];
  };
}
