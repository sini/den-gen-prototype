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
    denInput: mode:
    let
      nested = builtins.elem mode [
        "dynamic"
        "nested"
        "adapter"
        "eval"
      ];
      spec = {
        each = [ "m" ];
        fromClass = _: "customMap";
        intoClass = _: "nixos";
        intoPath =
          _:
          if mode == "dynamic" then
            ({ options, ... }: if options ? destination then [ "destination" ] else [ "bad" ])
          else
            lib.optional nested "destination";
      }
      // {
        map.mapModule = _: m: {
          imports = [ m ];
          extra = "mapped";
        };
        guarded = {
          guard = { options, ... }: options ? extra;
          mapModule = _: m: {
            imports = [
              m
              { extra = "mapped"; }
            ];
          };
        };
        guard.guard = _: false;
        top.adaptArgs = _: { gift = "top"; };
        nested.adaptArgs = _: { gift = "nested"; };
        adapter.adapterModule = _: {
          options.extra = lib.mkOption {
            type = lib.types.str;
            default = "adapter";
          };
        };
        dynamic = { };
        eval.evalConfig = true;
        aspect.fromAspect = _: { customMap.mark = "alternate"; };
        ctx = {
          fromAspect = _: { includes = [ ({ host, ... }: { customMap.mark = host.name; }) ]; };
          fromCtx = _: { host.name = "other"; };
        };
      }
      .${mode};
      result = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = denInput;
          self = { };
        };
        modules = [
          denInput.flakeModule
          ({ den, ... }: {
            den.hosts.x86_64-linux.igloo = { };
            den.classes.customMap.description = "source";
            den.default.nixos = {
              options = {
                mark = lib.mkOption {
                  type = lib.types.str;
                  default = "-";
                };
                extra = lib.mkOption {
                  type = lib.types.str;
                  default = "-";
                };
                destination = lib.mkOption {
                  type = lib.types.lazyAttrsOf lib.types.str;
                  default = { };
                };
              };
              config.system.stateVersion = "25.11";
            };
            den.aspects.igloo = {
              includes = [ (den.batteries.forward spec) ];
            }
            //
              lib.optionalAttrs
                (
                  !(builtins.elem mode [
                    "aspect"
                    "ctx"
                  ])
                )
                {
                  customMap =
                    if
                      builtins.elem mode [
                        "top"
                        "nested"
                      ]
                    then
                      ({ gift, ... }: { mark = gift; })
                    else if mode == "eval" then
                      {
                        options.mark = lib.mkOption {
                          type = lib.types.str;
                          default = "evaluated";
                        };
                      }
                    else
                      { mark = "source"; };
                };
          })
        ];
      };
      c = result.config.flake.nixosConfigurations.igloo.config;
    in
    if nested then
      [
        (c.destination.mark or "-")
        (c.destination.extra or "-")
      ]
    else
      [
        c.mark
        c.extra
      ];
in
{
  den = read denMain;
  native = read nativeEntry;
}
