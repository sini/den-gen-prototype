# Imported by den-core's existing battery binding. The caller still checks name clashes.
{
  lib,
  A,
  aspects,
  classesDecl,
  channelsDecl ? { },
  batteryArgs ? { },
  ...
}:
let
  args = {
    inherit lib aspects;
    inherit (A) pathKey;
    classes = classesDecl;
    attributes = channelsDecl;
  }
  // batteryArgs;
  b = import ./default.nix (builtins.removeAttrs args [ "resolveAspect" ]);
  public = import ./registry.nix args;
  fixed = [
    "primary-user"
    "hostname"
    "mutual-provider"
    "user-aspects"
  ];
  keys = lib.genAttrs fixed (key: "den:batteries:${key}") // {
    define-user = "den:batteries:define-user";
    inputs' = "den:batteries:inputs'";
    self' = "den:batteries:self'";
  };
  argument =
    key:
    let
      prefix = keys.${key};
      parts = b.${key};
      branches = builtins.attrNames parts;
    in
    {
      ${prefix}.includes = map (part: "${prefix}:${part}") branches;
    }
    // lib.genAttrs' branches (part: lib.nameValuePair "${prefix}:${part}" parts.${part});
in
{
  batteryAspects =
    public.declarations
    // lib.genAttrs' fixed (key: lib.nameValuePair keys.${key} b.${key})
    // argument "inputs'"
    // argument "self'";
  batteries = keys // {
    inherit (b)
      userAspects
      user-shell
      tty-autologin
      vm-autologin
      unfree
      insecure
      import-tree
      forward
      ;
  };
  inherit public;
  inherit (b) effects;
}
