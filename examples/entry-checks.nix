# Verification checks for `entry.nix` across all entry forms (B01–B03, E01a output paths, O02a `den.systems`).
{
  inputs,
  entry,
  self,
}:
let
  lib = inputs.nixpkgs.lib;
  entryFn = import (self + "/entry.nix");

  # 1. Direct flake (`entry.flake`) — one NixOS host `igloo`, one user `tux`.
  directFlake = entry.flake {
    inputs = {
      inherit (inputs) gen nixpkgs;
      den = entry;
    };
    modules = [ (self + "/examples/minimal-flake/modules/den.nix") ];
  };
  iglooDirect = directFlake.nixosConfigurations.igloo;

  # 2. Non-flake import (`examples/non-flake/default.nix`) with explicit inputs and fetch disabled via `src`.
  nonFlakeExplicit = import (self + "/examples/non-flake/default.nix") {
    inherit (inputs) gen nixpkgs;
    src = segs: throw "NO_FETCH:${builtins.concatStringsSep "/" segs}";
  };
  iglooNonFlake = nonFlakeExplicit.nixosConfigurations.igloo;

  # 3. `flakeModule` in `flake-parts`-shaped eval (sets `flake-parts-lib` specialArg so the
  #    `hasFlakeParts` arm fires and emits `systems = config.den.systems`).
  fpEval = lib.evalModules {
    specialArgs = {
      inputs = {
        inherit (inputs) gen nixpkgs;
        den = entry;
      };
      flake-parts-lib = { };
    };
    modules = [
      entry.flakeOutputs.flake
      {
        options.systems = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
        options.perSystem = lib.mkOption {
          type = lib.types.unspecified;
          default = { };
        };
      }
      entry.flakeModule
      (self + "/examples/minimal-flake/modules/den.nix")
    ];
  };

  # 4. O02a `den.systems`: empty fleet falls back to `lib.systems.flakeExposed`; explicit override wins.
  emptySystemsEval = lib.evalModules {
    specialArgs.inputs = {
      inherit (inputs) gen nixpkgs;
      den = entry;
    };
    modules = [ entry.flakeModule ];
  };
  overrideSystemsEval = lib.evalModules {
    specialArgs.inputs = {
      inherit (inputs) gen nixpkgs;
      den = entry;
    };
    modules = [
      entry.flakeModule
      {
        den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" ];
        den.systems = [
          "x86_64-linux"
          "aarch64-linux"
        ];
      }
    ];
  };

  # 5. Standalone home (`homeConfigurations."tux@igloo"`) + custom `intoAttr` + multi-system `@system`
  #    disambiguation, realized through `core/kernel.nix` (`gen-delivery.realize` + `gen-bind.mkHostedTerminal`).
  stubHmLib.homeManagerConfiguration =
    { pkgs, modules }:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        {
          options.home.username = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
          options.home.stateVersion = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
        }
      ]
      ++ modules;
    });
  homeAndPathsFlake = entry.flake {
    inputs = {
      inherit (inputs) gen nixpkgs;
      home-manager.lib = stubHmLib;
    };
    modules = [
      {
        den.hosts.x86_64-linux.box.intoAttr = [
          "customSystems"
          "box"
        ];
        den.hosts.x86_64-linux.dual = { };
        den.hosts.aarch64-linux.dual = { };
        den.homes.x86_64-linux."tux@igloo" = { };
        den.aspects.box.nixos.networking.hostName = "box";
        den.aspects.dual.nixos =
          { host, ... }:
          {
            networking.hostName = "dual-${host.system}";
          };
        den.aspects.tux.homeManager = {
          home.username = "tux";
          home.stateVersion = "25.11";
        };
      }
    ];
  };

  # 6. B03 controls:
  #    (a) `fetch.resolve` walks `follows` segment paths instead of indexing `lock.nodes.<label>`;
  #    (b) supplied-but-throwing `inputs.gen` throws as itself (never falls back to lock);
  #    (c) unknown top-level argument refuses by name.
  aliasedLock = {
    root = "root";
    nodes = {
      root.inputs = {
        nixpkgs = "nixpkgs_6";
        sub = "sub";
        alias = [
          "sub"
          "leaf"
        ];
      };
      sub.inputs.leaf = "leaf_real";
      nixpkgs.locked.rev = "WRONG";
      nixpkgs_6.locked.rev = "RIGHT";
      leaf.locked.rev = "WRONG";
      leaf_real.locked.rev = "RIGHT";
    };
  };
  throwingBag = builtins.tryEval (
    builtins.attrNames (
      (entryFn {
        inputs.gen = throw "SUPPLIED_GEN_THREW";
        inherit (inputs) nixpkgs;
        src = _: throw "UNEXPECTED_FALLBACK";
      }).flake
        { modules = [ ]; }
    )
  );
  unknownArg = builtins.tryEval (entryFn {
    inherit (inputs) gen nixpkgs;
    bogusArg = 1;
  });

  # 7. Step 1 & Step 2 checks: `den.lib` (`nh`, `__findFile`, `take.unused`), `namespace`, `dendritic`.
  nsAndLibEval = lib.evalModules {
    specialArgs.inputs = {
      inherit (inputs) gen nixpkgs;
      den = entry;
    };
    modules = [
      entry.flakeModule
      (entry.namespace "eg" true)
      (
        { den, ... }:
        let
          unused = den.lib.take.unused __findFile;
          __findFile = unused den.lib.__findFile;
        in
        {
          den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" ];
          den.aspects.igloo.nixos.networking.hostName = "igloo";
          den.aspects.base.nixos.time.timeZone = "UTC";
          eg.demo.nixos.services.openssh.enable = true;
          flake.libChecks = {
            bracketAspect = <base> ? nixos;
            bracketNamespace = <eg/demo>.nixos.services.openssh.enable;
            nhPkgNames = builtins.attrNames (
              den.lib.nh.denPackages { fromFlake = true; } inputs.nixpkgs.legacyPackages.x86_64-linux
            );
            nhShellHasDrv =
              (den.lib.nh.denShell { fromFlake = false; } inputs.nixpkgs.legacyPackages.x86_64-linux) ? drvPath;
          };
        }
      )
    ];
  };
  externalNsRefused = builtins.tryEval (entry.namespace "ext" [ { denful.ext = { }; } ]);
in
{
  summary = {
    direct = {
      hostName = iglooDirect.config.networking.hostName;
      domain = iglooDirect.config.networking.domain;
      timeZone = iglooDirect.config.time.timeZone;
      tux = iglooDirect.config.users.users.tux.description;
      labels = map (d: d.file) iglooDirect.options.networking.hostName.definitionsWithLocations;
    };
    nonFlake = {
      hostName = iglooNonFlake.config.networking.hostName;
      timeZone = iglooNonFlake.config.time.timeZone;
      tux = iglooNonFlake.config.users.users.tux.description;
    };
    flakeParts = {
      systems = fpEval.config.systems;
      denSystems = fpEval.config.den.systems;
      hostName = fpEval.config.flake.nixosConfigurations.igloo.config.networking.hostName;
    };
    systems = {
      emptyFallsBackToFlakeExposed = emptySystemsEval.config.den.systems == lib.systems.flakeExposed;
      override = overrideSystemsEval.config.den.systems;
    };
    outputPaths = {
      customHost = homeAndPathsFlake.customSystems.box.config.networking.hostName;
      dualKeys = builtins.attrNames homeAndPathsFlake.nixosConfigurations;
      homeKeys = builtins.attrNames homeAndPathsFlake.homeConfigurations;
      homeUser = homeAndPathsFlake.homeConfigurations."tux@igloo".config.home.username;
    };
    b03 = {
      resolveRootAlias = entry.fetch.resolve aliasedLock [ "nixpkgs" ];
      resolveFollowsPath = entry.fetch.resolve aliasedLock [ "alias" ];
      throwingBagFailsWithoutFallback = !throwingBag.success;
      unknownArgRefused = !unknownArg.success;
    };
    step12 = {
      inherit (nsAndLibEval.config.flake.libChecks)
        bracketAspect
        bracketNamespace
        nhPkgNames
        nhShellHasDrv
        ;
      exportedDenful = nsAndLibEval.config.flake.denful.eg.demo.nixos.services.openssh.enable;
      hasDendritic = entry.flakeModules ? dendritic;
      externalNsRefused = !externalNsRefused.success;
    };
  };
}
