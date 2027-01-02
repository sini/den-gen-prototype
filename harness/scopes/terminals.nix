{
  denTest,
  inputs,
  lib,
  ...
}:
let
  cell =
    order:
    denTest (
      { den, config, ... }:
      let
        p = den.lib.policy;
        create =
          who: _:
          let
            host = {
              name = "new";
              hostName = "new";
              system = "x86_64-linux";
              class = "nixos";
              users = { };
              home-manager.enable = false;
              intoAttr = [
                "nixosConfigurations"
                "new"
              ];
              instantiate =
                args:
                inputs.nixpkgs.lib.nixosSystem (
                  args
                  // {
                    modules = args.modules ++ [ { networking.hostName = who; } ];
                  }
                );
            };
          in
          [
            (p.resolve.to "host" { inherit host; })
            (p.instantiate host)
          ];
      in
      {
        den.schema.flake-system.excludes = [ den.policies.system-to-os-outputs ];
        den.schema.flake.includes = map (k: den.policies.${k}) order;
        den.policies.alpha = create "first";
        den.policies.beta = create "second";
        expr = config.flake.nixosConfigurations.new.config.networking.hostName;
      }
      // (
        if builtins.length order == 1 then
          { expected = "first"; }
        else
          {
            expectedError = {
              type = "ThrownError";
              msg = "new.*alpha.*beta";
            };
          }
      )
    );
in
{
  flake.tests.terminals = {
    single = cell [ "alpha" ];
    both = cell [
      "alpha"
      "beta"
    ];
    reversed = cell [
      "beta"
      "alpha"
    ];
  };
}
