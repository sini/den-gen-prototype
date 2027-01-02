# Real nix-darwin (`O01b`) + embedded Home Manager + `mainModule` (`O01c`) example evaluated on Linux.
# Proves `darwinConfigurations.apple` evaluates to a real darwin system `drvPath` through `entry.nix`
# -> `core/kernel.nix` (`gen-delivery.realize` + `gen-bind.crossing.mkHostedTerminal`), and that
# building `apple` by hand via `appleHost.mainModule` produces the exact same `drvPath`.
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    darwin = {
      url = "github:nix-darwin/nix-darwin/6a7fdcd5839ec8b135821179eea3b58092171bcf";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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
