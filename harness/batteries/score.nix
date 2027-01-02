args:
let
  cases = import ./default.nix args;
  compare =
    pair:
    builtins.filter (key: pair.native.${key} != pair.today.${key}) (builtins.attrNames pair.today);
  score =
    name: pair:
    let
      other = cases.reversed.${name};
    in
    {
      inherit (pair) native today;
      different = compare pair;
      reversed = compare other;
      sameOrder = pair == other;
    };
in
builtins.mapAttrs score cases.forward
