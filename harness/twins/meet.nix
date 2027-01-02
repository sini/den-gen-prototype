# Where two values of one place are compared: inside one entity's run, or between entities that meet in one host.
{ denTest, lib, ... }:
let
  kp = v: { boot.kernelParams = [ "tw-${v}" ]; };
  ours = igloo: lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "tw-") igloo.boot.kernelParams);
  unread = v: {
    name = "unread";
    nixos = kp "ok";
    homeManager.home.sessionVariables.HOME = "ok";
    darwin.environment.variables.UNREAD = throw v;
  };
  differ = v: {
    name = "same";
    nixos = kp "ok";
    homeManager.home.sessionVariables.HOME = "ok";
    darwin.environment.variables.UNREAD = v;
  };
  cell =
    of: aspects: read: expected:
    denTest (
      args@{ den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.hosts.x86_64-linux.igloo.users.pol = { };
        den.hosts.x86_64-linux.iceberg.users.tux = { };
        den.schema.host.includes = [ den.batteries.user-aspects ];
        den.aspects = {
          a.includes = [ (of "a") ];
          b.includes = [ (of "b") ];
        }
        // builtins.mapAttrs (_: ns: { includes = map (n: den.aspects.${n}) ns; }) aspects;
        expr = read args;
        inherit expected;
      }
    );
  host = { igloo, ... }: ours igloo;
  home = { igloo, ... }: igloo.home-manager.users.tux.home.sessionVariables.HOME;
in
{
  flake.tests.meet = {
    # Den fails in `host-user-unread` (a), `users-unread`, `users-unread-home` and `user-both-unread-home` (b): the values meet, and only
    # the failing class can tell them apart. The core fails there too. In `other-host-unread` Den fails with `a`, for what only
    # iceberg brings; the core serves igloo
    host-user-unread = cell unread { igloo = [ "a" ]; tux = [ "b" ]; } host [ "tw-ok" "tw-ok" ];
    host-user-differ = cell differ { igloo = [ "a" ]; tux = [ "b" ]; } host [ "tw-ok" "tw-ok" ];
    users-unread = cell unread { tux = [ "a" ]; pol = [ "b" ]; } host [ "tw-ok" "tw-ok" ];
    users-differ = cell differ { tux = [ "a" ]; pol = [ "b" ]; } host [ "tw-ok" "tw-ok" ];
    users-same = cell differ { tux = [ "a" ]; pol = [ "a" ]; } host [ "tw-ok" ];
    users-unread-home = cell unread { tux = [ "a" ]; pol = [ "b" ]; } home "ok";
    user-both-unread-home = cell unread { tux = [ "a" "b" ]; } home "ok";
    other-host-unread = cell unread { igloo = [ "a" ]; iceberg = [ "b" ]; } host [ "tw-ok" ];
  };
}
