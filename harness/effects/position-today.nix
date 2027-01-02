{ lib, denTest, ... }:
let
  view = igloo: builtins.filter (lib.hasPrefix "tag-") (builtins.attrNames igloo.environment.etc);
  run =
    name: fired:
    denTest (
      { den, igloo, ... }:
      let
        cases = import ./placement.nix {
          inherit lib;
          policy = den.lib.policy;
          read = lib.id;
        };
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects.igloo.includes = cases.${name}.${fired};
        expr = view igloo;
      }
    );
in
{
  flake.tests.placement = lib.genAttrs [ "yes" "no" "wrapped" "named" "literal" "disabled" ] (
    n: lib.genAttrs [ "static" "fired" ] (run n)
  );
  flake.tests.includeAt = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.policies.give = { host, user, ... }: [
        (den.lib.policy.include.at host { nixos.environment.etc.at.text = user.name; })
      ];
      den.schema.user.includes = [ den.policies.give ];
      expr = igloo.environment.etc.at.text;
    }
  );
}
