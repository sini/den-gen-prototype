args:
import ./environment.nix (
  args
  // {
    class = "hjem";
    option = "hjem";
    input = "hjem";
    target = name: [
      "hjem"
      "users"
      name
    ];
  }
)
