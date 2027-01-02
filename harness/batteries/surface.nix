# Class-independent comparisons. Keep the original values for inspecting any mismatch.
args:
let
  compare = pair: pair // { equal = pair.native == pair.today; };
in
{
  catalog = compare (import ./catalog.nix args);
  options = builtins.mapAttrs (_: compare) (import ./options.nix args);
  policies = builtins.mapAttrs (_: compare) (import ./policies.nix args);
  forward = builtins.mapAttrs (_: compare) (import ./forward.nix args);
}
