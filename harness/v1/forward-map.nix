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

  baseMod =
    { lib, ... }:
    {
      den.classes.customMap.description = "mapped";
      den.hosts.x86_64-linux.igloo = { };
      den.default.nixos = {
        options.mappedVal = lib.mkOption {
          type = lib.types.str;
          default = "<none>";
        };
        config.system.stateVersion = "25.11";
      };
      den.aspects.igloo.customMap.environment.etc.fwdMap.text = "from-map";
    };

  runDen =
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = denMain;
          self = { };
        };
        modules = [
          denMain.flakeModule
          baseMod
          (
            { den, ... }:
            {
              den.aspects.igloo.includes = [
                (den.lib.forward.forwardItem {
                  item = "m";
                  fromClass = _: "customMap";
                  intoClass = _: "nixos";
                  intoPath = _: [ ];
                  guard = { options, ... }: options ? mappedVal;
                  mapModule = _: mod: {
                    imports = [
                      mod
                      { mappedVal = "wrapped"; }
                    ];
                  };
                })
              ];
            }
          )
        ];
      };
      igloo = ev.config.flake.nixosConfigurations.igloo.config;
    in
    {
      fwdMap = igloo.environment.etc.fwdMap.text or "<missing>";
      mappedVal = igloo.mappedVal;
    };

  runNative =
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = nativeEntry;
          self = { };
        };
        modules = [
          nativeEntry.flakeModule
          baseMod
          (
            { den, ... }:
            let
              fwd = import (proto + "/batteries/forward.nix") {
                inherit lib;
                policy = den.lib.policy;
                classes = den.classes;
              };
              res = fwd {
                each = [ "m" ];
                fromClass = _: "customMap";
                intoClass = _: "nixos";
                intoPath = _: [ ];
                guard = { options, ... }: options ? mappedVal;
                mapModule = _: mod: {
                  imports = [
                    mod
                    { mappedVal = "wrapped"; }
                  ];
                };
              };
            in
            {
              den.aspects.igloo.includes = [
                (den.lib.policy.mkPolicy "fwd-map" res.effects)
              ];
            }
          )
        ];
      };
      igloo = ev.config.flake.nixosConfigurations.igloo.config;
    in
    {
      fwdMap = igloo.environment.etc.fwdMap.text or "<missing>";
      mappedVal = igloo.mappedVal;
    };
in
{
  den = runDen;
  native = runNative;
}
