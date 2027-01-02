# Cells for entry-owned `den.lib` helpers (`acceptance`, `nixModule`, `schemaUtil`,
# `synthesizePolicies`): one cell per exported name paired against live `denful/den@614dec5e`
# (`h.denSrc`), plus wrong-build red arms (`arm-*`) seeded over `den-lib.nix`.
{ h }:
let
  lib = h.np;
  b = builtins;

  denMain = import (h.denSrc + "/nix");
  nixpkgsInput = {
    lib = lib // {
      inherit (h) nixosSystem;
    };
    legacyPackages = lib.genAttrs [ "x86_64-linux" ] h.pkgsFor;
  };
  nativeEntry = import (h.root + "/entry.nix") {
    gen.lib.roster = h.r;
    nixpkgs = nixpkgsInput;
  };

  evalLib =
    denInput: extraMod:
    (lib.evalModules {
      specialArgs.inputs = {
        nixpkgs = nixpkgsInput;
        den = denInput;
        self = { };
      };
      modules = [
        denInput.flakeModule
        extraMod
      ];
    }).config.den.lib;

  denLib = evalLib denMain { };
  natLib = evalLib nativeEntry { };

  # Custom-kind fleet for `schemaUtil`: adds one entity kind (`rack`, with registry) and one
  # non-entity schema kind (`note`, no registry).
  customSchemaMod = {
    den.schema.rack = {
      registry = "racks";
      options.zone = lib.mkOption {
        type = lib.types.str;
        default = "us";
      };
    };
    den.schema.note = { };
  };
  denLibCustom = evalLib denMain customSchemaMod;
  natLibCustom = evalLib nativeEntry customSchemaMod;

  # Whole-tree relative-reference rewriter: maps every `./<entry>` in `h.root` (including
  # `./core/` and all files inside it such as `core/policy-api.nix`) onto `h.root` unless
  # overridden, so seeded wrong builds never fail on missing relative imports.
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

  # Seeded wrong-build helper over `den-lib.nix` (whole-tree seeded): replaces one anchor exactly
  # once and runs `entry.nix` pointing at the seeded `den-lib.nix` with every other path intact.
  seedDenLib =
    name: from: to:
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "${name}-den-lib.nix" (
        b.unsafeDiscardStringContext (b.replaceStrings [ from ] [ to ] rawLib)
      );
      badEntry = b.toFile "${name}-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "seedDenLib ${name}: anchor occurs ${toString n} times";
    evalLib (
      import badEntry {
        gen.lib.roster = h.r;
        nixpkgs = nixpkgsInput;
      }
    ) { };

  # Seeded wrong-build helper over `entry.nix` (whole-tree seeded).
  seedEntry =
    name: from: to:
    let
      rawEntry = b.readFile (h.root + "/entry.nix");
      n = (b.length (b.split (lib.escapeRegex from) rawEntry) - 1) / 2;
      badEntry = b.toFile "${name}-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { } (b.replaceStrings [ from ] [ to ] rawEntry)
        )
      );
    in
    assert lib.assertMsg (n == 1) "seedEntry ${name}: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  # Test fixtures shared between Den twin and native build.
  h1 = {
    id_hash = "host:h1";
    name = "igloo";
  };
  h2 = {
    id_hash = "host:h2";
    name = "iceberg";
  };
  uTux = {
    name = "tux";
  };
  uPingu = {
    name = "pingu";
  };

  pair = f: {
    expr = f natLib;
    expected = f denLib;
  };
  pairCustom = f: {
    expr = f natLibCustom;
    expected = f denLibCustom;
  };

  # Helpers for testing `acceptance` consistently on both Den and native.
  checkAcceptedUsers =
    d:
    let
      a = d.acceptance;
      kTux = a.userAspectsKey h1 [ "tux" ];
      kPingu = a.userAspectsKey h1 [
        "tux"
        "pingu"
      ];
      kAll = a.userAspectsKey h1 null;
      kOther = a.userAspectsKey h2 [ "other" ];
    in
    {
      empty = a.acceptedUsers { } h1;
      one = a.acceptedUsers { ${kTux}.users = [ "tux" ]; } h1;
      merged = a.acceptedUsers {
        ${kTux}.users = [ "tux" ];
        ${kPingu}.users = [
          "tux"
          "pingu"
        ];
        ${kOther}.users = [ "other" ];
      } h1;
      wildcard = a.acceptedUsers {
        ${kTux}.users = [ "tux" ];
        ${kAll}.users = null;
      } h1;
    };

  checkAcceptsExplicitly =
    d:
    let
      a = d.acceptance;
      kTux = a.userAspectsKey h1 [ "tux" ];
      kDef = a.userAspectsDefaultKey h1;
      kAll = a.userAspectsKey h1 null;
    in
    {
      empty = a.acceptsExplicitly { } h1 uTux;
      defaultKeyDoesNotCount = a.acceptsExplicitly { ${kDef} = true; } h1 uTux;
      listed = a.acceptsExplicitly { ${kTux}.users = [ "tux" ]; } h1 uTux;
      unlisted = a.acceptsExplicitly { ${kTux}.users = [ "tux" ]; } h1 uPingu;
      wildcard = a.acceptsExplicitly { ${kAll}.users = null; } h1 uPingu;
      noHash = a.acceptsExplicitly { ${kAll}.users = null; } { name = "nohash"; } uTux;
    };

  checkAccepts =
    d:
    let
      a = d.acceptance;
      kTux = a.userAspectsKey h1 [ "tux" ];
      kDef = a.userAspectsDefaultKey h1;
    in
    {
      empty = a.accepts { } h1 uTux;
      viaDefault = a.accepts { ${kDef} = true; } h1 uPingu;
      viaExplicit = a.accepts { ${kTux}.users = [ "tux" ]; } h1 uTux;
      otherDenied = a.accepts { ${kTux}.users = [ "tux" ]; } h1 uPingu;
      otherHostDefault = a.accepts { ${a.userAspectsDefaultKey h2} = true; } h1 uTux;
    };

  checkAtCtx =
    d:
    let
      tagged = d.acceptance.atCtx {
        host = "igloo";
        user = "tux";
        __entityKind = "user";
      } { nixos.environment.etc.x.text = "x"; };
      res = tagged.__scopeHandlers.host {
        param = null;
        state = 42;
      };
    in
    {
      keepsContent = tagged.nixos.environment.etc.x.text;
      hasHandlers = tagged ? __scopeHandlers;
      handlerKeys = b.attrNames tagged.__scopeHandlers;
      resume = res.resume;
      state = res.state;
    };

  checkResolveArgsSatisfied =
    d:
    let
      f = d.synthesizePolicies.resolveArgsSatisfied;
      functor = {
        __functor = _: { host, user ? null, ... }: [ ];
      };
    in
    {
      nonFn = f { } { host = 1; };
      wildcard = f (_: [ ]) { };
      emptyAttrs = f ({ ... }: [ ]) { };
      reqPresent = f ({ host, ... }: [ ]) { host = 1; };
      reqMissing = f ({ host, ... }: [ ]) { };
      optMissingOk = f ({ host, user ? null }: [ ]) { host = 1; };
      optAndReqMissing = f ({ host, user ? null }: [ ]) { user = 2; };
      functorPresent = f functor { host = 1; };
      functorMissing = f functor { };
    };

  # Standalone `inputs.den.nixModule` check: imports it in a fresh `evalModules` and verifies
  # `_module.args.den` is supplied and `den.aspects` / `den.lib` are declared.
  evalStandaloneNixModule =
    denInput:
    let
      ev = lib.evalModules {
        modules = [
          (denInput.nixModule {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          })
          (
            { den, ... }:
            {
              den.aspects.igloo.nixos.networking.hostName = "igloo";
            }
          )
        ];
      };
    in
    {
      libNixModuleKeys = b.attrNames ev.config.den.lib.nixModule;
      aspectExists = ev.config.den.aspects ? igloo;
      hasLib = ev.config.den ? lib;
    };

  # Translates core's `den:accepts` facet entries to Den's ctx keys (one fact, public API reads
  # Den's ctx shape only), verifying end-to-end agreement with `core/batteries.nix`.
  nativeCoreAcceptsCheck =
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = nativeEntry;
          self = { };
        };
        modules = [
          nativeEntry.flakeModule
          (
            { den, ... }:
            {
              den.migrations.user-host-content.acknowledged = true;
              den.hosts.x86_64-linux.igloo.users.tux = { };
              den.aspects.igloo.includes = [ (den.batteries.user-aspects { users = [ "tux" ]; }) ];
            }
          )
        ];
      };
      igloo = ev.config.den.hosts.x86_64-linux.igloo;
      tux = igloo.users.tux;
      pingu = {
        name = "pingu";
      };
      acc = ev.config.den.lib.acceptance;
      facts = ev.config.den.core.graph.facts;
      iglooId = facts.nodeIdOf."igloo";
      reached = [ iglooId ] ++ h.r.graph.reachableFrom { edges = id: facts.includesOf.${id} or [ ]; } iglooId;
      facetEntries = lib.concatMap (id: facts.nodeData.${id}."den:accepts" or [ ]) reached;
      ctx = lib.foldl' (
        a: entry:
        a
        // lib.optionalAttrs (entry ? users) {
          ${acc.userAspectsKey igloo entry.users}.users = entry.users;
        }
        // lib.optionalAttrs (entry.provides or false) {
          ${acc.mutualProviderKey igloo} = true;
        }
      ) { } facetEntries;
    in
    {
      users = acc.acceptedUsers ctx igloo;
      tuxAccepted = acc.acceptsExplicitly ctx igloo tux;
      pinguAccepted = acc.acceptsExplicitly ctx igloo pingu;
      rawFacetIgnoredByPublicApi = acc.acceptedUsers { "den:accepts" = facetEntries; } igloo;
    };

  # `nsTypes.namespaceType` + `ns._` bundle check (Den `614dec5e` twin + native).
  evalNamespaceBundle =
    denInput:
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = denInput;
          self = { };
        };
        modules = [
          denInput.flakeModule
          (denInput.namespace "myns" true)
          (
            { myns, ... }:
            {
              den.hosts.x86_64-linux.igloo = { };
              myns.a.nixos.networking.hostName = "igloo";
              myns.b.nixos.time.timeZone = "UTC";
              myns.classes.custom = { };
              den.aspects.igloo.includes = [ myns._ ];
            }
          )
        ];
      };
      igloo = ev.config.flake.nixosConfigurations.igloo.config;
      ns = ev.config.den.ful.myns;
    in
    {
      bundleIncludesCount = b.length ns._.includes;
      bundleHostName = igloo.networking.hostName;
      bundleTimeZone = igloo.time.timeZone;
      hasSchema = ns ? schema;
      hasClasses = ns ? classes;
      exportedDropsUnderscore = !(ev.config.flake.denful.myns ? _);
      exportedHasAspects = (ev.config.flake.denful.myns ? a) && (ev.config.flake.denful.myns ? b);
    };

  evalDirectNsType =
    denInput:
    let
      d = evalLib denInput { };
      ev = lib.evalModules {
        modules = [
          {
            options.ns = lib.mkOption {
              type = d.nsTypes.namespaceType;
              default = { };
            };
            config.ns = {
              alpha.nixos.time.timeZone = "UTC";
              beta.nixos.networking.hostName = "box";
              classes.extra = { };
            };
          }
        ];
      };
    in
    {
      includesCount = b.length ev.config.ns._.includes;
      hasSchema = ev.config.ns ? schema;
      hasClasses = ev.config.ns ? classes;
    };

  # `home-env` pure helpers (`mkDetectHost`, `mkIntoClassUsers`), paired with Den `614dec5e`.
  checkMkDetectHost =
    d:
    let
      detect = d.home-env.mkDetectHost {
        className = "homeManager";
        optionPath = "home-manager";
      };
      detectNixosOnly = d.home-env.mkDetectHost {
        className = "hjem";
        supportedOses = [ "nixos" ];
        optionPath = "hjem";
      };
      mkHost =
        {
          class ? "nixos",
          enable ? true,
          hasOpt ? true,
          userClasses ? [ "homeManager" ],
        }:
        {
          inherit class;
          users.tux = {
            name = "tux";
            classes = userClasses;
          };
        }
        // lib.optionalAttrs hasOpt {
          home-manager.enable = enable;
          hjem.enable = enable;
        };
    in
    {
      okNixos = detect { host = mkHost { }; };
      okDarwin = detect { host = mkHost { class = "darwin"; }; };
      disabled = detect { host = mkHost { enable = false; }; };
      missingOpt = detect { host = mkHost { hasOpt = false; }; };
      unsupportedOs = detect { host = mkHost { class = "external"; }; };
      wrongClass = detect { host = mkHost { userClasses = [ "user" ]; }; };
      customOsAllowed = detectNixosOnly {
        host = mkHost {
          class = "nixos";
          userClasses = [ "hjem" ];
        };
      };
      customOsRejected = detectNixosOnly {
        host = mkHost {
          class = "darwin";
          userClasses = [ "hjem" ];
        };
      };
    };

  checkMkIntoClassUsers =
    d:
    let
      into = d.home-env.mkIntoClassUsers "homeManager";
      host = {
        name = "igloo";
        class = "nixos";
        users = {
          alice = {
            name = "alice";
            classes = [
              "user"
              "homeManager"
            ];
          };
          bob = {
            name = "bob";
            classes = [ "user" ];
          };
          carol = {
            name = "carol";
            classes = [ "homeManager" ];
          };
        };
      };
      emptyHost = {
        name = "bare";
        class = "nixos";
        users = { };
      };
      summarize = map (x: {
        host = x.host.name;
        user = x.user.name;
      });
    in
    {
      matched = summarize (into { inherit host; });
      empty = summarize (into { host = emptyHost; });
    };

  # Verify `_module.args.den = config.den;` is a plain definition (no `lib.mkDefault`): a user
  # module attempting to override `_module.args.den` is refused as a duplicate (unlike `mkDefault`,
  # under which the user's `{ hijacked = true; }` wins silently).
  evalUserDenArgOverride =
    denInput:
    let
      res = b.tryEval (
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            {
              _module.args.den = {
                hijacked = true;
              };
            }
          ];
        })._module.args.den.hijacked or false
      );
    in
    {
      refused = !res.success;
      hijacked = if res.success then res.value else false;
    };

  checkMakeHomeEnv =
    denInput:
    let
      mkSmug =
        den:
        den.lib.home-env.makeHomeEnv {
          className = "smug";
          optionPath = "smug";
          getModule =
            { inputs, ... }:
            { lib, ... }:
            {
              options.smug.marker = lib.mkOption {
                type = lib.types.str;
                default = inputs.marker or "<none>";
              };
              options.smug.users = lib.mkOption {
                type = lib.types.attrsOf (
                  lib.types.submoduleWith {
                    modules = [
                      { config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; }
                    ];
                  }
                );
                default = { };
              };
            };
          forwardPathFn =
            { user, ... }:
            [
              "smug"
              "users"
              user.userName
            ];
          schemaIncludes = [
            {
              nixos.environment.etc."smug-host".text = "from-schema";
            }
          ];
        };

      evalSmug =
        extraWithEnv:
        lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
            marker = "passed-input";
          };
          modules = [
            denInput.flakeModule
            (
              { den, ... }:
              let
                env = mkSmug den;
              in
              {
                imports = [ (extraWithEnv env) ];
                den.schema.host.imports = [ env.hostConf ];
                den.schema.host.includes = [ env.battery ];
                den.schema.user.includes = [ env.userDetect ];
                den.classes.smug.description = "author custom home env";
                den.hosts.x86_64-linux.igloo.users.tux.classes = [ "smug" ];
                den.hosts.x86_64-linux.off = {
                  smug.enable = false;
                  users.tux.classes = [ "smug" ];
                };
                den.hosts.x86_64-linux.ext = {
                  class = "external";
                  users.tux.classes = [ "smug" ];
                };
                den.aspects.tux.smug.FROM = "tux";
                den.default.nixos.system.stateVersion = "25.11";
                den.migrations.user-host-content.acknowledged = true;
              }
            )
          ];
        };

      baseEv = evalSmug (_: { });
      igloo = baseEv.config.flake.nixosConfigurations.igloo.config;
      off = baseEv.config.flake.nixosConfigurations.off.config;
      extModThrows = !(b.tryEval (b.deepSeq (lib.evalModules { modules = [ baseEv.config.den.hosts.x86_64-linux.ext.smug.module ]; }).config true)).success;

      denyEv = evalSmug (_: {
        den.aspects.igloo.admits.default = "deny";
      });
      denyRefuses = !(b.tryEval (b.deepSeq (denyEv.config.flake.nixosConfigurations.igloo.config.smug.users.tux.FROM or "<missing>") true)).success;

      envKeys = b.attrNames (mkSmug baseEv.config.den);
    in
    {
      inherit envKeys extModThrows denyRefuses;
      tuxFrom = igloo.smug.users.tux.FROM or "<missing>";
      offHasSmug = off ? smug;
      hostSchemaEtc = igloo.environment.etc."smug-host".text or "<missing>";
      markerFromInputs = igloo.smug.marker;
    };

  badMakeHomeEnvEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "path = forwardPathFn { inherit host user; };";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-make-home-env-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings
            [ from ]
            [ "path = [ \"smug\" \"users\" \"wrong\" ];" ]
            rawLib
        )
      );
      badEntry = b.toFile "bad-make-home-env-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badMakeHomeEnvEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  # External & renamed namespace import, multi-source list merge, re-export, class merge, and
  # `_`/`provides` alias preservation (paired live against Den `614dec5e`).
  checkExternalNamespaces =
    denInput:
    let
      evalMods =
        extraInputs: mods:
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          }
          // extraInputs;
          modules = [ denInput.flakeModule ] ++ mods;
        }).config;

      # 1. Publisher exports `tools` (including a custom class declaration).
      publisher = (evalMods { } [
        (
          { inputs, tools, ... }:
          {
            imports = [ (inputs.den.namespace "tools" true) ];
            tools.classes.teamCls.description = "from team";
            tools.editor.nixos.environment.etc."editor.txt".text = "team editor";
            tools.workstation.includes = [ tools.editor ];
          }
        )
      ]).flake;

      # 2. Consumer imports `tools`, extends `tools.workstation`, and re-exports.
      consumer = evalMods { team-config = publisher; } [
        (
          { inputs, tools, ... }:
          {
            imports = [ (inputs.den.namespace "tools" [ inputs.team-config true ]) ];
            tools.workstation.nixos.environment.etc."site.txt".text = "local setup";
            den.default.nixos.system.stateVersion = "25.11";
            den.hosts.x86_64-linux.igloo = { };
            den.aspects.igloo.includes = [ tools.workstation ];
          }
        )
      ];

      # 3. Downstream re-imports the re-exported namespace.
      downstream = evalMods { team-config = consumer.flake; } [
        (
          { inputs, tools, ... }:
          {
            imports = [ (inputs.den.namespace "tools" [ inputs.team-config ]) ];
            den.default.nixos.system.stateVersion = "25.11";
            den.hosts.x86_64-linux.igloo = { };
            den.aspects.igloo.includes = [ tools.workstation ];
          }
        )
      ];

      # 4. Renamed namespace import (`tools` -> `mytools`) + local extension.
      renamed = evalMods { } [
        (
          { inputs, mytools, ... }:
          {
            imports = [
              (inputs.den.namespace "mytools" [
                { denful.mytools = publisher.denful.tools; }
                true
              ])
            ];
            mytools.workstation.nixos.environment.etc."renamed.txt".text = "via-mytools";
            den.default.nixos.system.stateVersion = "25.11";
            den.hosts.x86_64-linux.igloo = { };
            den.aspects.igloo.includes = [ mytools.workstation ];
          }
        )
      ];

      # 5. Multiple sources + local all setting a list option (`boot.kernelParams`) without conflict.
      srcA.denful.gear.kit.nixos.boot.kernelParams = [ "from-A" ];
      srcB.denful.gear.kit.nixos.boot.kernelParams = [ "from-B" ];
      multi = evalMods { } [
        (
          { inputs, gear, ... }:
          {
            imports = [
              (inputs.den.namespace "gear" [
                srcA
                srcB
                true
              ])
            ];
            gear.kit.nixos.boot.kernelParams = [ "local" ];
            gear.root.provides.branch.provides.leaf.nixos.time.timeZone = "UTC";
            den.default.nixos.system.stateVersion = "25.11";
            den.hosts.x86_64-linux.igloo = { };
            den.aspects.igloo.includes = [ gear.kit ];
          }
        )
      ];

      # 6. Merge & conflict semantics across external + local:
      #    - conflicting `name` refuses on BOTH `.name` read and delivery (`den.ful.gear.kit.name`)
      #    - conflicting `description` refuses on `.description` read (`den.ful.gear.kit.description`)
      #    - same explicit `name`, both unnamed, solo foreign/local `name`, independent `den.aspects.kit`
      #    - declared user class (`den.classes.myCustom`) merges list options across external + local
      tryRead = v: (b.tryEval (b.deepSeq v v)).success;
      mkMergeCase =
        extKit: locKit:
        let
          src.denful.gear.kit = extKit;
          ev = evalMods { } [
            (
              { inputs, gear, ... }:
              {
                imports = [ (inputs.den.namespace "gear" [ src true ]) ];
                gear.kit = locKit;
                den.default.nixos.system.stateVersion = "25.11";
                den.hosts.x86_64-linux.igloo = { };
                den.aspects.igloo.includes = [ gear.kit ];
              }
            )
          ];
          nameOk = tryRead ev.den.ful.gear.kit.name;
          descOk = tryRead ev.den.ful.gear.kit.description;
          deliveryOk = tryRead ev.flake.nixosConfigurations.igloo.config.boot.kernelParams;
        in
        {
          inherit nameOk descOk deliveryOk;
          nameVal = if nameOk then ev.den.ful.gear.kit.name else "ERR";
          params =
            if deliveryOk then
              lib.sort builtins.lessThan (
                builtins.filter (p: lib.hasPrefix "ns-" p) ev.flake.nixosConfigurations.igloo.config.boot.kernelParams
              )
            else
              "ERR";
        };
      indepEv =
        let
          src.denful.gear.kit.nixos.boot.kernelParams = [ "ns-F" ];
        in
        evalMods { } [
          (
            {
              inputs,
              den,
              gear,
              ...
            }:
            {
              imports = [ (inputs.den.namespace "gear" [ src ]) ];
              den.default.nixos.system.stateVersion = "25.11";
              den.hosts.x86_64-linux.igloo = { };
              den.aspects.kit.nixos.boot.kernelParams = [ "ns-aspect" ];
              den.aspects.igloo.includes = [
                den.aspects.kit
                gear.kit
              ];
            }
          )
        ];
      customClassEv =
        let
          src.denful.gear.kit.myCustom.items = [ "ext" ];
        in
        evalMods { } [
          (
            { inputs, gear, ... }:
            {
              imports = [ (inputs.den.namespace "gear" [ src true ]) ];
              den.classes.myCustom.description = "custom user class";
              gear.kit.myCustom.items = [ "loc" ];
            }
          )
        ];
      customClassItems =
        lib.sort builtins.lessThan
          (lib.evalModules {
            modules = [
              {
                options.items = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
              }
              (customClassEv.den.lib.aspects.resolve "myCustom" customClassEv.den.ful.gear.kit)
            ];
          }).config.items;

      # 7. Declared attributes in namespaces (local, external, both sides, mkDefault,
      #    default overridden, wrong type, re-export, misspelt open vs strict)
      evalAttrCase =
        extKit: locKit: extraMod:
        let
          src.denful.gear.kit = extKit;
          ev = evalMods { } [
            (
              { inputs, gear, ... }:
              {
                imports = [ (inputs.den.namespace "gear" [ src true ]) ];
                den.attributes.rank.type = lib.types.int;
                gear.kit = locKit;
                den.default.nixos.system.stateVersion = "25.11";
                den.hosts.x86_64-linux.igloo = { };
                den.aspects.igloo = {
                  includes = [ gear.kit ];
                  nixos =
                    {
                      rank ? [ ],
                      ...
                    }:
                    {
                      environment.etc."rank.txt".text = builtins.toJSON (lib.sort builtins.lessThan rank);
                    };
                };
              }
            )
            extraMod
          ];
          r = b.tryEval (
            b.deepSeq ev.flake.nixosConfigurations.igloo.config.environment.etc."rank.txt".text
              ev.flake.nixosConfigurations.igloo.config.environment.etc."rank.txt".text
          );
        in
        if r.success then { ok = true; val = r.value; } else { ok = false; };
      attrPub = (evalMods { } [
        (
          { inputs, gear, ... }:
          {
            imports = [ (inputs.den.namespace "gear" true) ];
            den.attributes.rank.type = lib.types.int;
            gear.kit.rank = 5;
          }
        )
      ]).flake;
      attrReExport =
        let
          ev = evalMods { } [
            (
              { inputs, gear, ... }:
              {
                imports = [ (inputs.den.namespace "gear" [ attrPub ]) ];
                den.attributes.rank.type = lib.types.int;
                gear.kit.rank = 7;
                den.default.nixos.system.stateVersion = "25.11";
                den.hosts.x86_64-linux.igloo = { };
                den.aspects.igloo = {
                  includes = [ gear.kit ];
                  nixos =
                    {
                      rank ? [ ],
                      ...
                    }:
                    {
                      environment.etc."rank.txt".text = builtins.toJSON (lib.sort builtins.lessThan rank);
                    };
                };
              }
            )
          ];
          r = b.tryEval (
            b.deepSeq ev.flake.nixosConfigurations.igloo.config.environment.etc."rank.txt".text
              ev.flake.nixosConfigurations.igloo.config.environment.etc."rank.txt".text
          );
        in
        if r.success then r.value else "ERR";
      strictMisspeltEv = evalMods { } [
        (
          {
            inputs,
            den,
            gear,
            ...
          }:
          {
            imports = [ (inputs.den.namespace "gear" true) ];
            den.schema.aspect = den.lib.strict;
            den.attributes.rank.type = lib.types.int;
            gear.kit.rnk = 3;
          }
        )
      ];

      # Regression 1 (`c3.namespace-schemas` & `internal.performance.namespace`):
      # An undeclared class key (`funny.names = [ "hello" ]`) on a namespace aspect must NOT
      # receive injected aspect defaults (`_`, `provides`, `includes`, `name`, ...).
      undeclaredClassEv = evalMods { } [
        (denInput.namespace "aux" [ ])
        {
          aux.my-aspect.funny.names = [ "hello" ];
        }
      ];
      undeclaredClassNames =
        (lib.evalModules {
          modules = [
            {
              options.names = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
              };
            }
            (undeclaredClassEv.den.lib.aspects.resolve "funny" undeclaredClassEv.den.ful.aux.my-aspect)
          ];
        }).config.names;

      # Regression 2 (`deadbugs.issue-352`):
      # Exported function providers preserve `lib.functionArgs` across internal, raw `denful`,
      # and external namespace import.
      issue352Src = evalMods { } [
        (denInput.namespace "test" true)
        {
          test.aspect.provides.host =
            { host, ... }:
            {
              nixos.environment.sessionVariables.TEST_HOST = host.name;
            };
        }
      ];
      issue352Ext = evalMods { } [
        (denInput.namespace "test" [ issue352Src.flake ])
      ];

      igC = consumer.flake.nixosConfigurations.igloo.config;
      igD = downstream.flake.nixosConfigurations.igloo.config;
      igR = renamed.flake.nixosConfigurations.igloo.config;
      igM = multi.flake.nixosConfigurations.igloo.config;
      hasParam =
        p: builtins.elem p igM.boot.kernelParams;
    in
    {
      consumerEditor = igC.environment.etc."editor.txt".text or null;
      consumerSite = igC.environment.etc."site.txt".text or null;
      consumerMergedClass = consumer.den.classes ? teamCls;
      consumerExported = (consumer.flake.denful or { }) ? tools;
      downstreamEditor = igD.environment.etc."editor.txt".text or null;
      downstreamSite = igD.environment.etc."site.txt".text or null;
      downstreamExported = (downstream.flake.denful or { }) ? tools;
      renamedEditor = igR.environment.etc."editor.txt".text or null;
      renamedLocal = igR.environment.etc."renamed.txt".text or null;
      renamedExported = (renamed.flake.denful or { }) ? mytools;
      multiFromA = hasParam "from-A";
      multiFromB = hasParam "from-B";
      multiLocal = hasParam "local";
      providesUnderscoreAlias = multi.den.ful.gear.root._.branch._.leaf ? nixos;
      conflictName = mkMergeCase {
        name = "foreign";
        nixos.boot.kernelParams = [ "ns-F" ];
      } {
        name = "local";
        nixos.boot.kernelParams = [ "ns-L" ];
      };
      conflictDesc = mkMergeCase {
        description = "d-F";
        nixos.boot.kernelParams = [ "ns-F" ];
      } {
        description = "d-L";
        nixos.boot.kernelParams = [ "ns-L" ];
      };
      sameName = mkMergeCase {
        name = "same";
        nixos.boot.kernelParams = [ "ns-F" ];
      } {
        name = "same";
        nixos.boot.kernelParams = [ "ns-L" ];
      };
      bothUnnamed = mkMergeCase { nixos.boot.kernelParams = [ "ns-F" ]; } {
        nixos.boot.kernelParams = [ "ns-L" ];
      };
      soloForeignName = mkMergeCase {
        name = "foreign";
        nixos.boot.kernelParams = [ "ns-F" ];
      } { nixos.boot.kernelParams = [ "ns-L" ]; };
      soloLocalName = mkMergeCase { nixos.boot.kernelParams = [ "ns-F" ]; } {
        name = "local";
        nixos.boot.kernelParams = [ "ns-L" ];
      };
      indepAspect = lib.sort builtins.lessThan (
        builtins.filter (p: lib.hasPrefix "ns-" p) indepEv.flake.nixosConfigurations.igloo.config.boot.kernelParams
      );
      inherit customClassItems;
      attrLocalOnly = evalAttrCase { } { rank = 3; } { };
      attrExtOnly = evalAttrCase { rank = 3; } { } { };
      attrBothSame = evalAttrCase { rank = 3; } { rank = 3; } { };
      attrBothDiff = evalAttrCase { rank = 3; } { rank = 4; } { };
      attrDefaulted = evalAttrCase { rank = lib.mkDefault 7; } { } { };
      attrDefaultOverridden = evalAttrCase { rank = lib.mkDefault 7; } { rank = 9; } { };
      attrWrongType = evalAttrCase { } { rank = "bad"; } { };
      attrMisspeltOpen = evalAttrCase { } { rnk = 3; } { };
      attrMisspeltStrict = {
        listsRnk = builtins.elem "rnk" (builtins.attrNames strictMisspeltEv.den.ful.gear.kit);
        readRnkOk = (b.tryEval (b.seq strictMisspeltEv.den.ful.gear.kit.rnk true)).success;
      };
      inherit attrReExport;
      inherit undeclaredClassNames;
      issue352Internal = lib.functionArgs issue352Src.den.ful.test.aspect.provides.host;
      issue352Raw = lib.functionArgs issue352Src.flake.denful.test.aspect.provides.host;
      issue352External = lib.functionArgs issue352Ext.den.ful.test.aspect.provides.host;
    };

  badNsOpenClassEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "else if builtins.all (v: isPlainAttrs (unwrapProp v)) sampleVals then\n          mkNsOpenAttrsType chain key";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-ns-open-class-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings [ from ] [
            "else if builtins.all (v: isPlainAttrs (unwrapProp v)) sampleVals then\n          nsAspectType"
          ] rawLib
        )
      );
      badEntry = b.toFile "bad-ns-open-class-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badNsOpenClassEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  badNsProviderFnArgsEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "if builtins.length defs == 1 && lib.isFunction (builtins.head defs).value then\n              (builtins.head defs).value\n            else\n              sub.merge";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-ns-provider-fnargs-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings [ from ] [
            "if false then\n              (builtins.head defs).value\n            else\n              sub.merge"
          ] rawLib
        )
      );
      badEntry = b.toFile "bad-ns-provider-fnargs-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badNsProviderFnArgsEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  badExternalNsEntry = seedEntry "bad-external-ns"
    "sourceModules = map (denful: { config.den.ful.\${name} = stripAliases denful; }) denfuls;"
    "sourceModules = [ ];";

  badNsConflictEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "name = lib.mkOption {\n                type = lib.types.str;\n                default = name;\n                description = \"Aspect name\";";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-ns-conflict-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings
            [ from ]
            [ "name = lib.mkOption {\n              type = lib.mkOptionType { name = \"lastStr\"; check = builtins.isString; merge = _: defs: (lib.last defs).value; };\n              default = name;\n              description = \"Aspect name\";" ]
            rawLib
        )
      );
      badEntry = b.toFile "bad-ns-conflict-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badNsConflictEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  badNsAttrEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "else if (den.attributes or { }) ? \${key} then";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-ns-attr-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings [ from ] [ "else if false && (den.attributes or { }) ? \${key} then" ] rawLib
        )
      );
      badEntry = b.toFile "bad-ns-attr-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badNsAttrEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  badMkDefaultEntry = seedEntry "bad-mkdefault-den-arg"
    "key = \"den#flakeModule\";\n          _module.args.den = config.den;"
    "key = \"den#flakeModule\";\n          _module.args.den = defaultLib.mkDefault config.den;";

  checkUserRegistry =
    denInput:
    let
      evalCase =
        extraMods:
        let
          ev = lib.evalModules {
            specialArgs.inputs = {
              nixpkgs = nixpkgsInput;
              den = denInput;
              self = { };
            };
            modules = [
              denInput.flakeModule
              (
                { lib, ... }:
                {
                  options.den.users.registry = lib.mkOption {
                    type = lib.types.attrsOf lib.types.raw;
                    default = { };
                  };
                  config.den.users.registry.alice = { };
                  config.den.hosts.x86_64-linux.igloo.users.tux = { };
                }
              )
            ] ++ extraMods;
          };
          d = ev.config.den;
        in
        {
          onHost = b.attrNames d.hosts.x86_64-linux.igloo.users;
          denUsersNames = b.attrNames d.users;
          inventory = b.attrNames d.__userRegistry.defs;
          declared = d.__userRegistry.declared;
          tuxDefsIsList = b.isList (d.__userRegistry.defs.tux or [ ]);
          tuxDefs = d.__userRegistry.defs.tux or [ ];
        };
    in
    {
      declaredOnly = evalCase [ ];
      besideRealUser = evalCase [
        { den.users.tux.shell = "zsh"; }
        { den.users.tux.description = "penguin"; }
        { den.users.tux = lib.mkIf true { extra = "cond"; }; }
      ];
    };

  badUserRegistryEntry = seedEntry "bad-user-registry"
    "inherit defs;\n                  declared = declaredUserOpts;"
    "defs = core.registry.users or { };\n                  declared = declaredUserOpts;";

  # `den.lib.resolveEntity` twin covering all 4 programs (`plain`, `fn`,
  # `nested`, `excluded`), BOTH `r39test.nix` programs (explicit overridden `host = iceberg`
  # beside `user = igloo.users.tux` vs ordinary `user`, and `resolveEntity "default" {}`),
  # missing-binding refusal, `flake`, and custom non-entity `terranix`.
  checkResolveEntity =
    denInput:
    let
      evalProof =
        mod:
        lib.sort builtins.lessThan
          (lib.evalModules {
            modules = [
              mod
              {
                options.proof = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                };
                config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
              }
            ];
          }).config.proof;

      runH4 =
        mode:
        let
          ev = lib.evalModules {
            specialArgs.inputs = {
              nixpkgs = nixpkgsInput;
              den = denInput;
              self = { };
            };
            modules = [
              denInput.flakeModule
              (
                { den, ... }:
                {
                  den.hosts.x86_64-linux.igloo =
                    lib.optionalAttrs (mode == "nested") { aspect = den.aspects.role.child; }
                    // lib.optionalAttrs (mode == "excluded") {
                      includes = [ den.aspects.mark ];
                      excludes = [ den.aspects.mark ];
                    };
                  den.aspects.mark.nixos.proof = [ "mark" ];
                  den.aspects.role.child = { host, ... }: { nixos.proof = [ host.name ]; };
                  den.aspects.igloo =
                    if mode == "fn" then
                      ({ host, ... }: { nixos.proof = [ host.name ]; })
                    else
                      { nixos.proof = [ "base" ]; };
                }
              )
            ];
          };
          d = ev.config.den;
          host = d.hosts.x86_64-linux.igloo;
          tree = d.lib.resolveEntity "host" { inherit host; };
        in
        {
          keys = b.attrNames tree;
          kind = tree.__entityKind;
          name = tree.name;
          proof = evalProof (d.lib.aspects.resolve "nixos" tree);
        };

      # `r39test.nix` programs: explicit overridden `host = iceberg` beside `user = igloo.users.tux`,
      # ordinary `user = igloo.users.tux`, and `resolveEntity "default" {}` with `den.default`.
      evR39 = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = denInput;
          self = { };
        };
        modules = [
          denInput.flakeModule
          {
            den.default.nixos.proof = [ "default" ];
            den.hosts.x86_64-linux.igloo.users.tux = { };
            den.hosts.x86_64-linux.iceberg = { };
            den.aspects.tux = { host, user, ... }: { nixos.proof = [ host.name user.name ]; };
          }
        ];
      };
      dr = evR39.config.den;
      igloo = dr.hosts.x86_64-linux.igloo;
      iceberg = dr.hosts.x86_64-linux.iceberg;
      tux = igloo.users.tux;
      rUserOrdinary = dr.lib.resolveEntity "user" { user = tux; };
      rUserOverride = dr.lib.resolveEntity "user" {
        host = iceberg;
        user = tux;
      };
      rDefault = dr.lib.resolveEntity "default" { };
      rFlake = dr.lib.resolveEntity "flake" { };
      rCustom = dr.lib.resolveEntity "terranix" { env = "prod"; };
      handlerResume =
        h:
        (h {
          param = null;
          state = { };
        }).resume;
      modFlake = dr.lib.aspects.resolve "flake" rFlake;
    in
    {
      plain = runH4 "plain";
      fn = runH4 "fn";
      nested = runH4 "nested";
      excluded = runH4 "excluded";
      userOrdinaryKeys = b.attrNames rUserOrdinary;
      userOrdinaryHost = (handlerResume rUserOrdinary.__scopeHandlers.host).name;
      userOrdinaryProof = evalProof (dr.lib.aspects.resolve "nixos" rUserOrdinary);
      userOverrideHost = (handlerResume rUserOverride.__scopeHandlers.host).name;
      userOverrideProof = evalProof (dr.lib.aspects.resolve "nixos" rUserOverride);
      defaultKeys = b.attrNames rDefault;
      defaultProof = evalProof (dr.lib.aspects.resolve "nixos" rDefault);
      flakeKeys = b.attrNames rFlake;
      flakeModIsAttrs = b.isAttrs modFlake;
      customKeys = b.attrNames rCustom;
      customEnv = handlerResume rCustom.__scopeHandlers.env;
    };

  badResolveEntityEntry = seedEntry "bad-resolve-entity"
    "(core.resolveEntity kind augmentedCtx) // { meta = { }; }"
    "(core.resolveEntity kind augmentedCtx)";

  badResolveEntityOverrideEntry = seedEntry "bad-resolve-entity-override"
    "if entity ? \${k} && !(ctx ? \${k}) then acc // { \${k} = entity.\${k}; } else acc\n                          ) { } entityKinds\n                        else\n                          { };\n                      augmentedCtx = derivedBindings // ctx;"
    "if entity ? \${k} then acc // { \${k} = entity.\${k}; } else acc\n                          ) { } entityKinds\n                        else\n                          { };\n                      augmentedCtx = ctx // derivedBindings;";

  # Open `options.den.lib` submodule (mirrors Den's `nix/nixModule/lib.nix` and `nvf-standalone`):
  # - two modules adding different names merge cleanly
  # - same name defined twice conflicts (as Den)
  # - shadowing a built-in `den.lib` name conflicts (as Den)
  # - module using `den.lib` (both built-in and its own `den.lib.nvf.*`) while extending it
  checkExtensibleDenLib =
    denInput:
    let
      evalMods =
        mods:
        lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [ denInput.flakeModule ] ++ mods;
        };
      diffMods = evalMods [
        { den.lib.alpha = "a"; }
        { den.lib.beta = "b"; }
      ];
      sameTwice = evalMods [
        { den.lib.dup = 1; }
        { den.lib.dup = 2; }
      ];
      sameAttrSplit = evalMods [
        { den.lib.nvf.package = "pkg"; }
        { den.lib.nvf.module = "mod"; }
      ];
      shadowBuiltin = evalMods [
        { den.lib.strict = { isStrict = false; }; }
      ];
      selfRef = evalMods [
        (
          { den, ... }:
          {
            den.lib.nvf.package = x: "pkg:${den.lib.nvf.module x}:${lib.boolToString den.lib.strict.isStrict}";
            den.lib.nvf.module = x: "mod:${x}";
          }
        )
      ];
      tryOk = v: (b.tryEval (b.deepSeq v v)).success;
    in
    {
      diffAlpha = diffMods.config.den.lib.alpha;
      diffBeta = diffMods.config.den.lib.beta;
      diffKeepsStrict = diffMods.config.den.lib.strict.isStrict;
      sameTwiceOk = tryOk sameTwice.config.den.lib.dup;
      sameAttrSplit = sameAttrSplit.config.den.lib.nvf;
      shadowBuiltinStrict = shadowBuiltin.config.den.lib.strict.isStrict;
      selfRefVal = selfRef.config.den.lib.nvf.package "vim";
    };

  badNsDuplicateEntry = seedEntry "bad-ns-duplicate"
    "imports = sourceModules ++ [\n            (lib.mkAliasOptionModule [ name ] [ \"den\" \"ful\" name ])"
    "key = \"den#namespace.\${name}\";\n          imports = sourceModules ++ [\n            (lib.mkAliasOptionModule [ name ] [ \"den\" \"ful\" name ])";

  badNsOriginChainEntry =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "options.denChain = lib.mkOption {\n                    type = nsAspectChainType;\n                    default = childChain;";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-ns-origin-chain-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings [ from ] [
            "options.denChain = lib.mkOption {\n                    type = nsAspectChainType;\n                    default = null;"
          ] rawLib
        )
      );
      badEntry = b.toFile "bad-ns-origin-chain-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
    in
    assert lib.assertMsg (n == 1) "badNsOriginChainEntry: anchor occurs ${toString n} times";
    import badEntry {
      gen.lib.roster = h.r;
      nixpkgs = nixpkgsInput;
    };

  # Finding 5 (entry.nix duplicate `inputs.den.namespace` refusal) & Option A origin/path
  # (`name` + `meta.denChain = chain ++ [ name ]` on top, external, renamed, direct nested, and
  # `provides` entries; unmodified inclusion and `gear.kit // { nixos = new; }` preserved without
  # `meta.aspect-chain` contradiction, orphan-leaf error, or point-89 regression).
  checkNsDuplicateRefused =
    denInput:
    let
      mkExt =
        nsName: mod:
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            (denInput.namespace nsName true)
            mod
          ];
        }).config.flake;
      evalOne =
        mods:
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            {
              den.default.nixos.system.stateVersion = "25.11";
              den.hosts.x86_64-linux.igloo = { };
            }
          ] ++ mods;
        }).config;
      src1 = mkExt "gear" (
        { gear, ... }:
        {
          gear.kit.nixos.environment.etc."g1".text = "g1";
        }
      );
      src2 = mkExt "gear" (
        { gear, ... }:
        {
          gear.pot.nixos.environment.etc."g2".text = "g2";
        }
      );
      dup = b.tryEval (
        b.deepSeq
          (evalOne [
            (denInput.namespace "gear" [ src1 ])
            (denInput.namespace "gear" [ src2 ])
          ]).den.ful.gear
          true
      );
      oneList = evalOne [
        (denInput.namespace "gear" [
          src1
          src2
        ])
        (
          { gear, ... }:
          {
            den.aspects.igloo.includes = [
              gear.kit
              gear.pot
            ];
          }
        )
      ];
    in
    {
      duplicateRefused = !dup.success;
      oneListBothDelivered = [
        oneList.flake.nixosConfigurations.igloo.config.environment.etc."g1".text
        oneList.flake.nixosConfigurations.igloo.config.environment.etc."g2".text
      ];
    };

  checkNsOriginAndPath =
    denInput:
    let
      mkExt =
        nsName: mod:
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            (denInput.namespace nsName true)
            mod
          ];
        }).config.flake;
      evalOne =
        mods:
        (lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            {
              den.default.nixos.system.stateVersion = "25.11";
              den.hosts.x86_64-linux.igloo = { };
            }
          ] ++ mods;
        }).config;
      gearFlake = mkExt "gear" (
        { gear, ... }:
        {
          gear.kit = {
            nixos.environment.etc."g".text = "orig";
            sub.nixos.environment.etc."s".text = "sub";
            provides.p = {
              nixos.environment.etc."p".text = "p";
              provides.q.nixos.environment.etc."q".text = "q";
            };
          };
        }
      );
      gearFlake2 = mkExt "gear" (
        { gear, ... }:
        {
          gear.kit.nixos.environment.etc."g2".text = "from-src2";
        }
      );
      c = evalOne [
        (denInput.namespace "gear" [
          gearFlake
          gearFlake2
        ])
        (denInput.namespace "mygear" [ { denful.mygear = gearFlake.denful.gear; } ])
        (denInput.namespace "localns" false)
        (
          { gear, localns, ... }:
          {
            den.hosts.x86_64-linux.igloo2 = { };
            localns.entry = {
              nixos.environment.etc."loc".text = "loc";
              sub.nixos.environment.etc."loc-sub".text = "loc-sub";
              provides.p.nixos.environment.etc."loc-p".text = "loc-p";
            };
            den.aspects.igloo.includes = [ gear.kit ];
            den.aspects.igloo2.includes = [
              (gear.kit // { nixos.environment.etc."g".text = "overridden"; })
            ];
          }
        )
      ];
      originPath =
        a:
        if a ? meta && builtins.isAttrs a.meta && (a.meta.denChain or null) != null then
          a.meta.denChain
        else if a ? __aspectChain && a.__aspectChain != null then
          a.__aspectChain
        else
          (a.meta.aspect-chain or [ ]) ++ [ (a.name or (a.meta.name or null)) ];
    in
    {
      extKitName = c.den.ful.gear.kit.name;
      extKitPath = originPath c.den.ful.gear.kit;
      extSubPath = originPath c.den.ful.gear.kit.sub;
      extProvPName = c.den.ful.gear.kit.provides.p.name;
      extProvPPath = originPath c.den.ful.gear.kit.provides.p;
      extProvQName = c.den.ful.gear.kit.provides.p.provides.q.name;
      extProvQPath = originPath c.den.ful.gear.kit.provides.p.provides.q;
      renamedKitPath = originPath c.den.ful.mygear.kit;
      renamedSubPath = originPath c.den.ful.mygear.kit.sub;
      renamedProvPPath = originPath c.den.ful.mygear.kit.provides.p;
      localName = c.den.ful.localns.entry.name;
      localPath = originPath c.den.ful.localns.entry;
      localSubPath = originPath c.den.ful.localns.entry.sub;
      localProvPName = c.den.ful.localns.entry.provides.p.name;
      localProvPPath = originPath c.den.ful.localns.entry.provides.p;
      plainEntryDelivered = [
        c.flake.nixosConfigurations.igloo.config.environment.etc."g".text
        c.flake.nixosConfigurations.igloo.config.environment.etc."g2".text
      ];
      overrideEntryDelivered = c.flake.nixosConfigurations.igloo2.config.environment.etc."g".text;
    };

  badExtensibleDenLibEntry = seedEntry "bad-extensible-den-lib"
    "type = lib.types.submodule {\n                freeformType = lib.types.lazyAttrsOf lib.types.unspecified;\n              };"
    "type = lib.types.raw;\n              readOnly = true;";

  # `den.ctx` compatibility shim paired live against Den `614dec5e`:
  # - two separate modules setting a list option (`boot.kernelParams = ["probe-a"]` + `["probe-b"]`)
  # - `mkMerge` + `mkIf` (true/false with throwing dead branch) + `mkForce` at ctx and class levels
  # - `into` stripped while sibling class settings still forward
  # - `den.ctx.default` lazy (unwalked, zero effect, no throw on `default = throw ...`)
  # - `den.ctx.host.provides.to-users`, `den.ctx.user.user`, `den.ctx.user.homeManager`
  # - empty `excludes = [ ]` clean no-op
  # - function-valued `den.ctx.host = { host }: ...` refused
  # - crossing scopes (`den.ctx.user.nixos` with `user-host-content.acknowledged = true` vs `user-aspects`)
  # - does NOT populate `den.aspects`
  checkCtxShim =
    denInput:
    let
      evalMods =
        mods:
        lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = denInput;
            self = { };
          };
          modules = [
            denInput.flakeModule
            {
              den.default.nixos.system.stateVersion = "25.11";
              den.default.homeManager.home.stateVersion = "25.11";
              den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" ];
            }
          ] ++ mods;
        };

      # 1. Two separate modules setting `boot.kernelParams` + `time.timeZone` + `into` + `includes` + `mkMerge`/`mkIf` + `den.ctx.default`
      multi = evalMods [
        (
          { den, ... }:
          {
            den.aspects.shared.provides.to-users.user.extraGroups = [ "audio" ];
            den.ctx.host.nixos.boot.kernelParams = [ "probe-a" ];
            den.ctx.host.nixos.time.timeZone = "UTC";
            den.ctx.host.into.peer = { host }: [ ];
            den.ctx.host.includes = [
              den.batteries.hostname
              den.aspects.shared
            ];
            den.ctx.host.provides.user = { host, user }: { nixos.environment.etc.old-cross.text = host.name; };
            den.ctx.user.user.extraGroups = [ "wheel" ];
            den.ctx.default.nixos.environment.etc.from-ctx-default.text = "yes";
          }
        )
        {
          den.ctx.host.nixos.boot.kernelParams = [ "probe-b" ];
          den.ctx.host.excludes = [ ];
        }
        {
          den.ctx.host = lib.mkMerge [
            { nixos.boot.kernelParams = [ "merge-1" ]; }
            (lib.mkIf true { nixos.boot.kernelParams = [ "if-true" ]; })
            (lib.mkIf false { nixos.time.timeZone = throw "dead-ctx-branch"; })
          ];
        }
      ];
      igM = multi.config.flake.nixosConfigurations.igloo.config;
      hasP = p: builtins.elem p igM.boot.kernelParams;

      # 2. `mkForce` on `den.ctx.host` (overrides lower-priority `den.ctx.host` without wiping channels)
      forcedCtx = evalMods [
        { den.ctx.host = { nixos.time.timeZone = "UTC"; }; }
        { den.ctx.host = lib.mkForce { nixos.time.timeZone = "EST"; }; }
      ];

      # 3. `mkForce` inside class module across two modules
      forcedClass = evalMods [
        { den.ctx.host.nixos.time.timeZone = "UTC"; }
        { den.ctx.host.nixos.time.timeZone = lib.mkForce "PST"; }
      ];

      # 4. `mkIf false` on entire `den.ctx.host` and unwalked `den.ctx.default` (must not throw or force)
      allFalse = evalMods [
        {
          den.ctx.host = lib.mkIf false { nixos.time.timeZone = throw "all-false-dead"; };
          den.ctx.default = throw "unwalked-default-ctx-must-stay-lazy";
        }
      ];

      # 5. Crossing scopes: `den.ctx.user.nixos` blocked after acknowledgement unless `user-aspects` opts in
      crossAck = evalMods [
        {
          den.migrations.user-host-content.acknowledged = true;
          den.ctx.user.nixos.environment.etc.from-user.text = "user-val";
        }
      ];
      crossOptIn = evalMods [
        (
          { den, ... }:
          {
            den.migrations.user-host-content.acknowledged = true;
            den.ctx.user.nixos.environment.etc.from-user.text = "user-val";
            den.aspects.igloo.includes = [ den.batteries.user-aspects ];
          }
        )
      ];
    in
    {
      probeA = hasP "probe-a";
      probeB = hasP "probe-b";
      merge1 = hasP "merge-1";
      ifTrue = hasP "if-true";
      timeZone = igM.time.timeZone;
      hostName = igM.networking.hostName;
      tuxGroups = lib.sort builtins.lessThan (igM.users.users.tux.extraGroups or [ ]);
      defaultDropped = !(igM.environment.etc ? from-ctx-default);
      crossProviderDropped = !(igM.environment.etc ? old-cross);
      aspectsHasHost = multi.config.den.aspects ? host;
      aspectsHasUser = multi.config.den.aspects ? user;
      forcedCtxTz = forcedCtx.config.flake.nixosConfigurations.igloo.config.time.timeZone;
      forcedClassTz = forcedClass.config.flake.nixosConfigurations.igloo.config.time.timeZone;
      allFalseOk = (allFalse.config.flake.nixosConfigurations.igloo.config.time.timeZone or null) == null;
      crossAckBlocked = !(crossAck.config.flake.nixosConfigurations.igloo.config.environment.etc ? from-user);
      crossOptInDelivered =
        (crossOptIn.config.flake.nixosConfigurations.igloo.config.environment.etc.from-user.text or null)
        == "user-val";
    };

  badCtxShimEntry = seedEntry "bad-ctx-shim"
    "schema = options.den.schema.definitionsWithLocations ++ ctxSchemaDefs ++ ["
    "schema = options.den.schema.definitionsWithLocations ++ [";

  # Wrong-build seeded libraries (`arm-*` must diverge from Den `614dec5e` `expected`).
  badAtCtxLib = seedDenLib "bad-at-ctx" "builtins.removeAttrs ctx [ \"__entityKind\" ]" "ctx";
  badSchemaUtilLib = seedDenLib "bad-schema-util" "((entry.isEntity or false) || (entry.registry or null) != null)" "false";
  badSynthLib = seedDenLib "bad-synth" "builtins.filter (k: !fargs.\${k}) (builtins.attrNames fargs)" "(builtins.attrNames fargs)";
  badNixModuleLib = seedDenLib "bad-nix-module" "imports = [ flakeModule ];" "onlyImports = [ flakeModule ];";
  badNsTypesLib = seedDenLib "bad-ns-types" "builtins.filter (k: !(builtins.elem k structuralKeys)) (builtins.attrNames config)" "[ ]";
  badDetectHostLib = seedDenLib "bad-detect-host" "isEnabled && isOsSupported && hostHasClass" "isEnabled && hostHasClass";
  badIntoUsersLib = seedDenLib "bad-into-users" "lib.filter (u: lib.elem className u.classes) (lib.attrValues host.users)" "(lib.attrValues host.users)";
in
{
  # --- den.lib.acceptance (one cell per exported name, paired with Den `614dec5e`) ---
  acceptance-mutualProviderKey = pair (d: d.acceptance.mutualProviderKey h1);
  acceptance-mutualProviderDefaultKey = pair (d: d.acceptance.mutualProviderDefaultKey h1);
  acceptance-userAspectsKey = pair (d: {
    list = d.acceptance.userAspectsKey h1 [ "tux" ];
    all = d.acceptance.userAspectsKey h1 null;
  });
  acceptance-userAspectsDefaultKey = pair (d: d.acceptance.userAspectsDefaultKey h1);
  acceptance-userAttributesPrefix = pair (d: d.acceptance.userAttributesPrefix h1);
  acceptance-userAttributesKey = pair (d: d.acceptance.userAttributesKey h1 [ "a" "b" ]);
  acceptance-isAcceptanceKey = pair (d: {
    mp = d.acceptance.isAcceptanceKey (d.acceptance.mutualProviderKey h1);
    mpDef = d.acceptance.isAcceptanceKey (d.acceptance.mutualProviderDefaultKey h1);
    ua = d.acceptance.isAcceptanceKey (d.acceptance.userAspectsKey h1 [ "tux" ]);
    uaDef = d.acceptance.isAcceptanceKey (d.acceptance.userAspectsDefaultKey h1);
    uattr = d.acceptance.isAcceptanceKey (d.acceptance.userAttributesKey h1 [ "a" ]);
    host = d.acceptance.isAcceptanceKey "host";
    user = d.acceptance.isAcceptanceKey "user";
  });
  acceptance-acceptedUsers = pair checkAcceptedUsers;
  acceptance-acceptsExplicitly = pair checkAcceptsExplicitly;
  acceptance-accepts = pair checkAccepts;
  acceptance-atCtx = pair checkAtCtx;
  acceptance-export-names = pair (d: b.attrNames d.acceptance);
  acceptance-reads-core-facet = {
    expr = nativeCoreAcceptsCheck;
    expected = {
      users = [ "tux" ];
      tuxAccepted = true;
      pinguAccepted = false;
      rawFacetIgnoredByPublicApi = [ ];
    };
  };

  # --- den.lib.nixModule ---
  nixModule-shape = pair (d: b.attrNames d.nixModule);
  nixModule-standalone = {
    expr = evalStandaloneNixModule nativeEntry;
    expected = evalStandaloneNixModule denMain;
  };
  nixModule-duplicate-den-arg-refused = {
    expr = evalUserDenArgOverride nativeEntry;
    expected = {
      refused = true;
      hijacked = false;
    };
  };

  # --- den.lib.schemaUtil (one cell per exported name, default + custom kinds) ---
  # Note: `core/den-kinds.nix` declares `conf`, `home`, `host`, `user` (not Den's 5 non-entity
  # built-in kinds `default`, `flake`, `flake-parts`, `flake-system`, `fleet`), so `schemaArgKinds`
  # is verified by the exact exclusion/inclusion invariants against Den `614dec5e`.
  schemaUtil-schemaEntityKinds = pair (d: d.schemaUtil.schemaEntityKinds);
  schemaUtil-schemaEntityKindsSet = pair (d: d.schemaUtil.schemaEntityKindsSet);
  schemaUtil-schemaArgKinds = pairCustom (d: {
    excludesConf = !(b.elem "conf" d.schemaUtil.schemaArgKinds);
    excludesAspect = !(b.elem "aspect" d.schemaUtil.schemaArgKinds);
    includesAllEntities = builtins.all (k: b.elem k d.schemaUtil.schemaArgKinds) d.schemaUtil.schemaEntityKinds;
    includesCustomNonEntity = b.elem "note" d.schemaUtil.schemaArgKinds;
    customNonEntityNotEntity = !(b.elem "note" d.schemaUtil.schemaEntityKinds);
  });
  schemaUtil-custom-entity-kinds = pairCustom (d: {
    inherit (d.schemaUtil) schemaEntityKinds schemaEntityKindsSet;
  });

  # --- den.lib.synthesizePolicies ---
  synthesizePolicies-resolveArgsSatisfied = pair checkResolveArgsSatisfied;

  # --- den.lib.aspects introspection helpers (`isMeaningfulName`, `isSyntheticName`,
  #     `isSubmoduleFn`, `isParametricWrapper`, `isParametricContent`) + `policyTypes`
  #     (view on `core/policy-api.nix`'s own `api.registry.type`) ---
  aspects-introspection-helpers =
    let
      checkDenTwin =
        d:
        let
          a = d.aspects;
        in
        {
          meaningful = {
            igloo = a.isMeaningfulName "igloo";
            anon = a.isMeaningfulName "<anon>";
            fnBody = a.isMeaningfulName "<function body>";
            defPrefix = a.isMeaningfulName "[definition 1-entry 1]";
            when = a.isMeaningfulName "<when>";
          };
          synthetic = {
            when = a.isSyntheticName "<when>";
            anon = a.isSyntheticName "<anon>";
            igloo = a.isSyntheticName "igloo";
            leftOnly = a.isSyntheticName "<open";
          };
          submoduleFn = {
            libOnly = a.isSubmoduleFn ({ lib, ... }: { });
            configLib = a.isSubmoduleFn ({ config, lib, ... }: { });
            hostParam = a.isSubmoduleFn ({ host, ... }: { });
            notFn = a.isSubmoduleFn { };
          };
          paramWrapper = {
            fnArgs = a.isParametricWrapper {
              __fn = _: { };
              __args = {
                host = false;
              };
            };
            plain = a.isParametricWrapper { name = "plain"; };
          };
          paramContent = {
            hostFn = a.isParametricContent { value = { host, ... }: { }; };
            configFn = a.isParametricContent { value = { config, ... }: { }; };
            emptyFn = a.isParametricContent { value = _: { }; };
            plainVal = a.isParametricContent { value = { a = 1; }; };
          };
        };
    in
    pair checkDenTwin;

  # Verifies that `isParametricWrapper` and `isParametricContent` tell the truth about REAL
  # core aspect records (`__guard` guard records vs static core aspects) with zero body demand
  # (point-43 documented difference: registered `den.aspects.param = { host, ... }: ...` is the
  # guard record itself in core, answering `true`/`true`, vs `false`/`false` on Den's outer aspect).
  aspects-introspection-core-truth =
    let
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = nativeEntry;
          self = { };
        };
        modules = [
          nativeEntry.flakeModule
          {
            den.hosts.x86_64-linux.igloo = { };
            den.aspects.stat.nixos.time.timeZone = "UTC";
            den.aspects.param = { host, ... }: { nixos = throw "body"; };
            den.aspects.withIncludes.includes = [
              ({ host, ... }: { nixos = throw "inline-body"; })
              { nixos.networking.hostName = "anon"; }
            ];
          }
        ];
      };
      d = ev.config.den;
      a = d.lib.aspects;
      inc0 = b.elemAt d.aspects.withIncludes.includes 0;
      inc1 = b.elemAt d.aspects.withIncludes.includes 1;
    in
    {
      expr = {
        statIsWrapper = a.isParametricWrapper d.aspects.stat;
        paramIsWrapper = a.isParametricWrapper d.aspects.param;
        paramIncludeIsWrapper = a.isParametricWrapper inc0;
        staticIncludeIsWrapper = a.isParametricWrapper inc1;
        paramAsContent = a.isParametricContent { value = d.aspects.param; };
        statAsContent = a.isParametricContent { value = d.aspects.stat; };
      };
      expected = {
        statIsWrapper = false;
        paramIsWrapper = true;
        paramIncludeIsWrapper = true;
        staticIncludeIsWrapper = false;
        paramAsContent = true;
        statAsContent = false;
      };
    };

  aspects-policyTypes =
    let
      check =
        d:
        let
          evPol = lib.evalModules {
            modules = [
              {
                options.p = lib.mkOption {
                  type = d.aspects.policyTypes.policyRegistryType;
                  default = { };
                };
                config.p.myPol = { host, ... }: [ ];
                config.p.wrapped = d.policy.mkPolicy "wrapped" ({ host, ... }: [ ]);
              }
            ];
          };
        in
        {
          policyTypesKeys = b.attrNames d.aspects.policyTypes;
          myPolIsPolicy = evPol.config.p.myPol.__isPolicy;
          myPolName = evPol.config.p.myPol.name;
          myPolFnIsFn = b.isFunction evPol.config.p.myPol.fn;
          wrappedIsPolicy = evPol.config.p.wrapped.__isPolicy;
          wrappedName = evPol.config.p.wrapped.name;
        };
    in
    pair check;

  # --- den.lib.nsTypes + namespace `ns._` bundle + `flake.denful` ---
  flake-denful-default =
    let
      check =
        denInput:
        let
          evEmpty = lib.evalModules {
            specialArgs.inputs = {
              nixpkgs = nixpkgsInput;
              den = denInput;
              self = { };
            };
            modules = [ denInput.flakeModule ];
          };
          evExported = lib.evalModules {
            specialArgs.inputs = {
              nixpkgs = nixpkgsInput;
              den = denInput;
              self = { };
            };
            modules = [
              denInput.flakeModule
              (denInput.namespace "tools" true)
              (
                { tools, ... }:
                {
                  tools.box.nixos.time.timeZone = "UTC";
                }
              )
            ];
          };
        in
        {
          emptyHasDenful = evEmpty.config.flake ? denful;
          emptyDenfulKeys = b.attrNames (evEmpty.config.flake.denful or { });
          exportedHasTools = evExported.config.flake.denful ? tools;
          exportedDropsUnderscore = !(evExported.config.flake.denful.tools ? _);
        };
    in
    {
      expr = check nativeEntry;
      expected = check denMain;
    };
  nsTypes-namespaceType = {
    expr = evalDirectNsType nativeEntry;
    expected = evalDirectNsType denMain;
  };
  nsTypes-namespace-external-and-renamed = {
    expr = checkExternalNamespaces nativeEntry;
    expected = checkExternalNamespaces denMain;
  };
  nsTypes-namespace-bundle = {
    expr = evalNamespaceBundle nativeEntry;
    expected = evalNamespaceBundle denMain;
  };
  namespace-duplicate-refused = {
    expr = checkNsDuplicateRefused nativeEntry;
    expected = checkNsDuplicateRefused denMain;
  };
  namespace-origin-and-path = {
    expr = checkNsOriginAndPath nativeEntry;
    expected = checkNsOriginAndPath denMain;
  };

  # --- den.__userRegistry (`defs` list of raw definitions, `declared`) ---
  userRegistry-defs = {
    expr = checkUserRegistry nativeEntry;
    expected = checkUserRegistry denMain;
  };

  # --- den.lib.home-env (`makeHomeEnv`, `mkDetectHost`, `mkIntoClassUsers`) ---
  home-env-makeHomeEnv = {
    expr = checkMakeHomeEnv nativeEntry;
    expected = checkMakeHomeEnv denMain;
  };
  home-env-mkDetectHost = pair checkMkDetectHost;
  home-env-mkIntoClassUsers = pair checkMkIntoClassUsers;

  # --- den.lib.resolveEntity ---
  resolveEntity = {
    expr = checkResolveEntity nativeEntry;
    expected = checkResolveEntity denMain;
  };
  resolveEntity-missing-binding-refused = {
    expr =
      let
        ev = lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = nativeEntry;
            self = { };
          };
          modules = [
            nativeEntry.flakeModule
            { den.hosts.x86_64-linux.igloo = { }; }
          ];
        };
      in
      !(b.tryEval (b.seq (ev.config.den.lib.resolveEntity "host" { }).name true)).success;
    expected = true;
  };

  # --- Extensible `options.den.lib` (`nvf-standalone` contract) ---
  extensible-den-lib = {
    expr = checkExtensibleDenLib nativeEntry;
    expected = checkExtensibleDenLib denMain;
  };

  # --- Wrong-build red controls (`arm-*` must diverge from Den `614dec5e` `expected`) ---
  arm-extensible-den-lib = {
    expr = checkExtensibleDenLib badExtensibleDenLibEntry;
    expected = checkExtensibleDenLib denMain;
  };

  # --- den.ctx compatibility shim ---
  ctx-shim = {
    expr = checkCtxShim nativeEntry;
    expected = checkCtxShim denMain;
  };

  arm-resolveEntity = {
    expr = checkResolveEntity badResolveEntityEntry;
    expected = checkResolveEntity denMain;
  };
  arm-resolveEntity-override = {
    expr = checkResolveEntity badResolveEntityOverrideEntry;
    expected = checkResolveEntity denMain;
  };
  arm-aspects-introspection-core-truth =
    let
      rawLib = b.readFile (h.root + "/den-lib.nix");
      from = "v: builtins.isAttrs v && ((v.__guard or false) || (v ? __fn && v ? __args));";
      n = (b.length (b.split (lib.escapeRegex from) rawLib) - 1) / 2;
      badLib = b.toFile "bad-aspects-den-lib.nix" (
        b.unsafeDiscardStringContext (
          b.replaceStrings [ from ] [ "v: builtins.isAttrs v && v ? __fn && v ? __args;" ] rawLib
        )
      );
      badEntry = b.toFile "bad-aspects-entry.nix" (
        b.unsafeDiscardStringContext (
          rewriteRootRefs { "den-lib.nix" = badLib; } (b.readFile (h.root + "/entry.nix"))
        )
      );
      badDen =
        assert lib.assertMsg (n == 1) "badAspectsLib: anchor occurs ${toString n} times";
        import badEntry {
          gen.lib.roster = h.r;
          nixpkgs = nixpkgsInput;
        };
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = badDen;
          self = { };
        };
        modules = [
          badDen.flakeModule
          { den.aspects.param = { host, ... }: { nixos = throw "body"; }; }
        ];
      };
    in
    {
      expr = ev.config.den.lib.aspects.isParametricWrapper ev.config.den.aspects.param;
      expected = true;
    };
  arm-flake-denful-default =
    let
      badDenfulEntry = seedEntry "bad-flake-denful"
        "options.flake.denful = lib.mkOption {"
        "options.flake._disabledDenful = lib.mkOption {";
      ev = lib.evalModules {
        specialArgs.inputs = {
          nixpkgs = nixpkgsInput;
          den = badDenfulEntry;
          self = { };
        };
        modules = [ badDenfulEntry.flakeModule ];
      };
    in
    {
      expr = ev.config.flake ? denful;
      expected = true;
    };
  arm-ctx-shim = {
    expr = checkCtxShim badCtxShimEntry;
    expected = checkCtxShim denMain;
  };
  arm-nsTypes-namespace-external-and-renamed = {
    expr = checkExternalNamespaces badExternalNsEntry;
    expected = checkExternalNamespaces denMain;
  };
  arm-nsTypes-namespace-name-conflict = {
    expr = checkExternalNamespaces badNsConflictEntry;
    expected = checkExternalNamespaces denMain;
  };
  arm-nsTypes-namespace-declared-attr = {
    expr = checkExternalNamespaces badNsAttrEntry;
    expected = checkExternalNamespaces denMain;
  };
  arm-nsTypes-open-class-no-underscore = {
    expr =
      let
        ev = lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = badNsOpenClassEntry;
            self = { };
          };
          modules = [
            badNsOpenClassEntry.flakeModule
            (badNsOpenClassEntry.namespace "aux" [ ])
            { aux.my-aspect.funny.names = [ "hello" ]; }
          ];
        };
      in
      (b.tryEval (
        (lib.evalModules {
          modules = [
            {
              options.names = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
              };
            }
            (ev.config.den.lib.aspects.resolve "funny" ev.config.den.ful.aux.my-aspect)
          ];
        }).config.names
      )).success;
    expected = true;
  };
  arm-namespace-duplicate-refused = {
    expr = checkNsDuplicateRefused badNsDuplicateEntry;
    expected = checkNsDuplicateRefused denMain;
  };
  arm-namespace-origin-and-path = {
    expr = checkNsOriginAndPath badNsOriginChainEntry;
    expected = checkNsOriginAndPath denMain;
  };
  arm-nsTypes-provider-functionArgs = {
    expr =
      let
        ev = lib.evalModules {
          specialArgs.inputs = {
            nixpkgs = nixpkgsInput;
            den = badNsProviderFnArgsEntry;
            self = { };
          };
          modules = [
            badNsProviderFnArgsEntry.flakeModule
            (badNsProviderFnArgsEntry.namespace "test" true)
            {
              test.aspect.provides.host =
                { host, ... }:
                {
                  nixos.environment.sessionVariables.TEST_HOST = host.name;
                };
            }
          ];
        };
      in
      lib.isFunction ev.config.den.ful.test.aspect.provides.host;
    expected = true;
  };
  arm-userRegistry-defs = {
    expr = checkUserRegistry badUserRegistryEntry;
    expected = checkUserRegistry denMain;
  };
  arm-acceptance-atCtx = {
    expr = checkAtCtx badAtCtxLib;
    expected = checkAtCtx denLib;
  };
  arm-schemaUtil-schemaEntityKinds = {
    expr = badSchemaUtilLib.schemaUtil.schemaEntityKinds;
    expected = denLib.schemaUtil.schemaEntityKinds;
  };
  arm-synthesizePolicies-resolveArgsSatisfied = {
    expr = checkResolveArgsSatisfied badSynthLib;
    expected = checkResolveArgsSatisfied denLib;
  };
  arm-nixModule-shape = {
    expr = b.attrNames badNixModuleLib.nixModule;
    expected = b.attrNames denLib.nixModule;
  };
  arm-nixModule-mkDefault-silent-override = {
    expr = evalUserDenArgOverride badMkDefaultEntry;
    expected = {
      refused = true;
      hijacked = false;
    };
  };
  arm-nsTypes-namespaceType = {
    expr =
      let
        ev = lib.evalModules {
          modules = [
            {
              options.ns = lib.mkOption {
                type = badNsTypesLib.nsTypes.namespaceType;
                default = { };
              };
              config.ns = {
                alpha.nixos.time.timeZone = "UTC";
                beta.nixos.networking.hostName = "box";
              };
            }
          ];
        };
      in
      b.length ev.config.ns._.includes;
    expected = (evalDirectNsType denMain).includesCount;
  };
  arm-home-env-makeHomeEnv = {
    expr = checkMakeHomeEnv badMakeHomeEnvEntry;
    expected = checkMakeHomeEnv denMain;
  };
  arm-home-env-mkDetectHost = {
    expr = checkMkDetectHost badDetectHostLib;
    expected = checkMkDetectHost denLib;
  };
  arm-home-env-mkIntoClassUsers = {
    expr = checkMkIntoClassUsers badIntoUsersLib;
    expected = checkMkIntoClassUsers denLib;
  };
}
