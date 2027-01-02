{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, ... }:
      let
        host = den.hosts.x86_64-linux.igloo;
        tree = den.lib.resolveEntity "host" { inherit host; };
        mod = den.lib.aspects.resolve "nixos" tree;
        cfg =
          (lib.evalModules {
            modules = [
              mod
              {
                options.proof = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
                config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
              }
            ];
          }).config;
      in
      {
        den.hosts.x86_64-linux.igloo =
          lib.optionalAttrs (mode == "nested") { aspect = den.aspects.role.child; }
          // lib.optionalAttrs (mode == "excluded") {
            includes = [ den.aspects.mark ];
            excludes = [ den.aspects.mark ];
          };
        den.aspects.mark.nixos.proof = [ "mark" ];
        den.aspects.role.child = { host, ... }: { nixos.proof = [ host.name ]; };
        den.aspects.igloo =
          if mode == "fn" then
            ({ host, ... }: { nixos.proof = [ host.name ]; })
          else
            { nixos.proof = [ "base" ]; };
        expr = cfg.proof;
        expected =
          if
            builtins.elem mode [
              "nested"
              "fn"
            ]
          then
            [ "igloo" ]
          else
            [ "base" ];
      }
    );
in
{
  flake.tests.bound-entity = {
    missing = denTest (
      { den, ... }: {
        expr = builtins.length (den.lib.aspects.resolve "nixos" (den.lib.resolveEntity "host" { })).imports;
        expectedError = {
          type = "ThrownError";
          msg = "resolveEntity .* needs a .* binding";
        };
      }
    );
  }
  // lib.genAttrs [ "plain" "fn" "nested" "excluded" ] cell;
}
