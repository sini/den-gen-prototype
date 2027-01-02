{ denTest, lib, ... }:
let
  read =
    flags:
    denTest (
      { den, igloo, ... }:
      let
        q = import ./requests.nix (
          flags
          // {
            inherit lib;
            inherit (den.lib) policy;
          }
        );
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux.userName = "login";
        den.policies = q.policies;
        den.schema.user.includes = map (n: den.policies.${n}) q.user;
        den.schema.host.includes = map (n: den.policies.${n}) q.host;
        den.aspects.igloo.nixos = q.module;
        expr = q.view igloo;
        expected = {
          tags = [
            22
            443
          ];
          login = "login";
          networks = "lan-igloo";
        };
      }
    );
in
{
  flake.tests.effects = {
    forward = read { };
    reverse = read { reverse = true; };
    renamed = read { rename = true; };
  };
}
