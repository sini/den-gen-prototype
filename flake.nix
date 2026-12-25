{
  description = "den-gen-prototype: an EXPERIMENTAL Den-on-Gen feasibility prototype (core, harness, contract status)";

  inputs = {
    # Gen, at the tip of its main branch. Every Gen library reaches this repository through the hub's own lock.
    gen.url = "github:sini/gen/be8c308e67ce1aa53d66e512d02ec15a72a234f5";
    # The CI harness Gen's own ci is locked to; it supplies the three pinned evaluators (Nix, Lix, Determinate).
    gen-harness.url = "github:sini/gen-harness/edcdbe7f79ac9517d025317f2366126b762ac761";
    # nixpkgs: the revision Den's v1 ci template locks (its `lib` and `nixos/lib/eval-config.nix` are used).
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    # Den today (public), the base of the vendored acceptance fixture (fixtures/).
    den = {
      url = "github:denful/den/99d9c70be584bb6cbd9a7dddaab04a1ee18f4525";
      flake = false;
    };
  };

  outputs =
    inputs:
    let
      system = "x86_64-linux";
      h = import ./harness/lib.nix {
        inherit (inputs) gen nixpkgs;
        self = ./.;
      };
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in
    {
      # The cells, one attribute per evaluation (harness/cells.nix lists them with their expected readings).
      cells = import ./harness/cells.nix { inherit h; };

      # Runnable examples (examples/), read with: nix eval .#examples.igloo.summary --json
      examples = {
        igloo = import ./examples/igloo.nix { inherit h; };
        igloo-labels-k4 = import ./examples/igloo.nix {
          inherit h;
          corePath = h.cores.labels-k4;
        };
      };

      # The Den today source the v1 comparison runs in (status/generate copies it and adds the fixture and the twin).
      lib.denSource = "${inputs.den}";

      # The three evaluators the progress report runs every cell under, from the pinned gen-harness.
      packages.${system} = {
        evaluators = import "${inputs.gen-harness}/evaluators.nix" {
          pkgs = inputs.gen-harness.inputs.nixpkgs.legacyPackages.${system};
          inherit system;
          genInputs = inputs.gen-harness.inputs;
        };
        progress = pkgs.writeShellApplication {
          name = "progress";
          runtimeInputs = [
            pkgs.jq
            pkgs.zsh
            pkgs.git
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.gawk
            pkgs.gnused
          ];
          # The PATH built here (these tools, then the caller's) travels as DGP_PATH: zsh always reads
          # /etc/zshenv, and a system zshenv may reset PATH; status/generate restores it first.
          text = ''
            export DGP_PATH="$PATH"
            exec zsh -f ${./status/generate} "$@"
          '';
        };
      };

      apps.${system}.progress = {
        type = "app";
        program = "${inputs.self.packages.${system}.progress}/bin/progress";
      };
    };
}
