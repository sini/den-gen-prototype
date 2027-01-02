{den}:
let
  inherit (import ./den-harness.nix den [ ]) lib;
  poison = { host, user ? null, ... }: throw "unexpected demand";
  other = { host, user ? null, ... }: throw "other";
  generated = map (x: { host, user ? null, ... }: x) [1 2];
  position = a: builtins.mapAttrs (k: _: builtins.unsafeGetAttrPos k a) a;
  observe = f: {
    native = builtins.isFunction f;
    args = lib.functionArgs f;
    positions = position (lib.functionArgs f);
    builtin = if builtins.isFunction f then position (builtins.functionArgs f) else null;
  };
in {
  control = position { host = throw "read"; };
  inherit (builtins.mapAttrs (_: observe) {
    direct = poison;
    inherit other;
    fixed = lib.fix (_: poison);
    set = lib.setFunctionArgs (x: poison x) (builtins.functionArgs poison);
    setLiteral = lib.setFunctionArgs (x: poison x) {host = false;user = true;};
    unnamed = _: throw "read";
  }) direct other fixed set setLiteral unnamed;
  loop = map observe generated;
  values = map (f: f {host={};}) generated;
}
