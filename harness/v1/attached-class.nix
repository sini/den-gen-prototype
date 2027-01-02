{
  proto,
  denSrc ? null,
}:
let
  fl = builtins.getFlake "path:${toString proto}";
  lib = fl.inputs.nixpkgs.lib;
  nixpkgsInput = {
    inherit lib;
    legacyPackages = fl.inputs.nixpkgs.legacyPackages;
  };
  nativeEntry = import (proto + "/entry.nix") {
    inherit (fl.inputs) gen;
    nixpkgs = nixpkgsInput;
  };
  denMain = import ((if denSrc != null then denSrc else fl.inputs.den-main) + "/nix");

  smugHostMod =
    { lib, ... }:
    {
      options.smug.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submoduleWith {
            modules = [
              { config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; }
            ];
          }
        );
        default = { };
      };
    };

  run =
    denInput:
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = denInput;
          self = { };
        };
        modules = [
          denInput.flakeModule
          (
            { den, ... }:
            let
              p = den.lib.policy;
              hostPol =
                { host, ... }:
                map (
                  user:
                  p.resolve.withIncludes [
                    (p.mkPolicy "smug-route" (
                      { host, user, ... }:
                      [
                        (p.route {
                          fromClass = "smug";
                          intoClass = host.class;
                          path = [
                            "smug"
                            "users"
                            user.userName
                          ];
                          receiver = host;
                        })
                      ]
                    ))
                    { smug.FROM_SCHEMA = "yes"; }
                  ] { inherit user; }
                ) (lib.attrValues host.users)
                ++ [
                  (p.provide {
                    class = host.class;
                    module = smugHostMod;
                  })
                ];
            in
            {
              den.classes.smug.description = "custom home env class";
              den.schema.host.includes = [ (p.mkPolicy "host-to-smug" hostPol) ];
              den.hosts.x86_64-linux.igloo.users.tux.classes = [ "smug" ];
              den.aspects.tux.smug.FROM = "tux";
              den.default.nixos.system.stateVersion = "25.11";
              den.migrations.user-host-content.acknowledged = true;
            }
          )
        ];
      };
      igloo = ev.config.flake.nixosConfigurations.igloo.config;
    in
    {
      from = igloo.smug.users.tux.FROM or "<missing>";
      fromSchema = igloo.smug.users.tux.FROM_SCHEMA or "<missing>";
    };
in
{
  den = run denMain;
  nativeTry = builtins.tryEval (builtins.deepSeq (run nativeEntry) (run nativeEntry));
  native = run nativeEntry;
}
