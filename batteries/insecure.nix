lib:
import ./package-policy.nix {
  inherit lib;
  field = "permittedInsecurePackages";
  option = "permittedInsecurePackages";
  predicate = false;
}
