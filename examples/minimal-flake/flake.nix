# Smallest flake whose `nixosConfigurations.igloo` comes from `core/kernel.nix` through `entry.nix`:
# one NixOS host (`igloo`), one user (`tux`), using Den today's `templates/minimal` shape.
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    den.url = "path:../..";
  };

  outputs =
    inputs:
    (inputs.nixpkgs.lib.evalModules {
      modules = [ ./modules/den.nix ];
      specialArgs = { inherit inputs; };
    }).config.flake;
}
