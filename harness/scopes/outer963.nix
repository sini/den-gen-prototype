{ denTest, lib, ... }:
let
  t =
    order:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        open = n: p.resolve.to "team" { team.name = n; };
      in
      {
        den.schema.flake-system.excludes = lib.optional (
          !(builtins.elem "declared" order)
        ) den.policies.system-to-os-outputs;
        den.hosts.x86_64-linux = lib.optionalAttrs (builtins.elem "declared" order) {
          original.intoAttr = [
            "nixosConfigurations"
            "fresh"
          ];
        };
        den.schema.flake.includes = [ den.policies.top ];
        den.schema.team.isEntity = true;
        den.schema.team.includes = [ den.policies.instantiateHere ];
        den.policies.top = _: map open order;
        den.policies.instantiateHere =
          { team, ... }:
          let
            host = {
              name = "fresh";
              users = { };
              system = "x86_64-linux";
              class = "nixos";
              hostName = "fresh";
              home-manager.enable = false;
              intoAttr = [
                "nixosConfigurations"
                "fresh"
              ];
              instantiate = _: { config.probe = team.name; };
            };
          in
          [
            (p.resolve.to "host" {
              host = if team.name == "split" then removeAttrs host [ "instantiate" ] else host;
            })
            (p.instantiate host)
          ];
        expr = config.flake.nixosConfigurations.fresh.config.probe;
      }
      // (
        if builtins.length order == 1 && order != [ "declared" ] then
          { expected = builtins.head order; }
        else
          {
            expectedError = {
              type = "ThrownError";
              msg = "den: .*multiple realization requests.*";
            };
          }
      )
    );
in
{
  flake.tests.outer963 = {
    declared = t [ "declared" ];
    one = t [ "one" ];
    two = t [ "two" ];
    both = t [
      "one"
      "two"
    ];
    rev = t [
      "two"
      "one"
    ];
    triple = t [
      "one"
      "two"
      "three"
    ];
    mixed = t [
      "one"
      "split"
    ];
  };
}
