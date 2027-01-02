# Plain-import / `with-inputs` cells for `flake.nix` + `entry.nix`:
# - `flake.nix` drops `{ }` stubs ONLY when loaded by `vic/with-inputs` (`self._type == "flake"`,
#   `self ? sourceInfo`, no `self.narHash`).
# - Real flakes (`self ? narHash`) and direct `entry.nix` calls refuse `{ }` by name for `gen`,
#   `nixpkgs`, `darwin`, and `home-manager`; an explicit `{ }` never falls through to `inputs`.
# - Supplied-but-throwing inputs stay loud (B03).
# - Every wrong build seeds the whole repository tree (`rewriteRootRefs`) and is checked by its
#   own specific message or value, never by generic failure.
{ h }:
let
  lib = h.np;
  b = builtins;

  denMain = import (h.denSrc + "/nix");

  # Whole-tree relative-reference rewriter: maps every `./<entry>` in `h.root` (including
  # `./core/`, `./den-lib.nix`, `./entry.nix`, `./flake.lock`, and any newly added files under
  # `./core/` such as `core/policy-api.nix`) onto `h.root` unless overridden.
  rewriteRootRefs =
    overrides: text:
    let
      entries = b.readDir h.root;
      names = b.attrNames entries;
      pairs = map (
        name:
        let
          isDir = entries.${name} == "directory";
          from = if isDir then "./${name}/" else "./${name}";
          to =
            if overrides ? ${name} then
              "${overrides.${name}}" + (if isDir then "/" else "")
            else
              "${h.root}/${name}" + (if isDir then "/" else "");
        in
        {
          inherit from to;
        }
      ) names;
    in
    b.replaceStrings (map (p: p.from) pairs) (map (p: p.to) pairs) text;

  nixpkgsInput = {
    lib = lib // {
      inherit (h) nixosSystem;
    };
    legacyPackages = lib.genAttrs [ "x86_64-linux" ] h.pkgsFor;
  };

  offlineDep =
    segs:
    if segs == [ "gen" ] then
      { lib.roster = h.r; }
    else if segs == [ "nixpkgs" ] then
      nixpkgsInput
    else
      throw "UNEXPECTED_DEP:${lib.concatStringsSep "/" segs}";

  # Seeded `flake.nix` whose `entry.nix` fallback uses `offlineDep` cleanly (zero network) while
  # keeping the exact `flake.nix` `with-inputs` forwarding logic under test.
  mkTestableFlake =
    {
      name,
      flakeFrom ? null,
      flakeTo ? null,
    }:
    let
      rawFlake = b.readFile (h.root + "/flake.nix");
      patchedFlake =
        if flakeFrom == null then
          rawFlake
        else
          let
            n = (b.length (b.split (lib.escapeRegex flakeFrom) rawFlake) - 1) / 2;
          in
          assert lib.assertMsg (n == 1) "noflake seed ${name}: anchor occurs ${toString n} times";
          b.replaceStrings [ flakeFrom ] [ flakeTo ] rawFlake;
      # Inject `__entryWithOfflineDep` and rewrite `./.` BEFORE `rewriteRootRefs` so
      # `import ./entry.nix` is actually replaced (asserting anchor count == 1).
      entryFrom = "import ./entry.nix";
      nEntry = (b.length (b.split (lib.escapeRegex entryFrom) patchedFlake) - 1) / 2;
      flakeFile = b.toFile "${name}-flake.nix" (
        b.unsafeDiscardStringContext (
          assert lib.assertMsg (nEntry == 1) "noflake seed ${name}: entry anchor occurs ${toString nEntry} times";
          rewriteRootRefs { } (
            b.replaceStrings
              [ entryFrom "self = ./.;" ]
              [ "(__entryWithOfflineDep)" "self = ${h.root};" ]
              patchedFlake
          )
        )
      );
      # Evaluate the patched flake with `__entryWithOfflineDep` bound in scope.
      wrappedFlake = b.toFile "${name}-wrapped-flake.nix" (
        b.unsafeDiscardStringContext ''
          __entryWithOfflineDep:
          ${b.readFile flakeFile}
        ''
      );
    in
    (import wrappedFlake) (
      args:
      import (h.root + "/entry.nix") (
        {
          dep = offlineDep;
        }
        // args
      )
    );

  goodFlake = mkTestableFlake { name = "noflake-good"; };
  # Wrong build 1: `flake.nix` fails to recognize `with-inputs` (`fromWithInputs = false`) ->
  # forwards `gen = { }` unconditionally and breaks `templates/noflake`.
  noWithInputsFlake = mkTestableFlake {
    name = "noflake-arm-no-wi";
    flakeFrom = "fromWithInputs =";
    flakeTo = "fromWithInputs = false &&";
  };
  # Wrong build 2: `flake.nix` drops `{ }` unconditionally (`fromWithInputs = true`) ->
  # silently serves pinned `gen` even on a real flake (`self ? narHash`) that passed `gen = { }`.
  alwaysDropEmptyFlake = mkTestableFlake {
    name = "noflake-arm-always-drop";
    flakeFrom = "fromWithInputs =";
    flakeTo = "fromWithInputs = true ||";
  };

  # Mirrors `templates/noflake/modules/{den,nh}.nix` without `hjem`/`maid`.
  noflakeModule =
    { den, inputs, ... }:
    {
      imports = [ inputs.den.flakeModule ];

      options.flake.den.sh = lib.mkOption {
        default = den.lib.nh.denShell { fromFlake = false; } (h.pkgsFor "x86_64-linux");
      };

      config = {
        den.default.nixos = {
          fileSystems."/".device = "/dev/fake";
          fileSystems."/".fsType = "auto";
          boot.loader.grub.enable = false;
          system.stateVersion = "25.11";
        };

        den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" ];

        den.aspects.igloo.nixos =
          { pkgs, ... }:
          {
            networking.hostName = "igloo";
            environment.systemPackages = [ pkgs.vim ];
          };

        den.schema.user.includes = [ den.batteries.define-user ];

        den.aspects.tux = {
          user.description = "Cute Penguin";
          os =
            { pkgs, ... }:
            {
              environment.systemPackages = [ pkgs.hello ];
            };
        };
      };
    };

  evalWith =
    denInput:
    let
      inputs = {
        nixpkgs = nixpkgsInput;
        den = denInput;
        self = { };
      };
      flake =
        (lib.evalModules {
          modules = [ noflakeModule ];
          specialArgs = {
            inherit inputs;
            inherit (inputs) self;
          };
        }).config.flake;
      igloo = flake.nixosConfigurations.igloo.config;
    in
    {
      hostName = igloo.networking.hostName;
      tuxDescription = igloo.users.users.tux.description;
      tuxHome = igloo.users.users.tux.home;
      iglooDrv = igloo.system.build.toplevel.drvPath;
      nhShellDrv = flake.den.sh.drvPath;
    };

  denExpected = evalWith denMain;

  # `with-inputs`-shaped `flake.outputs` call: `_type = "flake"`, `sourceInfo`, NO `narHash`,
  # and `gen = { }` synthesized for missing sub-input.
  wiSelf = {
    _type = "flake";
    outPath = h.root;
    sourceInfo = {
      outPath = h.root;
    };
  };
  # Real Nix flake `self`: carries `narHash`.
  realSelf = {
    _type = "flake";
    outPath = h.root;
    narHash = "sha256-0000000000000000000000000000000000000000000=";
    sourceInfo = {
      outPath = h.root;
      narHash = "sha256-0000000000000000000000000000000000000000000=";
    };
  };

  # Real Nix flake `self` from a dirty tree (`path:` / `git+file:`): carries `narHash` + `dirtyRev`.
  dirtyPathSelf = {
    _type = "flake";
    outPath = h.root;
    narHash = "sha256-0000000000000000000000000000000000000000000=";
    dirtyRev = "0000000000000000000000000000000000000000-dirty";
    dirtyShortRev = "0000000-dirty";
    lastModified = 0;
    lastModifiedDate = "19700101000000";
    sourceInfo = {
      outPath = h.root;
      narHash = "sha256-0000000000000000000000000000000000000000000=";
      dirtyRev = "0000000000000000000000000000000000000000-dirty";
      dirtyShortRev = "0000000-dirty";
      lastModified = 0;
      lastModifiedDate = "19700101000000";
    };
  };
  # `npins`-fetched `den` loaded via `with-inputs`: carries npins `hash`/`revision`/`url`, NO `narHash`.
  npinsSelf = {
    _type = "flake";
    outPath = h.root;
    sourceInfo = {
      outPath = h.root;
      type = "Git";
      branch = "main";
      revision = "0000000000000000000000000000000000000000";
      hash = "sha256-0000000000000000000000000000000000000000000=";
      url = "https://github.com/denful/den/archive/0000.tar.gz";
      submodules = false;
    };
  };

  # Testable flake whose fallback `dep` ALWAYS throws (proving hand-written complete `inputs`
  # under `npins` never touches `./flake.lock`).
  noFallbackFlake =
    let
      rawFlake = b.readFile (h.root + "/flake.nix");
      entryFrom = "import ./entry.nix";
      nEntry = (b.length (b.split (lib.escapeRegex entryFrom) rawFlake) - 1) / 2;
      flakeFile = b.toFile "noflake-nofb-flake.nix" (
        b.unsafeDiscardStringContext (
          assert lib.assertMsg (nEntry == 1) "noFallbackFlake: entry anchor occurs ${toString nEntry} times";
          rewriteRootRefs { } (
            b.replaceStrings
              [ entryFrom "self = ./.;" ]
              [ "(__entryNoFallback)" "self = ${h.root};" ]
              rawFlake
          )
        )
      );
      wrappedFlake = b.toFile "noflake-nofb-wrapped.nix" (
        b.unsafeDiscardStringContext ''
          __entryNoFallback:
          ${b.readFile flakeFile}
        ''
      );
    in
    (import wrappedFlake) (
      args:
      import (h.root + "/entry.nix") (
        {
          dep = segs: throw "NO_LOCK_FALLBACK:${lib.concatStringsSep "/" segs}";
        }
        // args
      )
    );

  runFlakeOutputsWith =
    fl: selfVal: genVal:
    let
      out = fl.outputs {
        self = selfVal;
        gen = genVal;
        nixpkgs = nixpkgsInput;
        gen-harness = { };
        home-manager = { };
        den = { };
        den-main = { };
      };
    in
    evalWith out;

  runFlakeOutputs = fl: selfVal: runFlakeOutputsWith fl selfVal { };

  entryFn = import (h.root + "/entry.nix");

  # Plain-import and explicit `{ }` refusal checks: every `{ }` must refuse (never fall back to
  # `offlineDep` or fall through from explicit formal to `inputs` bag).
  forceFlake =
    args:
    b.tryEval (
      b.attrNames (
        (entryFn args).flake {
          modules = [ ];
        }
      )
    );
  forceUserBag =
    { extra, mod, select }:
    b.tryEval (
      let
        e = entryFn {
          gen.lib.roster = h.r;
          nixpkgs = nixpkgsInput;
        };
        fl = e.flake {
          inputs = {
            nixpkgs = nixpkgsInput;
          }
          // extra;
          modules = [ mod ];
        };
      in
      select fl
    );

  checkEmptyRefusals = {
    explicitGenEmpty = !(forceFlake {
      gen = { };
      nixpkgs = nixpkgsInput;
      dep = offlineDep;
    }).success;
    bagGenEmpty = !(forceFlake {
      inputs.gen = { };
      nixpkgs = nixpkgsInput;
      dep = offlineDep;
    }).success;
    # Explicit `{ }` MUST NOT fall through to `inputs.gen`!
    explicitGenEmptyNoBagFallthrough = !(forceFlake {
      gen = { };
      inputs.gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
      dep = offlineDep;
    }).success;
    explicitNixpkgsEmpty = !(forceFlake {
      gen.lib.roster = h.r;
      nixpkgs = { };
      dep = offlineDep;
    }).success;
    bagNixpkgsEmpty = !(forceFlake {
      gen.lib.roster = h.r;
      inputs.nixpkgs = { };
      dep = offlineDep;
    }).success;
    bagDarwinEmpty = !(forceUserBag {
      extra.darwin = { };
      mod.den.hosts.aarch64-darwin.apple = { };
      select = fl: fl.darwinConfigurations.apple;
    }).success;
    bagHmEmpty = !(forceUserBag {
      extra.home-manager = { };
      mod.den.homes.x86_64-linux."tux@igloo" = { };
      select = fl: fl.homeConfigurations."tux@igloo";
    }).success;
  };

  checkThrowing = {
    explicitGenRefused = !(forceFlake {
      gen = throw "SUPPLIED_GEN_THREW";
      nixpkgs = nixpkgsInput;
      dep = offlineDep;
    }).success;
    bagGenRefused = !(forceFlake {
      inputs.gen = throw "SUPPLIED_BAG_GEN_THREW";
      nixpkgs = nixpkgsInput;
      dep = offlineDep;
    }).success;
    explicitNixpkgsRefused = !(forceFlake {
      gen.lib.roster = h.r;
      nixpkgs = throw "SUPPLIED_NP_THREW";
      dep = offlineDep;
    }).success;
    bagNixpkgsRefused = !(forceFlake {
      gen.lib.roster = h.r;
      inputs.nixpkgs = throw "SUPPLIED_BAG_NP_THREW";
      dep = offlineDep;
    }).success;
    bagHmRefused = !(forceUserBag {
      extra.home-manager = throw "SUPPLIED_HM_THREW";
      mod.den.homes.x86_64-linux."tux@igloo" = { };
      select = fl: fl.homeConfigurations."tux@igloo";
    }).success;
    bagDarwinRefused = !(forceUserBag {
      extra.darwin = throw "SUPPLIED_DARWIN_THREW";
      mod.den.hosts.aarch64-darwin.apple = { };
      select = fl: fl.darwinConfigurations.apple;
    }).success;
  };
in
{
  # Positive cells
  with-inputs-empty-gen = {
    expr = runFlakeOutputs goodFlake wiSelf;
    expected = denExpected;
  };
  real-flake-empty-gen-refused = {
    expr = !(b.tryEval (b.deepSeq (runFlakeOutputs goodFlake realSelf) true)).success;
    expected = true;
  };
  dirty-path-flake-empty-gen-refused = {
    expr = !(b.tryEval (b.deepSeq (runFlakeOutputs goodFlake dirtyPathSelf) true)).success;
    expected = true;
  };
  npins-complete-handwritten-inputs = {
    expr = {
      eval = runFlakeOutputsWith noFallbackFlake npinsSelf { lib.roster = h.r; };
      brokenNonEmptyGenRefused =
        !(b.tryEval (b.deepSeq (runFlakeOutputsWith goodFlake npinsSelf { lib = { }; }) true)).success;
    };
    expected = {
      eval = denExpected;
      brokenNonEmptyGenRefused = true;
    };
  };
  plain-import-empty-inputs-refused = {
    expr = checkEmptyRefusals;
    expected = {
      explicitGenEmpty = true;
      bagGenEmpty = true;
      explicitGenEmptyNoBagFallthrough = true;
      explicitNixpkgsEmpty = true;
      bagNixpkgsEmpty = true;
      bagDarwinEmpty = true;
      bagHmEmpty = true;
    };
  };
  throwing-inputs-stay-loud = {
    expr = checkThrowing;
    expected = {
      explicitGenRefused = true;
      bagGenRefused = true;
      explicitNixpkgsRefused = true;
      bagNixpkgsRefused = true;
      bagHmRefused = true;
      bagDarwinRefused = true;
    };
  };

  # Wrong-build red arms (whole-tree seeded; each checked by its own message or concrete value):
  # 1. Disabling `with-inputs` detection in `flake.nix` causes `with-inputs` to refuse with
  #    `den entry: \`gen\` input is missing \`lib.roster\``.
  arm-with-inputs-empty-gen = {
    expr = runFlakeOutputs noWithInputsFlake wiSelf;
    expected = denExpected;
  };
  # 2. Unconditionally dropping `{ }` in `flake.nix` fails to refuse a real flake (`self ? narHash`)
  #    that passes `gen = { }`, producing concrete JSON value `false` instead of `true`.
  arm-real-flake-empty-gen-refused = {
    expr = !(b.tryEval (b.deepSeq (runFlakeOutputs alwaysDropEmptyFlake realSelf) true)).success;
    expected = true;
  };
}
