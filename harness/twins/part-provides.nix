# What a part written in place provides, by the place it is written at. `expected` is Den's value.
{ denTest, lib, ... }:
let
  groups = igloo: lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "tw-") igloo.users.users.tux.extraGroups);
  marks = igloo: lib.sort lib.lessThan (builtins.filter (lib.hasPrefix "tw-") igloo.boot.kernelParams);
  cell =
    read: expected: mod:
    denTest (
      { den, igloo, ... }:
      {
        imports = [ (mod den) ];
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.user.classes = [ "user" ];
        expr = read igloo;
        inherit expected;
      }
    );
  group = n: { user.extraGroups = [ "tw-${n}" ]; };
  mark = n: { nixos.boot.kernelParams = [ "tw-${n}" ]; };
  toUsers = n: { provides.to-users = group n; };
  toHosts = n: { provides.to-hosts = mark n; };
in
{
  flake.tests.part-provides = {
    kind = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ (toUsers "a") ]; });
    kind-named = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ ({ name = "part"; } // toUsers "a") ]; });
    kind-reference = cell groups [ "tw-a" ] (den: { den.aspects.role = toUsers "a"; den.schema.host.includes = [ den.aspects.role ]; });
    kind-nested = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ { includes = [ (toUsers "a") ]; } ]; });
    kind-function = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ ({ host, ... }: toUsers "a") ]; });
    aspect = cell groups [ "tw-a" ] (_: { den.aspects.igloo.includes = [ (toUsers "a") ]; });
    aspect-named = cell groups [ "tw-a" ] (_: { den.aspects.igloo.includes = [ ({ name = "part"; } // toUsers "a") ]; });
    aspect-function = cell groups [ "tw-a" ] (_: { den.aspects.igloo.includes = [ ({ host, ... }: toUsers "a") ]; });
    role = cell groups [ "tw-a" ] (den: { den.aspects.role.includes = [ (toUsers "a") ]; den.aspects.igloo.includes = [ den.aspects.role ]; });
    default = cell groups [ "tw-a" ] (_: { den.default.includes = [ (toUsers "a") ]; });
    by-name = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ { provides.tux = group "a"; } ]; });
    underscore = cell groups [ "tw-a" ] (_: { den.schema.host.includes = [ { _.to-users = group "a"; } ]; });
    user-kind = cell marks [ "tw-a" ] (den: { den.schema.host.includes = [ den.batteries.mutual-provider ]; den.schema.user.includes = [ (toHosts "a") ]; });
    user-aspect = cell marks [ "tw-a" ] (den: { den.schema.host.includes = [ den.batteries.mutual-provider ]; den.aspects.tux.includes = [ (toHosts "a") ]; });
    # behind a function: what it returned, a part of that, and an aspect it includes
    function-part = cell groups [ "tw-a" ] (_: { den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ (toUsers "a") ]; }) ]; });
    function-reference = cell groups [ "tw-a" ] (den: { den.aspects.giver = toUsers "a"; den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ den.aspects.giver ]; }) ]; });
    function-reference-deep = cell groups [ "tw-a" ] (den: { den.aspects.giver = toUsers "a"; den.aspects.role.includes = [ den.aspects.giver ]; den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ den.aspects.role ]; }) ]; });
    function-reference-function = cell groups [ "tw-a" ] (den: { den.aspects.giver = { host, ... }: toUsers "a"; den.aspects.igloo.includes = [ ({ host, ... }: { includes = [ den.aspects.giver ]; }) ]; });
    role-function = cell groups [ "tw-a" ] (den: { den.aspects.role = { host, ... }: toUsers "a"; den.aspects.igloo.includes = [ den.aspects.role ]; });
    role-function-reference = cell groups [ "tw-a" ] (den: { den.aspects.giver = toUsers "a"; den.aspects.role = { host, ... }: { includes = [ den.aspects.giver ]; }; den.aspects.igloo.includes = [ den.aspects.role ]; });
    own-function = cell groups [ "tw-a" ] (_: { den.aspects.igloo = { host, ... }: toUsers "a"; });
    own-function-part = cell groups [ "tw-a" ] (_: { den.aspects.igloo = { host, ... }: { includes = [ (toUsers "a") ]; }; });
    own-function-reference = cell groups [ "tw-a" ] (den: { den.aspects.giver = toUsers "a"; den.aspects.igloo = { host, ... }: { includes = [ den.aspects.giver ]; }; });
    condition = cell groups [ "tw-a" ] (_: { den.aspects.igloo.includes = [ ({ host, ... }: lib.optionalAttrs (host.name == "igloo") (toUsers "a")) ]; });
    values = cell groups [ "tw-igloo-tux" ] (_: { den.aspects.igloo.includes = [ ({ host, ... }: { provides.to-users = { user, ... }: group "${host.name}-${user.name}"; }) ]; });
    user-function = cell marks [ "tw-a" ] (den: { den.schema.host.includes = [ den.batteries.mutual-provider ]; den.aspects.tux.includes = [ ({ user, ... }: toHosts "a") ]; });
    user-function-reference = cell marks [ "tw-a" ] (den: { den.schema.host.includes = [ den.batteries.mutual-provider ]; den.aspects.giver = toHosts "a"; den.aspects.tux.includes = [ ({ user, ... }: { includes = [ den.aspects.giver ]; }) ]; });
    kind-function-reference = cell groups [ "tw-a" ] (den: { den.aspects.giver = toUsers "a"; den.schema.host.includes = [ ({ host, ... }: { includes = [ den.aspects.giver ]; }) ]; });
  };
}
