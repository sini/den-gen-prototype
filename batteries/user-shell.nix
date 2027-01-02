shell:
let
  enabled.programs.${shell}.enable = true;
  os =
    user: darwin:
    { pkgs, ... }:
    let
      package = pkgs.${shell};
    in
    enabled
    // {
      users.users.${user.userName}.shell = package;
    }
    // (if darwin then { environment.shells = [ package ]; } else { });
in
{
  homeManager = enabled;
  includes = [ ({ host, user, ... }: { "den:to-host" = os user (host.class == "darwin"); }) ];
}
