# Real Home Manager + `osConfig` + `mainModule` (O01c) example through `entry.nix` -> `core/kernel.nix`.
# Exercises:
#   1. Embedded Home Manager inside a NixOS host (`nixosConfigurations.igloo`)
#   2. Standalone home with declared host receiving `osConfig` (`homeConfigurations."tux@igloo"`)
#   3. Standalone hostless home (`homeConfigurations.alice`)
#   4. Manual builds from `den.hosts.<sys>.<host>.mainModule` and `den.homes.<sys>.<home>.mainModule`
#      compared by `drvPath` against the flake outputs.
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    home-manager = {
      url = "github:nix-community/home-manager/9a4b494b1aa1b93d8edf167f46dc8e0c0011280c";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    den.url = "path:../..";
  };

  outputs =
    inputs:
    (inputs.nixpkgs.lib.evalModules {
      modules = [ ./modules/den.nix ];
      specialArgs = { inherit inputs; };
    }).config.flake;
}
