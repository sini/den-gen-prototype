{
  description = "den-gen-prototype: an EXPERIMENTAL Den-on-Gen feasibility prototype (core, harness, contract status)";

  inputs = {
    # Gen, at the tip of its main branch. Every Gen library reaches this repository through the hub's own lock.
    gen.url = "github:sini/gen/4683344e5eb126ee47cf0db48569761f7f092d8b";
    # Twelve of its members stand ahead of that hub, each at the tip of its own main; what they build on stays the hub's.
    gen.inputs.gen-algebra.url = "github:sini/gen-algebra/8e274f2376b3bda0c56dad1bf6c0e1bc236405d8";
    gen.inputs.gen-aspects = {
      url = "github:sini/gen-aspects/6a17c217b52d0e397707544bc3e6ddb1820996d5";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-identity.follows = "gen/gen-identity";
        gen-merge.follows = "gen/gen-merge";
        gen-prelude.follows = "gen/gen-prelude";
        gen-schema.follows = "gen/gen-schema";
      };
    };
    gen.inputs.gen-bind = {
      url = "github:sini/gen-bind/e52b4dca498e04ff30ebf53846e500bb63d343fe";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-prelude.follows = "gen/gen-prelude";
      };
    };
    gen.inputs.gen-delivery = {
      url = "github:sini/gen-delivery/45b27df62c1d548541316d60c06112a19870ee2c";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-aspects.follows = "gen/gen-aspects";
        gen-graph.follows = "gen/gen-graph";
        gen-identity.follows = "gen/gen-identity";
        gen-prelude.follows = "gen/gen-prelude";
        gen-scope.follows = "gen/gen-scope";
      };
    };
    gen.inputs.gen-link = {
      url = "github:sini/gen-link/eefea86ec22fb6b154d9a3aa55cb0f135fe6fd1e";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-aspects.follows = "gen/gen-aspects";
        gen-identity.follows = "gen/gen-identity";
        gen-prelude.follows = "gen/gen-prelude";
        gen-schema.follows = "gen/gen-schema";
        gen-scope.follows = "gen/gen-scope";
        gen-view.follows = "gen/gen-view";
      };
    };
    gen.inputs.gen-merge = {
      url = "github:sini/gen-merge/3b15ca8ccefd47aaa9023a36f2822fb0ffd50c84";
      inputs = {
        gen-memo.follows = "gen/gen-memo";
        gen-prelude.follows = "gen/gen-prelude";
        gen-scope.follows = "gen/gen-scope";
        gen-types.follows = "gen/gen-types";
      };
    };
    gen.inputs.gen-prelude.url = "github:sini/gen-prelude/bd1a1a369b18d1db7cdb4dca9363ca353a54a211";
    gen.inputs.gen-program = {
      url = "github:sini/gen-program/ce008cd90524d92f24b7963f5173011ca2789f17";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-identity.follows = "gen/gen-identity";
        gen-prelude.follows = "gen/gen-prelude";
        gen-scope.follows = "gen/gen-scope";
      };
    };
    gen.inputs.gen-rules = {
      url = "github:sini/gen-rules/5579e8ca603fe90092c9ac72e9d0ddd0ecc2f889";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-aspects.follows = "gen/gen-aspects";
        gen-identity.follows = "gen/gen-identity";
        gen-merge.follows = "gen/gen-merge";
        gen-program.follows = "gen/gen-program";
      };
    };
    gen.inputs.gen-schema = {
      url = "github:sini/gen-schema/cfb4df8900e087c793d77a4c1be03862b6c66cbd";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-graph.follows = "gen/gen-graph";
        gen-identity.follows = "gen/gen-identity";
        gen-merge.follows = "gen/gen-merge";
        gen-prelude.follows = "gen/gen-prelude";
      };
    };
    gen.inputs.gen-scope = {
      url = "github:sini/gen-scope/e516d3913d4b6a335d98a519d6eafaea33741fe7";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
        gen-graph.follows = "gen/gen-graph";
        gen-identity.follows = "gen/gen-identity";
        gen-prelude.follows = "gen/gen-prelude";
      };
    };
    gen.inputs.gen-select = {
      url = "github:sini/gen-select/22202f9ecfb88920bdeed16baebb766fc6d71e47";
      inputs = {
        gen-algebra.follows = "gen/gen-algebra";
      };
    };
    # The CI harness Gen's own ci is locked to; it supplies the three pinned evaluators (Nix, Lix, Determinate).
    gen-harness.url = "github:sini/gen-harness/0937489a97ea5dd1384311dec7e51c3b0edd2b63";
    # nixpkgs: the revision Den's v1 ci template locks (its `lib` and `nixos/lib/eval-config.nix` are used).
    nixpkgs.url = "github:NixOS/nixpkgs/64c08a7ca051951c8eae34e3e3cb1e202fe36786";
    # home-manager: the revision Den's v1 ci template locks, for the acceptance fixture's embedded and standalone homes.
    home-manager = {
      url = "github:nix-community/home-manager/61e2c9659324181e0f0ed911958c536333b1d4f6";
      flake = false;
    };
    # Den today (public), the base of the vendored acceptance fixture (fixtures/).
    den = {
      url = "github:denful/den/99d9c70be584bb6cbd9a7dddaab04a1ee18f4525";
      flake = false;
    };
    # Den's main branch: the shipped surface this port is measured against.
    den-main = {
      url = "github:denful/den/614dec5e4a8633adbc248d909e771a4c097b2380";
      flake = false;
    };
  };

  outputs =
    inputs:
    let
      system = "x86_64-linux";
      h = import ./harness/lib.nix {
        inherit (inputs) gen nixpkgs home-manager;
        denMain = inputs.den-main;
        self = ./.;
      };
      # vic/with-inputs loads flake.nix without a flake evaluator (`_type = "flake"` +
      # `sourceInfo`, no `narHash`) and synthesizes `{ }` for any declared input absent from the
      # consumer's npins sources. Only omit `{ }` stubs under that non-flake adapter; real flakes
      # and direct `entry.nix` calls always forward inputs verbatim so an intentional `{ }`
      # refuses by name.
      fromWithInputs =
        inputs ? self
        && builtins.isAttrs inputs.self
        && (inputs.self._type or null) == "flake"
        && inputs.self ? sourceInfo
        && !(inputs.self ? narHash);
      forwardInput =
        name:
        inputs ? ${name}
        && !(fromWithInputs && builtins.isAttrs inputs.${name} && inputs.${name} == { });
      entry = import ./entry.nix (
        { }
        // (if forwardInput "gen" then { inherit (inputs) gen; } else { })
        // (if forwardInput "nixpkgs" then { inherit (inputs) nixpkgs; } else { })
      );
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in
    {
      # Native Den-on-Gen entry surface (B01–B03, E01a output paths, O02a den.systems).
      inherit (entry)
        flakeModule
        flakeModules
        modules
        flakeOutputs
        namespace
        nixModule
        flake
        __functor
        ;

      # The cells, one attribute per evaluation (harness/cells.nix lists them with their expected readings).
      cells = import ./harness/cells.nix { inherit h; };
      # What the membership reading and the excludes cost: one evaluation per arm and host count (harness/membership/cost.nix).
      membershipCost = import ./harness/membership/cost.nix { inherit h; };

      # Runnable examples (examples/), read with: nix eval .#examples.igloo.summary --json
      examples = {
        igloo = import ./examples/igloo.nix { inherit h; };
        igloo-labels-k4 = import ./examples/igloo.nix {
          inherit h;
          corePath = h.cores.labels-k4;
        };
        entry = import ./examples/entry-checks.nix {
          inherit inputs entry;
          self = ./.;
        };
      };

      templates = {
        minimal = {
          path = ./examples/minimal-flake;
          description = "Minimal Den-on-Gen flake (one host, one user, no flake-parts)";
        };
        noflake = {
          path = ./examples/non-flake;
          description = "Non-flake Den-on-Gen import calling entry.nix directly";
        };
      };

      # The Den today source the v1 comparison runs in (status/generate copies it and adds the fixture and the twin).
      lib = entry.lib // {
        denSource = "${inputs.den}";
        # the source Den's own suite runs from (harness/suite)
        denMain = "${inputs.den-main}";
        inherit entry;
      };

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
