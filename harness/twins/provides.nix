# What an aspect's `provides` gives whom, by key and by who includes the aspect. `expected` is what Den reads.
{ denTest, lib, ... }:
let
  etc = igloo: lib.filter (lib.hasPrefix "p-") (builtins.attrNames igloo.environment.etc);
  vars = hm: builtins.attrNames (lib.filterAttrs (n: _: lib.hasPrefix "P_" n) hm.home.sessionVariables);
  give = n: { nixos.environment.etc."p-${n}".text = "x"; homeManager.home.sessionVariables."P_${n}" = "x"; };
  cell =
    {
      battery ? true,
      aspects,
    }:
    expected:
    denTest (
      { den, igloo, tuxHm, ... }:
      {
        den.internal.transitionDefaults = lib.mkForce false;
        den.default.homeManager.home.stateVersion = "25.11";
        den.schema.host.includes = lib.optional battery den.batteries.mutual-provider;
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects = aspects den;
        expr = { host = etc igloo; user = vars tuxHm; };
        inherit expected;
      }
    );
  all = {
    to-hosts = give "to-hosts";
    to-users = give "to-users";
    igloo = give "igloo";
    tux = give "tux";
  };
in
{
  flake.tests.provides = {
    host-role = cell { aspects = den: { role.provides = all; igloo.includes = [ den.aspects.role ]; }; } {
      host = [ "p-igloo" "p-to-hosts" "p-to-users" "p-tux" ];
      user = [ "P_igloo" "P_to-hosts" "P_to-users" "P_tux" ];
    };
    host-role-no-battery = cell { battery = false; aspects = den: { role.provides = all; igloo.includes = [ den.aspects.role ]; }; } {
      host = [ "p-to-users" "p-tux" ];
      user = [ "P_igloo" "P_to-hosts" "P_to-users" "P_tux" ];
    };
    user-role = cell { aspects = den: { role.provides = all; tux.includes = [ den.aspects.role ]; }; } {
      host = [ "p-igloo" "p-to-hosts" ];
      user = [ "P_igloo" "P_to-hosts" "P_to-users" "P_tux" ];
    };
    host-own = cell { aspects = _: { igloo.provides = all; }; } {
      host = [ "p-igloo" "p-to-hosts" "p-to-users" "p-tux" ];
      user = [ "P_to-hosts" "P_to-users" "P_tux" ];
    };
    user-own = cell { aspects = _: { tux.provides = all; }; } {
      host = [ "p-igloo" "p-to-hosts" ];
      user = [ "P_igloo" "P_to-hosts" "P_to-users" "P_tux" ];
    };
    own-name = cell { battery = false; aspects = den: { role.provides.role = give "role"; igloo.includes = [ den.aspects.role ]; }; } { host = [ "p-role" ]; user = [ ]; };
    nested = cell { aspects = den: { b.provides.to-hosts = give "b"; a.provides.to-users.includes = [ den.aspects.b ]; igloo.includes = [ den.aspects.a ]; }; } { host = [ "p-b" ]; user = [ "P_b" ]; };
    attribute = denTest (
      { den, igloo, tuxHm, ... }:
      {
        den.schema.host.includes = [ den.batteries.mutual-provider ];
        den.default.homeManager.home.stateVersion = "25.11";
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.attributes.q.description = "q";
        den.aspects.igloo = { q = 1; nixos = { q, ... }: { environment.etc.q.text = builtins.toJSON q; }; };
        den.aspects.tux = { q = 3; provides.to-hosts.q = 2; homeManager = { q, ... }: { home.sessionVariables.Q = builtins.toJSON (lib.sort lib.lessThan q); }; };
        expr = [ igloo.environment.etc.q.text tuxHm.home.sessionVariables.Q ];
        expected = [ "[1]" "[2,3]" ];
      }
    );
    home = denTest (
      { den, config, ... }:
      {
        den.default.homeManager.home.stateVersion = "25.11";
        den.default.includes = [ den.batteries.define-user ];
        den.homes.x86_64-linux."tux@igloo" = { };
        den.aspects.role.provides = all;
        den.aspects.tux.includes = [ den.aspects.role ];
        expr = vars config.flake.homeConfigurations."tux@igloo".config;
        expected = [ "P_igloo" "P_to-hosts" "P_to-users" "P_tux" ];
      }
    );
  };
}
