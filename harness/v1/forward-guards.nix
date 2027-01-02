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
  read =
    input:
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = input;
          self = { };
        };
        modules = [
          input.flakeModule
          ({ den, ... }: {
            den.classes.source.description = "source";
            den.hosts.x86_64-linux = {
              north = { };
              south = { };
            };
            den.default.nixos = {
              options.dest = lib.mkOption {
                type = lib.types.attrsOf (lib.types.attrsOf lib.types.str);
                default = { };
              };
              config.system.stateVersion = "25.11";
            };
            den.schema.host.includes = [
              (den.batteries.forward {
                each = [ "one" ];
                fromClass = _: "source";
                intoClass = _: "nixos";
                intoPath = _: { target, ... }: [
                  "dest"
                  target
                ];
              })
            ];
            den.aspects = lib.genAttrs [ "north" "south" ] (n: {
              nixos._module.args.target = n;
              source.value = n;
            });
          })
        ];
      };
    in
    map (n: ev.config.flake.nixosConfigurations.${n}.config.dest) [
      "north"
      "south"
    ];
in
{
  den = read denMain;
  native = read nativeEntry;
}
