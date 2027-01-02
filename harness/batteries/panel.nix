args:
let
  pair =
    row:
    row
    // {
      equal = row.forward.native == row.forward.today && row.reversed.native == row.reversed.today;
      stable = row.forward == row.reversed;
    };
  both = cells: builtins.mapAttrs (_: pair) cells;
in
{
  surface = import ./surface.nix args;
  keep = import ./keep.nix args;
  standard = import ./score.nix args;
  extended = both (import ./extended.nix args);
  nested = both (import ./nested.nix args);
  standalone = both (import ./standalone.nix args);
  routes = both (import ./routes.nix args);
}
