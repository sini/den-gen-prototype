{ denTest, lib, ... }:
let
  cell =
    mode:
    denTest (
      { den, ... }:
      let
        kind = if mode == "default" then "default" else "user";
        user = den.hosts.x86_64-linux.igloo.users.tux;
        ctx =
          lib.optionalAttrs (kind == "user") { inherit user; }
          // lib.optionalAttrs (mode == "other") { host = den.hosts.x86_64-linux.iceberg; };
        root = den.lib.resolveEntity kind ctx;
        mod = den.lib.aspects.resolve "nixos" root;
        fields =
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
          }).config.proof;
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.hosts.x86_64-linux.iceberg = { };
        den.aspects.tux = { host, user, ... }: {
          nixos.proof = [
            host.name
            user.name
          ];
        };
        den.default.nixos.proof = [ "default" ];
        expr = lib.sort builtins.lessThan fields;
        expected = [
          "default"
        ]
        ++ lib.optionals (kind == "user") [
          (if mode == "other" then "iceberg" else "igloo")
          "tux"
        ];
      }
    );
in
{
  flake.tests.explicit = lib.genAttrs [ "default" "same" "other" ] cell;
}
