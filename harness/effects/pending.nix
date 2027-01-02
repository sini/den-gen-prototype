{ h }:
let
  lib = h.np;
  policy = (import ../../core/effects.nix).policy;
  defs = value: [
    {
      file = "<waiting>";
      inherit value;
    }
  ];
  run =
    cycle:
    import ../../core/kernel.nix {
      inherit lib;
      gen = h.r;
      registries.hosts = defs {
        x86_64-linux.igloo.instantiate =
          args:
          lib.evalModules {
            modules = args.modules ++ [
              { config._module.freeformType = lib.types.lazyAttrsOf lib.types.anything; }
            ];
          };
      };
      aspects = defs { igloo.nixos.ok = true; };
      policiesDecl.wait =
        { ready, ... }: if cycle then [ (policy.resolve { ready = "yes"; }) ] else throw "SCOPE-ABSENT";
      policyAt.host = [ "wait" ];
      policyBindsDecl = lib.optionalAttrs cycle { wait = [ "ready" ]; };
    };
  read = cycle: (run cycle).outputs.nixosConfigurations.igloo.config.ok;
in
{
  trace = {
    expr = (run false).graph.effects.pending."host/x86_64-linux/igloo";
    expected = [
      {
        name = "wait";
        needs = [ "ready" ];
      }
    ];
  };
  opaque = {
    expr = read false;
    expected = true;
  };
  cycle = {
    expr = read true;
    expectedError = {
      type = "ThrownError";
      msg = "den: policy `wait` at igloo requires its own binding `ready`";
    };
  };
}
