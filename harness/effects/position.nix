{
  gen,
  lib,
  kernel,
}:
let
  free.config._module.freeformType = lib.types.lazyAttrsOf lib.types.anything;
  instantiate = args: lib.evalModules { modules = args.modules ++ [ free ]; };
  one =
    includes:
    import kernel {
      inherit gen lib;
      registries.hosts = [
        {
          file = "hosts";
          value.x86_64-linux.igloo = { inherit instantiate; };
        }
      ];
      aspects = [
        {
          file = "aspects";
          value.igloo = { inherit includes; };
        }
      ];
    };
  read =
    xs:
    let
      tags = builtins.attrNames (one xs).outputs.nixosConfigurations.igloo.config.environment.etc;
      r = builtins.tryEval (builtins.deepSeq tags tags);
    in
    if r.success then tags else "REFUSED";
in
import ./placement.nix {
  inherit lib read;
  policy = (one [ ]).policy;
}
