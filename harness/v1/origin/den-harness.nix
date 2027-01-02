# Den's own CI modules without a flake: the inputs come from Den's CI lock, read from the store by their locked hashes (all were present; nothing is fetched).
# `import ./den-harness.nix ./den-today [ files under templates/ci/modules ]` = config.flake.tests of exactly those files plus the test support.
den: files:
let
  lock = (builtins.fromJSON (builtins.readFile (den + "/templates/ci/flake.lock"))).nodes;
  src = n: builtins.fetchTarball ({ url = "https://invalid.invalid/${n}"; sha256 = lock.${n}.locked.narHash; name = "source"; });
  call = p: extra: let self = (import (p + "/flake.nix")).outputs ({ self = self // { outPath = "${p}"; }; } // extra); in self // { outPath = "${p}"; };
  nixpkgs = call (src "nixpkgs") { }; inherit (nixpkgs) lib;
  home-manager = call (src "home-manager") { inherit nixpkgs; }; darwin = call (src "darwin") { inherit nixpkgs; };
  import-tree = import (src "import-tree_2");
  roster = import (src "gen") { };
  inputs = {
    inherit nixpkgs home-manager darwin import-tree provider; den = import (den + "/nix") // { outPath = "${toString den}"; };
    gen.lib.roster = roster; nix-effects.lib = import (src "nix-effects") { inherit lib; };
  };
  # The provider flake, evaluated as its own flake.nix does.
  provider = (lib.evalModules { modules = [ (den + "/templates/ci/provider/modules/den.nix") ]; specialArgs.inputs = { inherit (inputs) nixpkgs import-tree den gen nix-effects; }; }).config.flake;
in {
  inherit inputs lib;
  tests = (lib.evalModules { specialArgs = { inherit inputs; }; modules = map (f: if builtins.isPath f then f else den + "/templates/ci/modules/${f}") ([ "test-support/eval-den.nix" "test-support/end-state.nix" ] ++ files); }).config.flake.tests;
}
