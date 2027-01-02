# The 8 cells of the acceptance fixture, in the fixture's own text, through the entry point: its denTest module, nothing
# rewritten. One evaluation per cell; `expected` is the fixture's.
{ h, kernelPath ? h.root + "/core/kernel.nix" }:
let
  np = h.np;
  entry = import (h.root + "/entry.nix") {
    gen.lib.roster = h.r;
    nixpkgs = h.nixpkgsPath;
    inherit kernelPath;
  };
  inputs = {
    nixpkgs = {
      lib = np // { inherit (h) nixosSystem; };
      legacyPackages = np.genAttrs [ "x86_64-linux" ] h.pkgsFor;
    };
    home-manager = {
      lib = h.hmLib;
      nixosModules.home-manager = h.hmNixosModule;
    };
    self = { };
    den = entry;
  };
  tests = (np.evalModules {
    specialArgs = { inherit inputs; };
    modules = [
      entry.flakeModules.denTest
      (h.root + "/fixtures/den-v2-acceptance/representative.nix")
      { options.flake = np.mkOption { type = np.types.lazyAttrsOf np.types.raw; }; }
    ];
  }).config.flake.tests;
in
np.foldl' (a: b: a // b) { } (
  np.mapAttrsToList (_: np.mapAttrs' (n: v: np.nameValuePair (np.removePrefix "test-" n) { inherit (v) expr expected; })) tests
)
