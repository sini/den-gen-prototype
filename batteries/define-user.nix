{
  lib,
  name ? "den:batteries:define-user",
}:
let
  identity = system: username: {
    inherit username;
    homeDirectory = (if lib.hasSuffix "darwin" system then "/Users/" else "/home/") + username;
  };
in
{
  ${name}.includes = [
    "${name}:user"
    "${name}:home"
  ];
  "${name}:user" =
    { host, user, ... }:
    if !(host ? class) then
      { }
    else
      let
        home = identity host.system user.userName;
        account = {
          name = home.username;
          home = home.homeDirectory;
        }
        // lib.optionalAttrs (host.class == "nixos") { isNormalUser = true; };
      in
      {
        homeManager = { inherit home; };
      }
      //
        lib.optionalAttrs
          (builtins.elem host.class [
            "nixos"
            "darwin"
          ])
          {
            "den:to-host".users.users.${user.userName} = account;
          };
  "${name}:home" = { home, ... }: { homeManager.home = identity home.system home.userName; };
}
