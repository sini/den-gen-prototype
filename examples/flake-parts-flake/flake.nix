# Real `flake-parts.lib.mkFlake` consumer calling `core/kernel.nix` through `entry.nix`:
# imports `inputs.den.flakeModule`, derives `systems` from `den.systems`, and publishes
# `nixosConfigurations.igloo` (one host, one user).
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    flake-parts.url = "github:hercules-ci/flake-parts/ea2630b7470978622c7689a1ff75d2b389175399";
    den.url = "path:../..";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.den.flakeModule
        ./modules/den.nix
      ];
    };
}
