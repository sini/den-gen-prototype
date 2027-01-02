args:
import ./environment.nix (
  args
  // {
    class = "maid";
    option = "nix-maid";
    input = "nix-maid";
    systems = [ "nixos" ];
    target = name: [
      "users"
      "users"
      name
      "maid"
    ];
  }
)
