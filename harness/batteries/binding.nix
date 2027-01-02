{ h, ... }:
let
  lib = h.np;
  args = h.genArgs // {
    inherit lib;
    aspects = { };
    classesDecl = { };
    batteryArgs.withSystem =
      platform: f:
      f {
        inputs'.source = platform;
        self'.target = platform;
      };
  };
  bound = import ../../batteries/bind.nix args;
  d = bound.batteryAspects;
  keys = bound.batteries;
  reach = key: map (k: d.${k}) d.${keys.${key}}.includes;
  host = {
    system = "aarch64-darwin";
    class = "darwin";
    name = "box";
  };
  call =
    key:
    builtins.head (
      map (part: part { inherit host; }) (
        builtins.filter (p: (builtins.functionArgs p) == { host = false; }) (reach key)
      )
    );
in
{
  inherit (keys) define-user user-aspects;
  namedAccount = builtins.length (reach "define-user");
  inputs = (builtins.head (call "inputs'").darwin.imports)._module.args.inputs'.source;
  self = (builtins.head (call "self'").darwin.imports)._module.args.self'.target;
}
