# Adapted from Den (Apache-2.0) and changed here; see NOTICE.
# Native Den-on-Gen entry point (B01–B03, E01a output paths, O02a `den.systems`).
#
# One separate file through which a flake, a flake-parts module, or a non-flake import calls
# `core/kernel.nix`, handing over every option's definitions raw (`definitionsWithLocations`) and reading back what the
# kernel says. Nothing is merged here.
#
# Input resolution (B03, three channels, one precedence, zero `nix-effects`):
#   1. Explicit named formals (`gen`, `nixpkgs`).
#   2. The `inputs` bag (checked by attrset membership `inputs ? k`, so a supplied-but-throwing value
#      throws as itself rather than falling back to the lock).
#   3. Pinned fallback from `./flake.lock`, resolved by walking `follows` segment paths from
#      `lock.root` (never indexing `lock.nodes.<label>` directly). `src` and `dep` are formals so
#      tests can inject `src = _: throw "..."` to prove zero fetching when inputs are explicit.
let
  lock = builtins.fromJSON (builtins.readFile ./flake.lock);

  # Walk a segment path from `lock.root`, following list-valued `follows` edges from `lock.root`.
  # Exposed on `fetch.resolve` so entry tests drive this exact binding on an aliased-key fixture.
  resolve =
    lk:
    let
      following =
        node: inp:
        let
          v = (lk.nodes.${node}.inputs or { }).${inp};
        in
        if builtins.isString v then v else builtins.foldl' following lk.root v;
    in
    segs: builtins.foldl' following lk.root segs;

  # Fixed-output GitHub fetch with `builtins.path` registration so warm evaluations stay offline past
  # `tarball-ttl` (#808) while returning the fetch result itself so read-only evaluations work too.
  # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/lib/pinned-fetch.nix`.
  lockedFetch =
    locked:
    if
      builtins.attrNames locked == [
        "lastModified"
        "narHash"
        "owner"
        "repo"
        "rev"
        "type"
      ]
      && locked.type == "github"
    then
      let
        tarball = builtins.fetchTarball {
          url = "https://github.com/${locked.owner}/${locked.repo}/archive/${locked.rev}.tar.gz";
          sha256 = locked.narHash;
        };
      in
      builtins.seq (builtins.path {
        name = "source";
        sha256 = locked.narHash;
        path = tarball;
      }) tarball
    else
      throw "den entry: unsupported lock node type '${locked.type or "?"}' (expected github with exact pinned keys)";

  fetch = {
    inherit resolve;
    node = resolve lock;
    locked = lockedFetch;
  };

  isSourcePath =
    x: builtins.isPath x || builtins.isString x || (builtins.isAttrs x && x ? outPath);

  # Normalize `gen` across flake input (`gen.lib.roster`), pre-built roster, or non-flake source tree.
  # Refuses empty/malformed inputs by name (matching Den's `nix/lib/schema.nix:35` contract).
  rosterOf =
    g:
    if builtins.isAttrs g && g ? lib && g.lib ? roster then
      g.lib.roster
    else if builtins.isAttrs g && g ? aspects && g ? merge && g ? delivery then
      g
    else if isSourcePath g then
      import g { }
    else
      throw "den entry: `gen` input is missing `lib.roster` (or a Gen source path); supply a current sini/gen hub or omit `gen` to use the pinned fallback";

  # The hub of the pinned fallback, its members at the revisions of this lock (some stand ahead of the hub's own).
  lockedHub = src: g: if isSourcePath g then import g { src = segs: src ([ "gen" ] ++ segs); } else g;

  libOf =
    n:
    if builtins.isAttrs n && n ? lib then
      n.lib
    else if isSourcePath n then
      import (n + "/lib")
    else
      throw "den entry: `nixpkgs` input is missing `lib` (or a nixpkgs source path)";

  pkgsForOf =
    n:
    if builtins.isAttrs n && n ? legacyPackages then
      sys: n.legacyPackages.${sys}
    else if isSourcePath n then
      sys: import n { system = sys; }
    else
      throw "den entry: `nixpkgs` input is missing `legacyPackages` (or a nixpkgs source path)";

  nixosSystemOf =
    n:
    if builtins.isAttrs n && n ? lib && n.lib ? nixosSystem then
      n.lib.nixosSystem
    else if isSourcePath n then
      { modules, ... }:
      import (n + "/nixos/lib/eval-config.nix") {
        system = null;
        inherit modules;
      }
    else
      throw "den entry: `nixpkgs` input is missing `lib.nixosSystem` (or a nixpkgs source path)";

  entry =
    {
      inputs ? { },
      src ? segs: fetch.locked lock.nodes.${fetch.node segs}.locked,
      dep ? segs: src segs,
      gen ? if inputs ? gen then inputs.gen else lockedHub src (dep [ "gen" ]),
      nixpkgs ? if inputs ? nixpkgs then inputs.nixpkgs else dep [ "nixpkgs" ],
      kernelPath ? ./core/kernel.nix,
      ...
    }@args:
    let
      knownArgs = builtins.functionArgs entry;
      unknownArgs = builtins.filter (k: !(knownArgs ? ${k})) (builtins.attrNames args);
      checked =
        if unknownArgs != [ ] then
          throw "den entry: unknown argument(s): ${builtins.concatStringsSep ", " unknownArgs} (accepted: ${builtins.concatStringsSep ", " (builtins.attrNames knownArgs)})"
        else
          null;

      defaultRoster = rosterOf gen;
      defaultLib = libOf nixpkgs;

      # Keyed flake output option modules.
      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/flakeOutputs.nix`.
      flakeOutputNames = [
        "nixosConfigurations"
        "darwinConfigurations"
        "homeConfigurations"
      ];
      systemOutputNames = [
        "devShells"
        "packages"
        "apps"
        "checks"
        "tests"
        "legacyPackages"
      ];

      mkFlakeOut =
        lib:
        lib.mkOption {
          default = { };
          defaultText = lib.literalExpression "{ }";
          type = lib.types.submodule {
            freeformType = lib.types.lazyAttrsOf lib.types.unspecified;
          };
        };

      mkSystemOut =
        lib:
        lib.mkOption {
          default = { };
          defaultText = lib.literalExpression "{ }";
          type = lib.types.lazyAttrsOf (
            lib.types.submodule {
              freeformType = lib.types.lazyAttrsOf lib.types.unspecified;
            }
          );
        };

      flakeBasedOutputs = builtins.listToAttrs (
        map (name: {
          inherit name;
          value =
            { lib, ... }:
            {
              key = "den#flakeOutputs.${name}";
              options.flake.${name} = mkFlakeOut lib;
            };
        }) flakeOutputNames
      );

      systemBasedOutputs = builtins.listToAttrs (
        map (name: {
          inherit name;
          value =
            { lib, ... }:
            {
              key = "den#flakeOutputs.${name}";
              options.flake.${name} = mkSystemOut lib;
            };
        }) systemOutputNames
      );

      flakeOutputs =
        flakeBasedOutputs
        // systemBasedOutputs
        // {
          flake =
            { lib, ... }:
            {
              key = "den#flakeOutputs.flake";
              options.flake = mkFlakeOut lib;
            };
          all.imports = builtins.attrValues (flakeBasedOutputs // systemBasedOutputs);
        };

      # Raw unmerged collector: forwards options.<path>.definitionsWithLocations verbatim to core/kernel.nix,
      # and returns core's evaluated read-back via `apply`.
      rawCollector =
        lib: name: readBack:
        lib.mkOption {
          type = lib.mkOptionType {
            name = "denKernelRaw_${name}";
            description = "raw definitions forwarded unmerged to core/kernel.nix";
            check = _: true;
            merge = _: _: null;
          };
          default = { };
          apply = _: readBack;
        };

      # Walk arbitrary nesting of module-system property wrappers (`mkMerge`, `mkIf`, `mkOverride`,
      # `mkOrder`, `mkDefinition`) and apply `f` at the leaf without forcing `content` of a false
      # `mkIf` (because `v // { content = ...; }` keeps `content` lazy until `condition` is true).
      # Provenance: follows `mapDefinitionValue` in `nixpkgs` `lib/modules.nix` (internal; not
      # exported on `lib.modules` or `gen.merge`).
      mapDefValue =
        f: v:
        let
          t = if builtins.isAttrs v then v._type or null else null;
        in
        if t == "merge" then
          v // { contents = map (mapDefValue f) v.contents; }
        else if t == "if" || t == "override" || t == "order" then
          v // { content = mapDefValue f v.content; }
        else if t == "definition" then
          v // { value = mapDefValue f v.value; }
        else
          f v;

      # Coerce bare string attribute descriptions (`den.attributes.p = "desc"` or via `den.quirks`)
      # into `{ description = "desc"; }` at the leaf under any nesting of module-system wrappers.
      coerceAttrDef =
        d:
        d
        // {
          value = mapDefValue (
            attrs:
            if builtins.isAttrs attrs then
              builtins.mapAttrs (
                _: mapDefValue (v: if builtins.isString v then { description = v; } else v)
              ) attrs
            else
              attrs
          ) d.value;
        };

      # Strip declared nested options under `den.users` (e.g. `den.users.registry`) from raw defs
      # at the leaf under any nesting of module-system wrappers before handing user registry
      # definitions to `core/kernel.nix`.
      stripKeysDef =
        drop: d:
        if drop == [ ] then
          d
        else
          d
          // {
            value = mapDefValue (
              attrs: if builtins.isAttrs attrs then removeAttrs attrs drop else attrs
            ) d.value;
          };

      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/lib/strict.nix`.
      strictEntry = {
        isStrict = true;
      };

      flakeModuleBase =
        {
          config,
          options,
          lib,
          ...
        }@margs:
        let
          hasFlakeParts = margs ? flake-parts-lib;
          userInputs = margs.inputs or inputs;
          userNixpkgs = if userInputs ? nixpkgs then userInputs.nixpkgs else nixpkgs;
          hasUserDarwin = userInputs ? darwin && userInputs.darwin != null;
          hasUserHm = userInputs ? home-manager && userInputs.home-manager != null;
          userDarwin = userInputs.darwin;
          userHm = userInputs.home-manager;

          # the Gen this entry was built against, whatever the configuration's own inputs hold
          r = defaultRoster;
          coreLib = libOf userNixpkgs;

          withSystem =
            margs.withSystem or config._module.args.withSystem
              or (throw "den: this battery needs `withSystem`, which flake-parts supplies");

          hmModuleForClass =
            class:
            if builtins.isAttrs userHm && userHm ? "${class}Modules" && userHm."${class}Modules" ? home-manager then
              userHm."${class}Modules".home-manager
            else
              throw "den entry: `home-manager` input is missing `${class}Modules.home-manager`";

          env = {
            nixosSystem = nixosSystemOf userNixpkgs;
            pkgsFor = pkgsForOf userNixpkgs;
            homeManagerModules = lib.optionalAttrs hasUserHm {
              nixos = hmModuleForClass "nixos";
              darwin = hmModuleForClass "darwin";
            };
          }
          // lib.optionalAttrs hasUserDarwin {
            darwinSystem =
              if builtins.isAttrs userDarwin && userDarwin ? lib && userDarwin.lib ? darwinSystem then
                userDarwin.lib.darwinSystem
              else
                throw "den entry: `darwin` input is missing `lib.darwinSystem`";
          }
          // lib.optionalAttrs hasUserHm {
            homeManagerConfiguration =
              if builtins.isAttrs userHm && userHm ? lib && userHm.lib ? homeManagerConfiguration then
                userHm.lib.homeManagerConfiguration
              else
                throw "den entry: `home-manager` input is missing `lib.homeManagerConfiguration`";
          };

          # Separate declared sub-options under `den.users` (e.g. `den.users.registry`) from user registry defs.
          declaredUserOpts = builtins.attrNames (
            removeAttrs (options.den.users.type.getSubOptions [ ]) [
              "_module"
              "_freeformOptions"
            ]
          );
          stripDeclaredFromUserDef = stripKeysDef declaredUserOpts;

          systemsOfReg =
            reg:
            lib.concatLists (
              lib.mapAttrsToList (
                k: v: if builtins.isAttrs v && v ? system && builtins.isString v.system then [ v.system ] else [ k ]
              ) reg
            );

          api = import ./core/policy-api.nix { inherit lib; inherit (core) kindById; registered = core.registryRecords.internal; };
          defaults = import ./core/builtin-policies.nix {
            inherit lib options;
            inherit (config) den;
            inherit (api) policy;
            inputs = userInputs;
          };
          # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380`
          # `modules/compat/ctx-shim.nix`.
          # Forward each raw definition of `den.ctx.<name>` as its own include element so class
          # options (e.g. `boot.kernelParams` across multiple modules) merge via NixOS/HM option
          # types instead of pre-merging through `types.anything`. `lib.types.lazyAttrsOf` resolves
          # `mkIf`, `mkMerge`, `mkOverride`, and `mkOrder` on `den.ctx.<name>` without merging values.
          ctxEntryType = lib.mkOptionType {
            name = "denCtxRawDefs";
            description = "deprecated den.ctx.<name> raw definitions forwarded unmerged";
            check = _: true;
            merge = _loc: defs: defs;
            emptyValue = { value = [ ]; };
          };
          prepCtxVal =
            name: file: v:
            if builtins.isFunction v then
              throw "den.ctx.${name} cannot be a function (defined in ${file}); define a parametric aspect in den.aspects or pass the function inside den.schema.${name}.includes"
            else if !builtins.isAttrs v then
              throw "den.ctx.${name} must be an attribute set (defined in ${file})"
            else
              let
                stripped = builtins.removeAttrs v [
                  "into"
                  "_module"
                ];
              in
              if stripped ? excludes && stripped.excludes == [ ] then
                builtins.removeAttrs stripped [ "excludes" ]
              else
                stripped;
          ctxSchemaDefs = lib.mapAttrsToList (
            name: defs:
            {
              file = "<den.ctx.${name}>";
              value.${name}.includes = map (
                d:
                lib.warn "den.ctx.${name} is deprecated — use den.schema.${name}.includes" (
                  prepCtxVal name d.file d.value
                )
              ) (lib.reverseList defs);
            }
          ) config.den.ctx;

          core = import kernelPath {
            declaredSystems = config.den.systems;
            outputPolicies =
              let
                declared = (options.flake.type.getSubOptions or (_: options.flake)) { };
              in
              map (n: config.den.policies."${n}-to-flake") (builtins.filter (n: declared ? ${n}) defaults.outputs);
            builtinPolicies = builtins.attrNames defaults.policies;
            collisionPolicy = config.den.config.classModuleCollisionPolicy;
            declaredBeside.users = declaredUserOpts;
            gen = r;
            lib = coreLib;
            inherit env;
            specialArgs = {
              inputs = userInputs;
            };
            moduleArgs = [
              "inputs"
              "inputs'"
              "self'"
            ];
            inherit (config.den) predicates;
            quietPredicates = config.den.migrations.anonymous-predicates.suppressWarnings;
            batteries = options.den.batteries.definitionsWithLocations;
            batteryArgs = {
              inputs = userInputs;
              inherit withSystem;
              inherit (config) den;
            };
            policiesDecl = builtins.mapAttrs (_: p: p.fn) config.den.policies;
            policyValues = config.den.policies;
            schema = options.den.schema.definitionsWithLocations ++ ctxSchemaDefs ++ [
              {
                file = "<den environment channels>";
                value = let
                  wrappers = offset: lib.mapAttrsToList (_: records: (import ./core/policy-origin.nix).group (lib.sublist offset 2 records)) defaults.channels;
                in {
                  host.includes = wrappers 0;
                  user.includes = wrappers 2;
                };
              }
            ];
            registries = {
              hosts = options.den.hosts.definitionsWithLocations;
              homes = options.den.homes.definitionsWithLocations;
              users = map stripDeclaredFromUserDef options.den.users.definitionsWithLocations;
            };
            aspects = options.den.aspects.definitionsWithLocations;
            default = options.den.default.definitionsWithLocations;
            classes = [ {file="<den outputs>"; value=lib.genAttrs defaults.outputs (_: {});} ] ++ options.den.classes.definitionsWithLocations;
            # a namespace may declare classes, and so may each aspect in it
            classesBeside = let spaces = builtins.attrValues config.den.ful; in
              lib.mergeAttrsList (map (ns: ns.classes) spaces ++ lib.concatMap (ns: map (n: ns.${n}.classes or { }) (builtins.attrNames (removeAttrs ns [ "schema" "classes" "_" ]))) spaces);
            attributes = map coerceAttrDef options.den.attributes.definitionsWithLocations;
            inherit (config.den) reservedKeys;
          };

        in
        {
          key = "den#flakeModuleBase";
          imports = lib.optional (!hasFlakeParts) flakeOutputs.flake ++ [
            (lib.mkAliasOptionModule [ "den" "quirks" ] [ "den" "attributes" ])
            (lib.mkAliasOptionModule [ "den" "provides" ] [ "den" "batteries" ])
            (lib.mkAliasOptionModule [ "den" "_" ] [ "den" "batteries" ])
          ];

          # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `modules/aspects.nix:11-18`.
          options.flake.denful = lib.mkOption {
            defaultText = lib.literalExpression "{ }";
            default = { };
            type = lib.types.attrsOf lib.types.raw;
            description = "Flake exposed denful namespaces. Import using den.namespace.";
            internal = true;
            visible = false;
          };

          options.den = {
            systems = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default =
                let
                  sys = lib.unique (systemsOfReg config.den.hosts ++ systemsOfReg config.den.homes);
                in
                if sys == [ ] then lib.systems.flakeExposed else sys;
            };

            hosts = rawCollector lib "hosts" (core.registry.hosts or { });
            homes = rawCollector lib "homes" (core.registry.homes or { });
            users = lib.mkOption {
              default = { };
              type = lib.types.submodule {
                freeformType = lib.types.lazyAttrsOf (
                  lib.mkOptionType {
                    name = "denKernelRawUser";
                    check = _: true;
                    merge = _: _: null;
                  }
                );
              };
              apply = val: (core.registry.users or { }) // lib.getAttrs declaredUserOpts val;
            };
            # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380`
            # `nix/lib/entities/user.nix:19-30, 81-91` (`pushDown`, `defs`, `declared`).
            # Internal read-only view exposing `defs` (per-user raw definition lists with
            # declared sub-options stripped) and `declared` (declared sub-option names under
            # `den.users`). Scoped to those two reads (zero second user registry merge).
            __userRegistry = lib.mkOption {
              internal = true;
              visible = false;
              readOnly = true;
              type = lib.types.raw;
              default =
                let
                  pushDown =
                    v:
                    let
                      t = v._type or null;
                    in
                    if t == "merge" then
                      lib.concatMap pushDown v.contents
                    else if t == "if" then
                      map (builtins.mapAttrs (_: lib.mkIf v.condition)) (pushDown v.content)
                    else if t == "override" then
                      map (builtins.mapAttrs (_: lib.mkOverride v.priority)) (pushDown v.content)
                    else if t == "order" then
                      map (builtins.mapAttrs (_: lib.mkOrder v.priority)) (pushDown v.content)
                    else
                      [ v ];
                  # `den` is a top-level attrset here (not a nested submodule as in Den), so
                  # `options.den.users.definitionsWithLocations` has one fewer module-system
                  # reversal than Den's `options.users.definitionsWithLocations`; reversing once
                  # matches Den's definition order.
                  flat = lib.concatMap (
                    d: map (a: removeAttrs a declaredUserOpts) (pushDown d.value)
                  ) (lib.reverseList options.den.users.definitionsWithLocations);
                  defs = lib.genAttrs (lib.unique (lib.concatMap builtins.attrNames flat)) (
                    n: lib.concatMap (a: lib.optional (a ? ${n}) a.${n}) flat
                  );
                in
                {
                  inherit defs;
                  declared = declaredUserOpts;
                };
            };
            schema = rawCollector lib "schema" core.schema;
            ctx = lib.mkOption {
              description = "DEPRECATED: use den.schema.<kind>.includes instead.";
              default = { };
              type = lib.types.lazyAttrsOf ctxEntryType;
            };
            aspects = rawCollector lib "aspects" core.aspects;
            default = rawCollector lib "default" (core.aspects."den:default" or { });
            classes = rawCollector lib "classes" core.classes;
            attributes = rawCollector lib "attributes" core.attributes;
            reservedKeys = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "settings" "tags" ];
              description = "Aspect keys kept for whoever reads the aspect: each reads back as it is written, is delivered nowhere, and is no nested aspect.";
            };

            # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `modules/removed-stages.nix`.
            stages = lib.mkOption {
              visible = false;
              internal = true;
              type = lib.types.raw;
              default = { };
              apply =
                _:
                throw ''
                  den.stages has been removed. Migrate to:
                    den.schema.<kind>.includes = [ ... ];  (replaces den.stages.<kind>.includes)
                  For providers, use policy.aspects with direct aspect references.
                '';
            };

            batteries = rawCollector lib "batteries" core.batteries;
            ful = lib.mkOption {
              type = lib.types.attrsOf config.den.lib.nsTypes.namespaceType;
              default = { };
              description = "Namespaced aspect collections (`den.ful.<name>`), populated by `inputs.den.namespace`.";
            };
            migrations = {
              user-host-content.acknowledged = lib.mkOption {
                internal = true;
                visible = false;
                type = lib.types.nullOr lib.types.raw;
                default = null;
              };
              anonymous-predicates.suppressWarnings = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Silence the warning for an inline function in `den.users.<n>.hosts`. Never silences an error.";
              };
            };
            config.classModuleCollisionPolicy = lib.mkOption {
              type = lib.types.enum [ "error" "class-wins" "den-wins" ];
              default = "error";
              description = "How to resolve collisions between entity and class module arguments.";
            };
            internal.channelPolicies = builtins.mapAttrs (_: records: lib.mkOption {
              internal = true;
              visible = false;
              type = lib.types.listOf lib.types.raw;
              default = records;
              apply = _: records;
            }) defaults.channels;
            policies = api.registry // { apply = declared: defaults.policies // declared; };
            predicates = lib.mkOption {
              type = lib.types.attrsOf (lib.types.uniq lib.types.raw);
              default = { };
              description = "Named predicates for `den.users.<n>.hosts` entries.";
            };

            # Provenance: matches `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380`
            # `nix/nixModule/lib.nix`: open submodule so user modules may extend `den.lib.<name>`
            # while duplicate definitions and built-in shadowing still conflict via `unspecified`.
            lib = lib.mkOption {
              internal = true;
              visible = false;
              type = lib.types.submodule {
                freeformType = lib.types.lazyAttrsOf lib.types.unspecified;
              };
            };

            core = lib.mkOption {
              type = lib.types.raw;
              readOnly = true;
              internal = true;
              default = core;
            };
          };

          config = {
            den.lib =
              let
                baseLib = denLibCallable {
                  inherit lib config;
                  inputs = userInputs;
                };
              in
              lib.mapAttrs (_: lib.mkOptionDefault) (
                baseLib
                // {
                  inherit (api) policy;
                  # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380`
                  # `nix/lib/resolve-entity.nix`, delegating registered entity kinds (and schema
                  # kinds known to `core.schema`, including `default` when declared) directly to
                  # `core.resolveEntity`.
                  resolveEntity =
                    kind: ctx:
                    let
                      entityKinds = config.den.lib.schemaUtil.schemaEntityKinds;
                      entityKindsSet = config.den.lib.schemaUtil.schemaEntityKindsSet;
                      entity = ctx.${kind} or null;
                      derivedBindings =
                        if builtins.isAttrs entity then
                          lib.foldl' (
                            acc: k: if entity ? ${k} && !(ctx ? ${k}) then acc // { ${k} = entity.${k}; } else acc
                          ) { } entityKinds
                        else
                          { };
                      augmentedCtx = derivedBindings // ctx;
                      constantHandler = builtins.mapAttrs (
                        _: value:
                        { param, state }:
                        {
                          resume = value;
                          inherit state;
                        }
                      );
                      schemaEntry = (config.den.schema or { }).${kind} or { };
                    in
                    if entityKindsSet ? ${kind} then
                      config.den.lib.migrations.checkEnded (core.resolveEntity kind augmentedCtx) // { meta = { }; }
                    else if (config.den.schema or { }) ? ${kind} && (kind == "default" || !(ctx ? ${kind})) then
                      (core.resolveEntity kind augmentedCtx)
                      // {
                        meta = { };
                        __entityKind = kind;
                      }
                    else
                      {
                        name = kind;
                        meta = { };
                        includes =
                          lib.optional (kind == "default" && config.den ? default) config.den.default
                          ++ (schemaEntry.includes or [ ]);
                        excludes = schemaEntry.excludes or [ ];
                        __entityKind = kind;
                        __scopeHandlers = constantHandler augmentedCtx;
                      };
                  policyInspect = import ./core/policy-inspect.nix { inherit lib; inherit (config) den; };
                  # An aspect's own content of one class, as a module, plus the 5 core-truthful
                  # introspection helpers and `policyTypes` over `core/policy-api.nix`'s own
                  # `api.registry.type` (zero second policy type).
                  aspects = (baseLib.aspects or { }) // {
                    fx.keyClassification = {
                      inherit (core) isStructuralKey;
                      # no set can answer for every key that begins with `__`, and half an answer would be a silent one
                      structuralKeysSet = throw "den: `keyClassification.structuralKeysSet` was removed: every key that begins with `__` is structural, and a set cannot say so. Write `isStructuralKey k` for `structuralKeysSet ? k`";
                    };
                    resolve =
                      class: aspect:
                      if
                        builtins.isAttrs aspect
                        && aspect ? __entityKind
                        && !(config.den.lib.schemaUtil.schemaEntityKindsSet ? ${aspect.__entityKind})
                      then
                        core.resolve class (builtins.removeAttrs aspect [ "__entityKind" ])
                      else
                        core.resolve class aspect;
                    policyTypes = {
                      policyRegistryType = api.registry.type;
                    };
                  };
                }
              );
            flake = config.den.lib.migrations.checkEnded core.outputs;
          }
          // lib.optionalAttrs hasFlakeParts {
            systems = lib.mkDefault config.den.systems;
            perSystem = { system, ... }: { imports = [ (core.partsFor system) ]; };
          };
        };

      # Plain `_module.args.den = config.den;` (no `lib.mkDefault`), set once here for
      # `flakeModule` and once in `den.lib.nixModule` for standalone `inputs.den.nixModule`
      # (both import `flakeModuleBase`, which does not set `_module.args.den`).
      flakeModule =
        { config, ... }:
        {
          key = "den#flakeModule";
          _module.args.den = config.den;
          imports = [ flakeModuleBase ];
        };

      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/strict.nix`.
      strictModule =
        { den, ... }:
        {
          key = "den#flakeModules.strict";
          den.schema.host = den.lib.strict;
          den.schema.user = den.lib.strict;
          den.schema.aspect = den.lib.strict;
          den.schema.home = den.lib.strict;
          den.schema.flake = den.lib.strict;
        };

      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/dendritic.nix`.
      dendriticModule =
        {
          inputs ? { },
          lib,
          ...
        }:
        {
          key = "den#flakeModules.dendritic";
          flake-file.inputs.den.url = lib.mkDefault "github:denful/den";
          imports = [ flakeModule ];
        };

      # Isolated test harness (`inputs.den.flakeModules.denTest`).
      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/denTest.nix`.
      denTestModule =
        {
          inputs ? { },
          lib,
          config,
          ...
        }:
        let
          testPkgs = if inputs ? nixpkgs then inputs.nixpkgs else nixpkgs;
          withSystem =
            system:
            let
              pkgs = pkgsForOf testPkgs system;
              inputs' = {
                nixpkgs = {
                  packages = pkgs;
                  legacyPackages = pkgs;
                };
              };
              self' = {
                packages = pkgs;
                legacyPackages = pkgs;
              };
            in
            cb: cb { inherit inputs' self'; };

          testModule =
            let
              strictKeys =
                module: attrs:
                lib.pipe module [
                  (x: x.options)
                  builtins.attrNames
                  (lib.lists.all (key: attrs ? ${key}))
                ];
              strictSubmodule = module: lib.types.addCheck (lib.types.submodule module) (strictKeys module);
              errType = lib.mkOption {
                type = lib.types.enum [
                  "RestrictedPathError"
                  "MissingArgumentError"
                  "UndefinedVarError"
                  "TypeError"
                  "Abort"
                  "ThrownError"
                  "AssertionError"
                  "ParseError"
                  "EvalError"
                ];
              };
              errMsg = lib.mkOption { type = lib.types.str; };
              undefinedOpt = lib.mkOption { default.undefined = { }; };
            in
            {
              imports = [ flakeModule ];
              options = {
                expr = lib.mkOption { };
                expected = lib.mkOption { default.undefined = { }; };
                expectedError = lib.mkOption {
                  type = lib.types.oneOf [
                    (strictSubmodule {
                      options = {
                        undefined = undefinedOpt;
                      };
                    })
                    (strictSubmodule {
                      options = {
                        type = errType;
                        msg = errMsg;
                      };
                    })
                  ];
                  default.undefined = { };
                };
              };
              config = {
                den.schema.user.classes = lib.mkDefault [ "homeManager" ];
                den.default.nixos.system.stateVersion = lib.mkDefault "25.11";
                den.default.homeManager.home.stateVersion = lib.mkDefault "25.11";
              };
            };

          helpersModule =
            { config, den, ... }:
            let
              iceberg = config.flake.nixosConfigurations.iceberg.config;
              apple = config.flake.darwinConfigurations.apple.config;
              igloo = config.flake.nixosConfigurations.igloo.config;
              tuxHm = igloo.home-manager.users.tux;
              pinguHm = igloo.home-manager.users.pingu;
              sort = lib.sort (a: b: a < b);
              show = items: builtins.trace (lib.concatStringsSep " / " (lib.flatten [ items ]));
              trace =
                _class: _aspect:
                throw "denTest: trace requires den.lib.aspects.fx.trace (not implemented in native kernel)";
              funnyNames =
                aspect:
                sort
                  (lib.evalModules {
                    modules = [
                      (config.den.lib.aspects.resolve "funny" aspect)
                      {
                        options.names = lib.mkOption {
                          type = lib.types.listOf lib.types.str;
                          default = [ ];
                        };
                      }
                    ];
                  }).config.names;
            in
            {
              _module.args = {
                inherit
                  show
                  sort
                  funnyNames
                  apple
                  igloo
                  iceberg
                  tuxHm
                  pinguHm
                  trace
                  ;
              };
            };

          evalDen =
            module:
            lib.evalModules {
              specialArgs = {
                inherit inputs withSystem;
              };
              modules = [
                module
                testModule
                helpersModule
                config.denTest
              ];
            };

          denTest =
            module:
            let
              res = (evalDen module).config;
              expected = res.expected;
              hasExpected = !(expected ? undefined);
              expr =
                if hasExpected && builtins.isAttrs expected && builtins.isAttrs res.expr then
                  builtins.intersectAttrs expected res.expr
                else
                  res.expr;
            in
            {
              inherit expr;
            }
            // lib.optionalAttrs hasExpected {
              inherit expected;
            }
            // lib.optionalAttrs (!(res.expectedError ? undefined)) {
              expectedError = res.expectedError;
            };
        in
        {
          key = "den#flakeModules.denTest";
          config._module.args = {
            inherit denTest;
          };
          options.denTest = lib.mkOption {
            default = { };
            type = lib.types.deferredModule;
          };
        };

      flakeModules = {
        default = flakeModule;
        dendritic = dendriticModule;
        denTest = denTestModule;
        strict = strictModule;
      };

      # Provenance: adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/lib/namespace.nix`.
      namespace =
        name: sources:
        let
          from = defaultLib.flatten [ sources ];
          isOutput = builtins.elem true from;
          denfuls = map (defaultLib.getAttrFromPath [
            "denful"
            name
          ]) (builtins.filter builtins.isAttrs from);

          # Strip `_` aliases and `_module` recursively from imported denful aspects so
          # re-importing never duplicates `provides` or collides with read-only `_` / `_module`.
          # Preserve callable functors (`__functor` with `__fn` / `__functionArgs`) verbatim so
          # `lib.functionArgs` reflection survives external namespace import (Den #352).
          stripAspect =
            v:
            if builtins.isAttrs v && v ? __functor && (v ? __fn || v ? __functionArgs) then
              v
            else if builtins.isAttrs v then
              let
                clean = builtins.removeAttrs v [
                  "_"
                  "__functor"
                  "_module"
                ];
                stripped = defaultLib.mapAttrs (
                  k: child:
                  if
                    k != "meta"
                    && k != "provides"
                    && builtins.isAttrs child
                    && child ? meta
                    && builtins.isAttrs child.meta
                    && child.meta ? denChain
                  then
                    stripAspect child
                  else
                    child
                ) clean;
              in
              stripped
              // defaultLib.optionalAttrs (stripped ? meta && builtins.isAttrs stripped.meta) {
                meta = builtins.removeAttrs stripped.meta [
                  "_module"
                  "loc"
                ];
              }
              // defaultLib.optionalAttrs (stripped ? provides && builtins.isAttrs stripped.provides) {
                provides = defaultLib.mapAttrs (_: stripAspect) (
                  builtins.removeAttrs stripped.provides [
                    "_"
                    "_module"
                  ]
                );
              }
            else
              v;

          stripAliases =
            denful: defaultLib.mapAttrs (_: stripAspect) (builtins.removeAttrs denful [ "_" ]);

          sourceModules = map (denful: { config.den.ful.${name} = stripAliases denful; }) denfuls;

          traitClassModule = {
            config.den.classes = defaultLib.mkMerge (map (denful: denful.classes or { }) denfuls);
          };
        in
        {
          config,
          lib,
          ...
        }:
        {
          imports = sourceModules ++ [
            (lib.mkAliasOptionModule [ name ] [ "den" "ful" name ])
            traitClassModule
          ];
          config = {
            den.ful.${name} = { };
            _module.args.${name} = config.den.ful.${name};
          }
          // lib.optionalAttrs isOutput {
            flake.denful.${name} = builtins.removeAttrs config.den.ful.${name} [ "_" ];
          };
        };

      # Direct flake / non-flake evaluator (no flake-parts required): evaluates user modules with
      # `flakeModule` and returns `.config.flake` (`nixosConfigurations`, `homeConfigurations`, ...).
      evalFlake =
        {
          modules ? [ ],
          specialArgs ? { },
          inputs ? args.inputs or { },
        }:
        let
          evLib = if inputs ? nixpkgs then libOf inputs.nixpkgs else defaultLib;
        in
        (evLib.evalModules {
          specialArgs = {
            inherit inputs;
          }
          // specialArgs;
          modules = [ flakeModule ] ++ modules;
        }).config.flake;

      # `inputs.den.lib { inherit inputs config lib; }`, and `inputs.den` called the same way.
      # `cond` comes from `./core/conditions.nix` (single definition shared with `core/kernel.nix`).
      denLibCallable =
        {
          inputs ? { },
          config,
          lib,
          ...
        }:
        import ./den-lib.nix {
          inherit lib config inputs;
          roster = defaultRoster;
          flakeModule =
            if inputs == { } then
              flakeModuleBase
            else
              margs: flakeModuleBase (margs // { inputs = margs.inputs or inputs; });
        }
        // {
          inherit
            (import ./core/conditions.nix {
              inherit lib;
              gen = defaultRoster;
            })
            cond
            ;
          strict = strictEntry;
        };
      nixModule =
        userInputs:
        { config, ... }:
        {
          _module.args.den = config.den;
          imports = [
            (margs: flakeModuleBase (margs // { inputs = margs.inputs or userInputs; }))
          ];
        };
    in
    builtins.seq checked {
      inherit
        flakeModule
        flakeModules
        flakeOutputs
        namespace
        nixModule
        fetch
        kernelPath
        ;
      modules.flake = flakeModules;
      flake = evalFlake;
      __functor = _: denLibCallable;
      lib = {
        __functor = _: denLibCallable;
        inherit
          fetch
          kernelPath
          rosterOf
          evalFlake
          ;
      };
    };
in
entry
