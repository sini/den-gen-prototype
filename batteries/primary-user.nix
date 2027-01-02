{ host, user, ... }:
let
  account = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
  };
in
if (host.class or null) == "nixos" then
  {
    "den:to-host".users.users.${user.userName} = account;
    wsl.defaultUser = user.userName;
  }
else if (host.class or null) == "darwin" then
  {
    "den:to-host".system.primaryUser = user.userName;
  }
else
  { }
