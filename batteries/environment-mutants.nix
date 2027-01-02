# Apply each replacement once in its own clean tree. A thrown evaluation is not a value difference.
{
  login = {
    file = "batteries/class-routes.nix";
    from = "(record k).userName";
    to = "(record k).name";
    different = [
      "hjem"
      "maid"
    ];
  };
  primary = {
    file = "batteries/primary-user.nix";
    from = "wsl.defaultUser = user.userName";
    to = "wsl.defaultUser = user.name";
    different = [ "wsl" ];
  };
}
