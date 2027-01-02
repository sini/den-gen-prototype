lib:
import ./package-policy.nix {
  inherit lib;
  field = "unfree";
  option = "allowUnfreePredicate";
  predicate = true;
}
