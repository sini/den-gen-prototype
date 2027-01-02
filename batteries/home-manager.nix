args:
let
  target = name: [
    "home-manager"
    "users"
    name
  ];
in
import ./environment.nix (
  args
  // {
    class = "homeManager";
    option = "home-manager";
    input = "home-manager";
    moduleKey = "home-manager";
    inherit target;
  }
)
// {
  parentArg = "osConfig";
  parentPath = target;
}
