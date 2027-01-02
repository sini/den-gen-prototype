{
  lib,
  field,
  option,
  predicate,
}:
let
  # Hosts and nested homes can collect names independently, but a shared package set has one owner.
  builder =
    {
      config,
      osConfig ? { },
      ...
    }:
    let
      shared = config.submoduleSupport.enable or false && osConfig.home-manager.useGlobalPkgs or false;
      names = config.${field}.packages;
    in
    {
      options.${field}.packages = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      config.nixpkgs = lib.mkIf (names != [ ] && !shared) {
        config.${option} = (if predicate then pkg: builtins.elem (lib.getName pkg) names else names);
      };
    };
  declaration = {
    key = "den/${field}/builder";
    imports = [ builder ];
  };
  at = names: {
    # one module however it reaches an evaluation
    key = "den/${field}/${builtins.toJSON names}";
    imports = [ declaration ];
    ${field}.packages = names;
  };
in
{
  inherit builder;
  aspect =
    names:
    if !(builtins.isList names && builtins.all builtins.isString names) then
      throw "den: a battery argument list must be a list of strings"
    else
      {
        nixos = at names;
        darwin = at names;
        homeManager = at names;
        "den:to-host" = at names;
      };
}
