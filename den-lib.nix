# Adapted from Den (Apache-2.0) and changed here; see NOTICE.
# Den public `den.lib` helpers over the Gen hub roster and `nixpkgs.lib`.
#
# Provenance: adapted from `denful/den` at `614dec5e4a8633adbc248d909e771a4c097b2380`.
# Each section names the exact Den source file it follows; `den.lib.cond` lives in
# `core/conditions.nix` (shared with `core/kernel.nix`, zero second definition here), and
# `roster.schema` / `nixpkgs.lib` are called directly where they provide the mechanism.
{
  lib,
  config,
  inputs ? { },
  roster ? null,
  flakeModule ? null,
}:
let
  den = config.den;
  callable = import ./core/callable.nix { inherit lib; who = import ./core/occurrence.nix { inherit lib; gen = roster; }; isContent = n: den.core.statedClasses ? ${n} || den.attributes ? ${n}; };
  reserved = lib.genAttrs (den.reservedKeys or [ ]) (_: true);

  # Adapted from `denful/den@614dec5e` `nix/lib/strict.nix`.
  strict = {
    isStrict = true;
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/nh.nix`.
  # Builds `nh` wrapper apps for each buildable host (non-`external`) and home on `pkgs`'s system,
  # matching Den's multi-system `<name>@<system>` disambiguation on `intoAttr`.
  nh =
    let
      collectEntries =
        reg:
        lib.concatLists (
          lib.mapAttrsToList (
            _: v:
            if builtins.isAttrs v && v ? intoAttr && v ? system then
              [ v ]
            else if builtins.isAttrs v then
              lib.attrValues v
            else
              [ ]
          ) reg
        );

      hosts = lib.filter (h: (h.class or "nixos") != "external") (collectEntries (den.hosts or { }));
      homes = collectEntries (den.homes or { });

      published =
        item:
        let
          same = lib.filter (i: i.intoAttr == item.intoAttr) (hosts ++ homes);
          multiSystem = builtins.length (lib.unique (map (i: i.system) same)) > 1;
        in
        if multiSystem then
          lib.init item.intoAttr ++ [ "${lib.last item.intoAttr}@${item.system}" ]
        else
          item.intoAttr;

      mkApp =
        getCommand:
        {
          outPrefix ? [ ],
          fromFlake ? true,
          fromPath ? ".",
          defaultAction ? "build",
          defaultArgs ? [ ],
        }:
        pkgs: item:
        let
          command = getCommand item;
          path = published item;
          attr = if command == "home" then "" else lib.concatStringsSep "." (outPrefix ++ path);
          from =
            (
              if fromFlake then
                [ "${fromPath}#${attr}" ]
              else
                [
                  "--file"
                  fromPath
                  attr
                ]
            )
            ++ lib.optionals (command == "home") [
              "-c"
              (lib.last path)
            ];
          args = lib.concatStringsSep " " (from ++ defaultArgs);
        in
        pkgs.writeShellApplication {
          name = item.name;
          runtimeInputs = [ pkgs.nh ];
          text = ''
            action="''${1:-${defaultAction}}"
            shift || true
            exec nh ${command} "$action" ${args} "$@"
          '';
        };

      osApp = mkApp (
        host:
        {
          darwin = "darwin";
          nixos = "os";
        }
        .${host.class}
      );
      homeApp = mkApp (_: "home");
      onSystem = pkgs: lib.filter (i: i.system == pkgs.stdenv.hostPlatform.system);

      hostApps = args: pkgs: map (osApp args pkgs) (onSystem pkgs hosts);
      homeApps = args: pkgs: map (homeApp args pkgs) (onSystem pkgs homes);
      denApps = args: pkgs: (hostApps args pkgs) ++ (homeApps args pkgs);
    in
    {
      inherit hostApps homeApps denApps;
      denShell =
        args: pkgs:
        pkgs.mkShell {
          buildInputs = [ pkgs.nh ] ++ denApps args pkgs;
        };
      denPackages =
        args: pkgs:
        lib.listToAttrs (
          map (a: {
            name = a.name;
            value = a;
          }) (denApps args pkgs)
        );
    };

  # Adapted from `denful/den@614dec5e` `nix/lib/den-brackets.nix`.
  # Resolves `<den/foo>`, `<aspect/child>`, and `<namespace/aspect>` by splitting `/` and `.`,
  # falling back to `provides` (or its short form `_`) with Den's deprecation warning and exact errors.
  walkChild =
    node: segs:
    if segs == [ ] then
      node
    else
      let
        head = lib.head segs;
        tail = lib.tail segs;
        direct = if builtins.isAttrs node && node ? ${head} then node.${head} else null;
        provided =
          if
            builtins.isAttrs node
            && node ? provides
            && builtins.isAttrs node.provides
            && node.provides ? ${head}
          then
            node.provides.${head}
          else if builtins.isAttrs node && node ? _ && builtins.isAttrs node._ && node._ ? ${head} then
            node._.${head}
          else
            null;
        next =
          if direct != null then
            direct
          else if provided != null then
            lib.warn "den: bracket path uses 'provides.${head}' — migrate to direct nesting at key '${head}'" provided
          else
            throw "Aspect '${
              if builtins.isAttrs node then node.name or "<unknown>" else "<unknown>"
            }' has no key '${head}' (checked direct and provides)";
      in
      walkChild next tail;

  __findFile =
    _nixPath: name:
    let
      parts = lib.splitString "." (builtins.replaceStrings [ "/" ] [ "." ] name);
      head = lib.head parts;
      tail = lib.tail parts;
      batteries = den.batteries or { };
      aspects = den.aspects or { };
      namespaces = den.ful or { };
    in
    if head == "den" then
      let
        firstTail = if tail != [ ] then lib.head tail else null;
      in
      if firstTail != null && batteries ? ${firstTail} then
        walkChild batteries.${firstTail} (lib.tail tail)
      else
        lib.getAttrFromPath ([ "den" ] ++ tail) config
    else if aspects ? ${head} then
      walkChild aspects.${head} tail
    else if namespaces ? ${head} then
      if tail == [ ] then
        namespaces.${head}
      else if namespaces.${head} ? ${lib.head tail} then
        walkChild namespaces.${head}.${lib.head tail} (lib.tail tail)
      else
        throw "Namespace '${head}' has no aspect '${lib.head tail}'"
    else
      throw "Aspect not found: ${lib.concatStringsSep "." parts}";

  # Adapted from `denful/den@614dec5e` `nix/lib/take.nix` and `nix/lib/parametric.nix`
  # (keeping this repository's earlier definitions, plus `take.exactly`).
  deprecated = name: instead: lib.warn "den.lib.${name} is deprecated — ${instead}";
  bindsArgs = "bind.fn resolves args from handlers";
  take = {
    unused = _unused: used: used;
    atLeast = fn: deprecated "take.atLeast" bindsArgs fn;
    upTo = fn: deprecated "take.upTo" bindsArgs fn;
    exactly = fn: deprecated "take.exactly" bindsArgs fn;
    __functor =
      _: _canTakePred: _argAdapter: fn:
      deprecated "take custom predicate" "use plain parametric functions" fn;
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/can-take.nix` (keeping this repository's earlier definition).
  canTake =
    let
      ask =
        answer: params: fn:
        lib.isFunction fn && builtins.isAttrs params && answer params (lib.functionArgs fn);
      required = formals: builtins.filter (n: !formals.${n}) (builtins.attrNames formals);
      satisfied = params: formals: builtins.all (n: params ? ${n}) (required formals);
    in
    {
      __functor = self: self.atLeast;
      atLeast = ask satisfied;
      exactly = ask (params: formals: required formals == builtins.attrNames params);
      upTo = ask (
        params: formals: satisfied params formals && builtins.intersectAttrs formals params != { }
      );
    };

  # Adapted from `denful/den@614dec5e` `nix/lib/parametric.nix` (keeping this repository's earlier definition).
  parametric = {
    __functor = self: self.atLeast;
    atLeast = deprecated "parametric: atLeast" "use plain attrsets";
    exactly = deprecated "parametric: exactly" "use plain attrsets";
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/args-name.nix` (keeping this repository's earlier `setOf`/`pathOf`
  # and adding `withoutStoreHash`).
  argsName = {
    setOf =
      xs:
      if builtins.isList xs && builtins.all builtins.isString xs then
        builtins.toJSON (lib.unique (lib.sort builtins.lessThan xs))
      else
        throw "den: a battery argument list must be a list of strings";
    pathOf =
      root:
      lib.removePrefix "${builtins.storeDir}/" (builtins.unsafeDiscardStringContext (toString root));
    withoutStoreHash =
      s:
      lib.concatStrings (
        map (x: if builtins.isList x then builtins.head x else x) (
          builtins.split "(^|[(/])(${lib.escapeRegex builtins.storeDir}/)?[0-9a-df-np-sv-z]{32}-" s
        )
      );
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/enforcement.nix`.
  enforcement =
    let
      rank = {
        lenient = 0;
        per-policy = 1;
        strict = 2;
      };
    in
    {
      strictest =
        vals:
        let
          set = builtins.filter (v: v != null) vals;
        in
        if set == [ ] then
          null
        else
          builtins.foldl' (a: b: if rank.${b} > rank.${a} then b else a) (builtins.head set) set;
    };

  # Adapted from `denful/den@9b466200` `nix/lib/migrations.nix`: who still sets the flag of a migration that has ended is told to remove it.
  migrations = rec {
    removalDate = "2027-01-01";
    checkEnded = value:
      if (config.den.migrations.user-host-content.acknowledged or null) != null then
        throw "den: den.migrations.user-host-content.acknowledged: the #694 migration ended on ${removalDate}; remove this setting"
      else value;
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/schema.nix`, delegating directly to `gen-schema`
  # (`roster.schema`) from the pinned Gen hub.
  schema =
    if roster == null then
      throw "den.lib.schema requires the Gen hub roster"
    else
      let
        base = roster.schema;
        withLib =
          f: args:
          f (
            args
            // {
              specialArgs = {
                inherit lib;
              }
              // (args.specialArgs or { });
            }
          );
        instanceOptionKeys = [
          "extraModules"
          "strict"
          "specialArgs"
        ];
        isInstanceOptions = a: builtins.all (k: builtins.elem k instanceOptionKeys) (builtins.attrNames a);
        # what every instance of an entity kind carries (Den's nix/lib/entities/_types.nix, `resolvedCtxModule`)
        resolvedModule =
          kind:
          { config, ... }:
          {
            options.__scopeName = lib.mkOption {
              description = "Registry key of this ${kind}, used as its internal identity.";
              internal = true;
              visible = false;
              type = lib.types.str;
              default = config.name;
            };
            options.resolved = lib.mkOption {
              description = "The resolved aspect for this ${kind}.";
              readOnly = true;
              type = lib.types.raw;
              default = den.lib.resolveEntity kind (
                lib.filterAttrs (
                  n: v: n != "conf" && builtins.elem n (den.schema._kindNames or [ ]) && v != null
                ) config._module.args
                // {
                  ${kind} = config;
                }
              );
            };
            options.collisionPolicy = lib.mkOption {
              description = "How to handle collisions between den context args and module-system args.";
              type = lib.types.nullOr (
                lib.types.enum [
                  "error"
                  "class-wins"
                  "den-wins"
                ]
              );
              default = null;
            };
          };
        withResolved =
          opts: kindValue:
          if kindValue.isEntity or false then
            opts // { extraModules = [ (resolvedModule kindValue.kind) ] ++ (opts.extraModules or [ ]); }
          else
            opts;
        mkInstanceTypeFor =
          opts: kindValue: withLib base.mkInstanceType (withResolved opts kindValue) kindValue;
      in
      base
      // {
        mkInstanceType =
          a:
          if isInstanceOptions a then
            mkInstanceTypeFor a
          else
            lib.warn ''
              den: `den.lib.schema.mkInstanceType` called kind-first for kind '${a.kind or "?"}' is deprecated.
              gen-schema takes the options first. Swap the arguments:
                - den.lib.schema.mkInstanceType den.schema.${a.kind or "<kind>"} { … }
                + den.lib.schema.mkInstanceType { … } den.schema.${a.kind or "<kind>"}
            '' (opts: mkInstanceTypeFor opts a);
        mkSchemaOption = withLib base.mkSchemaOption;
        mkInstanceRegistry =
          opts: kindValue: withLib base.mkInstanceRegistry (withResolved opts kindValue) kindValue;
        __gen = {
          inherit (roster) algebra identity merge;
        };
        strictCompatModules =
          isStrict:
          lib.optional isStrict {
            options.isStrict = lib.mkOption {
              type = lib.types.bool;
              default = false;
              internal = true;
              visible = false;
            };
          };
      };

  # Adapted from `denful/den@614dec5e` `nix/lib/acceptance.nix` and
  # `nix/lib/aspects/fx/handlers/ctx.nix` (`constantHandler`).
  # Stateless context-key builders and readers for host-to-user acceptance (`user-aspects`,
  # `mutual-provider`, `user-attributes`). Public functions read Den's ctx key shape only.
  acceptance =
    let
      mutualProviderRoot = "den-mutual-provider/";
      userAspectsRoot = "den-user-aspects/";
      userAttributesRoot = "den-user-attributes/";
      userAspectsPrefix = host: "${userAspectsRoot}${host.id_hash}/";
      mutualProviderKey = host: "${mutualProviderRoot}${host.id_hash}";
      userAspectsKey =
        host: users: "${userAspectsPrefix host}${builtins.hashString "sha256" (builtins.toJSON users)}";

      # Private translation from core's `den:accepts` facet entries to Den's ctx keys (not exported).
      _ctxFromCoreAccepts =
        host: entries:
        lib.foldl' (
          acc: entry:
          acc
          // lib.optionalAttrs (entry ? users) {
            ${userAspectsKey host entry.users}.users = entry.users;
          }
          // lib.optionalAttrs (entry.provides or false) {
            ${mutualProviderKey host} = true;
          }
        ) { } entries;

      constantHandler = builtins.mapAttrs (
        _: value:
        { param, state }:
        {
          resume = value;
          inherit state;
        }
      );

      acceptedUsers =
        ctx: host:
        let
          lists = map (k: ctx.${k}.users) (
            builtins.filter (lib.hasPrefix (userAspectsPrefix host)) (builtins.attrNames ctx)
          );
        in
        if lists == [ ] then
          [ ]
        else if builtins.any (l: l == null) lists then
          null
        else
          lib.unique (builtins.concatLists lists);

      accepts =
        ctx: host: user:
        let
          accepted = acceptedUsers ctx host;
        in
        host ? id_hash && (accepted == null || builtins.elem (user.name or null) accepted);
    in
    builtins.seq _ctxFromCoreAccepts {
      atCtx =
        ctx: aspect:
        aspect
        // {
          __scopeHandlers = constantHandler (builtins.removeAttrs ctx [ "__entityKind" ]);
        };

      isAcceptanceKey =
        k:
        lib.hasPrefix mutualProviderRoot k
        || lib.hasPrefix userAspectsRoot k
        || lib.hasPrefix userAttributesRoot k;

      userAttributesPrefix = host: "${userAttributesRoot}${host.id_hash}/";
      userAttributesKey =
        host: args:
        "${userAttributesRoot}${host.id_hash}/${builtins.hashString "sha256" (builtins.toJSON args)}";

      inherit
        mutualProviderKey
        userAspectsKey
        acceptedUsers
        accepts
        ;
    };

  # Adapted from `denful/den@614dec5e` `nix/lib/schema-util.nix`.
  # Reads canonical kind names from `den.schema._kindNames` (produced by `core/kinds.nix`),
  # classifying entity kinds by `isEntity` or `registry != null` (matching `core/kinds.nix:161`).
  schemaUtil =
    let
      kindNames = den.schema._kindNames or [ ];
      isEntityKind =
        k:
        let
          entry = den.schema.${k} or { };
        in
        k != "conf" && ((entry.isEntity or false) || (entry.registry or null) != null);
      schemaEntityKinds = builtins.filter isEntityKind kindNames;
      schemaArgKinds = builtins.filter (k: k != "conf" && k != "aspect") kindNames;
      schemaEntityKindsSet = lib.genAttrs schemaEntityKinds (_: true);
    in
    {
      inherit schemaEntityKinds schemaEntityKindsSet schemaArgKinds;
    };

  # Adapted from `denful/den@614dec5e` `nix/lib/synthesize-policies.nix`.
  synthesizePolicies = {
    resolveArgsSatisfied =
      policy: ctx:
      if !lib.isFunction policy then
        false
      else
        let
          fargs = lib.functionArgs policy;
          requiredArgs = builtins.filter (k: !fargs.${k}) (builtins.attrNames fargs);
        in
        builtins.all (k: ctx ? ${k}) requiredArgs;
  };

  # Adapted from `denful/den@614dec5e` `nix/lib/namespace-types.nix`.
  # Submodule type for a namespace container under `den.ful.<name>`, holding aspects plus
  # `schema`, `classes`, and the read-only `_` aggregate bundle.
  nsTypes =
    let
      structuralKeys = [
        "stages"
        "schema"
        "classes"
        "_module"
        "_"
      ];

      # A namespace aspect is a NixOS submodule (no hand-made merge, no `lib.last`, no
      # `check = _: true`, and class keys read dynamically from `den.classes`):
      # - `name` and `description` use `lib.types.str` with defaults so conflicting scalar
      #   definitions fail with the module system's own option conflict error at
      #   `den.ful.<ns>.<aspect>.<opt>` (on both read and delivery).
      # - `includes` and `excludes` use `lib.types.listOf lib.types.raw`.
      # - `provides` uses `lib.types.lazyAttrsOf nsAspectType` with `_` aliased via
      #   `lib.mkAliasOptionModule`.
      # - Freeform keys dispatch by `den.classes` (merged via `lib.types.deferredModule`,
      #   wrapping list-valued class definitions as `{ imports = ...; }`), `den.attributes`
      #   (merged via the attribute's declared type), or recursive `nsAspectType` for nested
      #   child aspects.
      nsClassModuleType = lib.mkOptionType {
        name = "denNamespaceClassModule";
        description = "class module (attrset, function, or list of modules)";
        check = v: builtins.isAttrs v || lib.isFunction v || builtins.isList v;
        merge =
          loc: defs:
          (import ./core/reserved-keys.nix { inherit lib; merge = lib; }).classOf (lib.showOption loc) (map (d: d.value) defs);
      };

      # Single key-kind dispatch shared by both `check` and `merge` via `nsFreeformAttrsType`
      # (never disagreeing, no `lib.last`, no `check = _: true`, dynamic `den.classes` and
      # `den.attributes`):
      #   1. Declared class (`den.classes`)        -> `nsClassModuleType` (`lib.types.deferredModule`)
      #   2. Declared attribute (`den.attributes`) -> `nsAttrType` (preserves `__denAttribute`
      #      definitions for `core/attributes.nix` and validates non-function values against the
      #      attribute's declared type)
      #   3. Strict mode (`den.schema.aspect.isStrict`) -> `nsStrictRejectType`
      #   4. Open mode: nested aspect (`nsAspectType`) for attrs/functions, `lib.types.unspecified`
      #      for open freeform scalars (matching Den's non-strict aspect).
      nsAttrType =
        key:
        let
          attrType = den.attributes.${key}.type or null;
        in
        lib.mkOptionType {
          name = "denNamespaceAttribute_${key}";
          description = "declared attribute `${key}` contribution";
          check =
            v:
            (builtins.isAttrs v && v ? __denAttribute)
            || lib.isFunction v
            || attrType == null
            || attrType.check v;
          merge = _loc: defs: {
            __denAttribute = lib.concatMap (
              d:
              if builtins.isAttrs d.value && d.value ? __denAttribute then
                d.value.__denAttribute
              else
                [ { inherit (d) file value; } ]
            ) (lib.reverseList defs);
          };
        };

      nsStrictRejectType =
        key:
        lib.mkOptionType {
          name = "denNamespaceStrictReject_${key}";
          description = "undeclared aspect key refused in strict mode";
          check = _: false;
          merge =
            loc: defs:
            throw "STRICT MODE: \"${key}\" is not declared on aspect (instance at ${lib.showOption (lib.init loc)}, defined in ${lib.concatMapStringsSep ", " (d: d.file) defs}).";
        };

      unwrapProp =
        v:
        if
          builtins.isAttrs v
          && (v._type or null == "if" || v._type or null == "override" || v._type or null == "order")
        then
          unwrapProp v.content
        else
          v;

      isPlainAttrs = v: builtins.isAttrs v && !(v ? __functor);

      isAspectShape =
        attrs:
        builtins.any (
          k:
          den.core.statedClasses ? ${k}
          || (den.attributes or { }) ? ${k}
          || k == "includes"
          || k == "excludes"
          || k == "provides"
          || k == "_"
        ) (builtins.attrNames attrs);

      # An aspect stands at den.ful.<name>.<aspect>. The module system turns the definitions round with each aspect it goes through, and two
      # of those stand above what the aspect says itself.
      reservedType =
        let
          inherit (import ./core/reserved-keys.nix { inherit lib; merge = lib; root = 4; }) type;
        in
        type // { merge = loc: defs: type.merge loc (if lib.mod (lib.count (n: n == "provides") loc) 2 == 0 then lib.reverseList defs else defs); };

      mkTypeForKey =
        chain: key: sampleVals:
        if reserved ? ${key} then
          reservedType
        # which classes the aspects themselves declare is read of this very tree
        else if den.core.statedClasses ? ${key} then
          nsClassModuleType
        else if (den.attributes or { }) ? ${key} then
          nsAttrType key
        else if (den.schema.aspect.isStrict or false) then
          nsStrictRejectType key
        else if builtins.all (v: isPlainAttrs (unwrapProp v)) sampleVals then
          mkNsOpenAttrsType chain key
        else if builtins.all (v: let u = unwrapProp v; in isPlainAttrs u || lib.isFunction u) sampleVals then
          mkNsOpenKeyType chain key
        else if builtins.all (v: builtins.isList (unwrapProp v)) sampleVals then
          lib.types.listOf lib.types.unspecified
        else
          lib.types.unspecified;

      nsAspectChainType = lib.mkOptionType {
        name = "denAspectChain";
        description = "declared namespace origin and path";
        check = v: v == null || (builtins.isList v && builtins.all builtins.isString v);
        merge =
          loc: defs:
          let
            nonNull = builtins.filter (d: d.value != null) defs;
          in
          if nonNull == [ ] then
            null
          else
            lib.options.mergeEqualOption loc nonNull;
      };

      mkTypeForOpenKey =
        chain: key: sampleVals:
        if key == "name" || key == "description" then
          lib.types.str
        else if key == "includes" || key == "excludes" then
          lib.types.listOf lib.types.raw
        else if key == "meta" then
          lib.types.submodule {
            options.denChain = lib.mkOption {
              type = nsAspectChainType;
              default = null;
            };
            freeformType = lib.types.lazyAttrsOf lib.types.unspecified;
          }
        else if key == "provides" || key == "_" then
          lib.types.lazyAttrsOf (mkNsAspectType chain)
        else
          mkTypeForKey chain key sampleVals;

      mergeKeyedDefs =
        chooseType: loc: defs:
        lib.mapAttrs (
          name: nameDefs:
          let
            t = chooseType name (map (d: d.value) nameDefs);
          in
          (lib.modules.mergeDefinitions (loc ++ [ name ]) t nameDefs).mergedValue
        ) (
          lib.zipAttrsWith (_: lib.concatLists) (
            map (
              def:
              lib.mapAttrs (
                _: v: [
                  {
                    inherit (def) file;
                    value = v;
                  }
                ]
              ) def.value
            ) defs
          )
        );

      # Open undeclared attrset key (either an undeclared class like `funny` or a direct-nested
      # child aspect like `gear.kit.sub`): merges keys by their real types without injecting
      # synthetic `_`/`provides`; when the merged attrset carries aspect content (declared class,
      # attribute, or includes/excludes/provides), stamps its declared `name` and
      # `meta.denChain` (`chain ++ [ key ]`, Den origin + path identity).
      mkNsOpenAttrsType =
        chain: key:
        let
          childChain = chain ++ [ key ];
        in
        lib.mkOptionType {
          name = "denNamespaceOpenAttrs";
          description = "open namespace attrset (undeclared class module or direct-nested child aspect)";
          check = isPlainAttrs;
          merge =
            loc: defs:
            let
              merged = mergeKeyedDefs (mkTypeForOpenKey childChain) loc defs;
            in
            if isAspectShape merged then
              merged
              // lib.optionalAttrs (!(merged ? name)) { name = key; }
              // {
                meta = (merged.meta or { }) // {
                  denChain =
                    if (merged.meta.denChain or null) != null then
                      merged.meta.denChain
                    else
                      childChain;
                };
              }
            else
              merged;
          emptyValue = {
            value = { };
          };
        };

      # Open undeclared key admitting functions/functors alongside plain attrsets: preserves a
      # single callable directly (keeping `lib.functionArgs` intact) and merges mixed module defs
      # via `nsClassModuleType` (`deferredModule`).
      mkNsOpenKeyType =
        chain: key:
        let
          openAttrs = mkNsOpenAttrsType chain key;
        in
        lib.mkOptionType {
          name = "denNamespaceOpenKey";
          description = "open namespace value (attrset or callable)";
          check = v: builtins.isAttrs v || lib.isFunction v;
          merge =
            loc: defs:
            if builtins.length defs == 1 && lib.isFunction (builtins.head defs).value then
              named (chain ++ [ key ]) (builtins.head defs).value
            else if builtins.all (d: isPlainAttrs d.value) defs then
              openAttrs.merge loc defs
            else
              nsClassModuleType.merge loc defs;
        };

      mkNsFreeformAttrsType =
        chain:
        lib.mkOptionType {
          name = "denNamespaceAspectFreeform";
          description = "aspect freeform attributes dispatched by declared class, attribute, or open key";
          check = builtins.isAttrs;
          merge = mergeKeyedDefs (mkTypeForKey chain);
          emptyValue = {
            value = { };
          };
          nestedTypes.elemType = mkNsOpenKeyType chain "<key>";
        };

      nsAspectStructuralKeys = [
        "name"
        "description"
        "includes"
        "excludes"
        "meta"
        "classes"
        "provides"
        "_"
        "_module"
      ];

      mkNsAspectSubmodule =
        chain:
        lib.types.submodule (
          {
            name,
            config,
            options,
            ...
          }:
          let
            directChildKeys = builtins.filter (
              k:
              !(builtins.elem k nsAspectStructuralKeys)
              && !(reserved ? ${k})
              && !((den.classes or { }) ? ${k})
              && !((den.attributes or { }) ? ${k})
            ) (builtins.attrNames config);
            underscoreBundle =
              config.provides
              // {
                includes = map (k: config.${k}) directChildKeys;
              };
            childChain = chain ++ [ name ];
            childType = mkNsAspectType childChain;
          in
          {
            options = {
              name = lib.mkOption {
                type = lib.types.str;
                default = name;
                description = "Aspect name";
              };
              description = lib.mkOption {
                type = lib.types.str;
                default = "Aspect ${name}";
                description = "Aspect description";
              };
              includes = lib.mkOption {
                type = lib.types.listOf lib.types.raw;
                default = [ ];
                description = "Included aspects";
              };
              excludes = lib.mkOption {
                type = lib.types.listOf lib.types.raw;
                default = [ ];
                description = "Excluded aspects";
              };
              meta = lib.mkOption {
                type = lib.types.submodule {
                  options.denChain = lib.mkOption {
                    type = nsAspectChainType;
                    default = childChain;
                    description = "Declared namespace origin and path";
                  };
                  freeformType = lib.types.lazyAttrsOf lib.types.unspecified;
                };
                default = { };
                description = "Aspect metadata";
              };
              classes = lib.mkOption {
                type = lib.types.lazyAttrsOf lib.types.raw;
                default = { };
                description = "Classes this aspect declares";
              };
              provides = lib.mkOption {
                type = lib.types.lazyAttrsOf childType;
                default = { };
                description = "Provided child aspects";
              };
              _ = lib.mkOption {
                type = lib.types.lazyAttrsOf childType;
                default = { };
                apply = _: underscoreBundle;
                description = "Alias for `provides` on write; synthetic child+provides bundle on read (Den #588).";
              };
            };
            config.provides = lib.mkAliasDefinitions options._;
            freeformType = mkNsFreeformAttrsType childChain;
          }
        );

      # Preserves a single function/functor definition verbatim (so `lib.functionArgs` reflects
      # exported providers in internal, raw, and external namespaces, matching Den #352); merges
      # attrset or multi-def aspects through the real `mkNsAspectSubmodule`.
      # A function keeps its arguments and is told apart by where it came in, not by what it holds.
      made = path: "ful:${roster.aspects.pathKey path}";
      named = denChain: f: if builtins.isFunction f then { __fn = f; __functor = _: args: callable.result (made denChain) args (f args); __functionArgs = lib.functionArgs f; name = lib.last denChain; meta = { inherit denChain; __denFul = true; }; } else f;
      mkNsAspectType =
        chain:
        let
          sub = mkNsAspectSubmodule chain;
        in
        lib.mkOptionType {
          name = "denNamespaceAspect";
          description = "Den namespace aspect (submodule attrset or parametric function)";
          check = v: builtins.isAttrs v || lib.isFunction v;
          merge =
            loc: defs:
            if builtins.length defs == 1 && lib.isFunction (builtins.head defs).value then
              named (chain ++ [ (lib.last loc) ]) (builtins.head defs).value
            else
              (if builtins.any (d: lib.isFunction d.value) defs then callable.call (made (chain ++ [ (lib.last loc) ])) true (map (d: d.value) defs) { } else lib.id) (
                sub.merge loc (
                  map (d: if lib.isFunction d.value then d // { value = { includes = [ d.value ]; }; } else d) defs
                )
              );
        };

      nsAspectType = mkNsAspectType [ ];

      namespaceType = lib.types.submodule (
        { name, config, ... }:
        {
          options.schema = lib.mkOption {
            description = "namespace schema — freeform deferred modules per entity kind";
            defaultText = lib.literalExpression "{ }";
            default = { };
            type = lib.types.submodule {
              freeformType = lib.types.lazyAttrsOf lib.types.deferredModule;
            };
          };
          options.classes = lib.mkOption {
            description = "class declarations merged into den.classes on import";
            defaultText = lib.literalExpression "{ }";
            default = { };
            type = lib.types.lazyAttrsOf lib.types.raw;
          };
          options._ = lib.mkOption {
            description = "Bundle of every aspect in this namespace; include to pull them all.";
            readOnly = true;
            type = lib.types.raw;
            default = {
              includes = map (k: config.${k}) (
                builtins.filter (k: !(builtins.elem k structuralKeys)) (builtins.attrNames config)
              );
            };
          };
          freeformType = lib.types.lazyAttrsOf (mkNsAspectType [ name ]);
        }
      );
    in
    {
      inherit namespaceType;
    };

  # Adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/lib/home-env.nix`
  # and `batteries/environment.nix`.
  home-env =
    let
      policy = den.lib.policy;
      hostHasUserWithClass =
        host: class: builtins.any (user: lib.elem class user.classes) (lib.attrValues host.users);

      mkDetectHost =
        {
          className,
          supportedOses ? [
            "nixos"
            "darwin"
          ],
          optionPath,
        }:
        { host, ... }:
        let
          isOsSupported = builtins.elem host.class supportedOses;
          isEnabled = (host.${optionPath} or { }).enable or false;
          hostHasClass = hostHasUserWithClass host className;
        in
        isEnabled && isOsSupported && hostHasClass;

      mkIntoClassUsers =
        className:
        { host, ... }:
        map (user: { inherit host user; }) (
          lib.filter (u: lib.elem className u.classes) (lib.attrValues host.users)
        );

      hostOptions =
        {
          className,
          optionPath,
          getModule,
        }:
        { host, ... }:
        {
          options.${optionPath} = {
            enable = lib.mkOption {
              type = lib.types.bool;
              defaultText = lib.literalExpression "host-has-user-with-class host className";
              default = hostHasUserWithClass host className;
            };
            module = lib.mkOption {
              type = lib.types.deferredModule;
              defaultText = lib.literalExpression "getModule { inherit host inputs; }";
              default =
                if host.class == "external" then
                  _: throw "den: ${optionPath}: host `${host.name}` has class \"external\", which den never builds"
                else
                  getModule { inherit host inputs; };
            };
          };
        };

      makeHomeEnv =
        {
          className,
          ctxName ? className,
          supportedOses ? [
            "nixos"
            "darwin"
          ],
          optionPath,
          getModule,
          forwardPathFn,
          schemaIncludes ? [ ],
        }:
        let
          hostModuleKeyed = host: {
            key = "den:${optionPath}-host-module";
            imports = [ host.${optionPath}.module ];
          };

          forwardRoute =
            host: user:
            policy.route {
              fromClass = className;
              intoClass = host.class;
              path = forwardPathFn { inherit host user; };
              receiver = host;
            };

          userForwardAspect = {
            name = "den:${optionPath}-user-forward";
            includes = [
              (policy.mkPolicy "${ctxName}-user-forward" (
                { host, user, ... }: [ (forwardRoute host user) ]
              ))
            ];
          };

          stripHostClass =
            host: inc:
            let
              drop = [
                host.class
                "os"
              ];
              stripAttrs =
                a:
                builtins.removeAttrs a drop
                // lib.optionalAttrs (a ? includes) { includes = map (stripHostClass host) a.includes; };
            in
            if builtins.isAttrs inc && !(inc ? __functor) then
              stripAttrs inc
            else if lib.isFunction inc then
              lib.setFunctionArgs (args: stripHostClass host (inc args)) (lib.functionArgs inc)
            else
              inc;

          detect = mkDetectHost {
            inherit
              className
              supportedOses
              optionPath
              ;
          };

          policyFn =
            { host, ... }:
            if !(detect { inherit host; }) then
              [ ]
            else
              let
                pairs = mkIntoClassUsers className { inherit host; };
                resolves = map (
                  pair:
                  policy.resolve.withIncludes (
                    [ userForwardAspect ] ++ map (stripHostClass host) schemaIncludes
                  ) { user = pair.user; }
                ) pairs;
              in
              resolves
              ++ [
                (policy.provide {
                  class = host.class;
                  module = hostModuleKeyed host;
                })
              ]
              ++ lib.optional (den.aspects ? os-user-class-fwd) (
                policy.include den.aspects.os-user-class-fwd
              );

          hostSchemaFn =
            { host, ... }:
            lib.optionals (detect { inherit host; }) (map (inc: policy.include inc) schemaIncludes);

          userDetectFn =
            {
              host,
              user,
              home ? null,
              ...
            }:
            let
              isOsSupported = builtins.elem host.class supportedOses;
              hasClass = lib.elem className user.classes;
              hostHasBattery = builtins.any (
                x: builtins.isAttrs x && (x.policies or { }) ? "host-to-${ctxName}-users"
              ) (den.schema.host.includes or [ ]);
              handledByBattery =
                hostHasBattery && detect { inherit host; } && (host.users or { }) ? ${user.name};
            in
            lib.optionals (isOsSupported && hasClass && home == null) (
              lib.optional (!handledByBattery) (policy.include userForwardAspect)
              ++ [
                (policy.provide {
                  class = host.class;
                  module = hostModuleKeyed host;
                  receiver = host;
                })
              ]
              ++ lib.optional (den.aspects ? os-user-class-fwd) (
                policy.include den.aspects.os-user-class-fwd
              )
            );

          hookDeliveryFn =
            {
              host,
              user,
              home ? null,
              ...
            }@userCtx:
            lib.optional
              (
                den.aspects ? os-user-class-fwd
                && builtins.elem host.class supportedOses
                && lib.elem className user.classes
                && home == null
                && !(acceptance.accepts userCtx host user)
              )
              (
                policy.provide {
                  class = host.class;
                  module =
                    _:
                    den.lib.aspects.resolve host.class (acceptance.atCtx userCtx den.aspects.os-user-class-fwd);
                  receiver = host;
                }
              );
        in
        {
          battery = {
            policies."host-to-${ctxName}-users" = policyFn;
            includes = [
              (policy.mkPolicy "host-to-${ctxName}-users" policyFn)
              (policy.mkPolicy "host-to-${ctxName}-schema-includes" hostSchemaFn)
            ];
          };
          userDetect = {
            policies."${ctxName}-user-detect" = userDetectFn;
            includes = [
              (policy.mkPolicy "${ctxName}-user-detect" userDetectFn)
              (policy.mkPolicy "${ctxName}-os-user-class-fwd-host" hookDeliveryFn)
            ];
          };
          hostConf = hostOptions {
            inherit
              className
              optionPath
              getModule
              ;
          };
        };
    in
    {
      inherit makeHomeEnv mkDetectHost mkIntoClassUsers;
    };

  # Adapted from `denful/den@614dec5e` `nix/nixModule/default.nix`.
  nixModule = {
    _module.args.den = config.den;
    imports = [ flakeModule ];
  };

  # Adapted from `denful/den@614dec5e4a8633adbc248d909e771a4c097b2380` `nix/lib/aspects/types.nix`
  # (introspection predicates only — zero copied aspect option type; `policyTypes` is wired in
  # `entry.nix` directly over `core/policy-api.nix`'s `api.registry.type`).
  aspects = {
    # Reads a function's formal arguments via `canTake.upTo { lib = true; config = true; options = true; }`
    # (pure `lib.functionArgs` inspection; distinguishes NixOS submodule functions from parametric aspects).
    isSubmoduleFn = canTake.upTo {
      lib = true;
      config = true;
      options = true;
    };

    # Reads `v.__guard` (true on core's lowered Gen guard records for parametric aspects in
    # `den.aspects.*` and `includes`, without demanding `v.body`) and `{ __fn; __args; }` (true
    # on explicit parametric wrappers). Returns false on static core aspects (which have neither
    # `__guard` nor `__fn`).
    # Point-43 core-truth difference vs Den: for a registered parametric aspect
    # `den.aspects.p = { host, ... }: ...`, core stores the guard record directly at `den.aspects.p`
    # so `isParametricWrapper den.aspects.p` is `true` (whereas Den wraps it in an outer static
    # aspect submodule where the outer record answers `false`).
    isParametricWrapper =
      v: builtins.isAttrs v && ((v.__guard or false) || (v ? __fn && v ? __args));

    # Reads `cv.value` on a content-value entry `{ value; ... }`: true when `cv.value` is a core
    # Gen guard record (`cv.value.__guard or false`, without demanding `body`) OR a parametric
    # function (`lib.isFunction` with non-empty `lib.functionArgs` containing neither `config`
    # nor `options`).
    # Point-43 core-truth difference vs Den: `isParametricContent { value = den.aspects.p; }` for
    # a registered `{ host, ... }: ...` answers `true` on core's guard record (`false` on Den's
    # outer static aspect submodule).
    isParametricContent =
      cv:
      (builtins.isAttrs (cv.value or null) && (cv.value.__guard or false))
      || (
        lib.isFunction (cv.value or null)
        && (
          let
            args = lib.functionArgs cv.value;
          in
          args != { } && !(args ? config) && !(args ? options)
        )
      );

    # Reads a name string and rejects sentinel/module-system placeholder names
    # (`"<anon>"`, `"<function body>"`, and `"[definition ..."`).
    isMeaningfulName =
      name: name != "<anon>" && name != "<function body>" && !(lib.hasPrefix "[definition " name);

    # Reads a name string and tests angle-bracket synthetic names (`"<...>"`, e.g. `"<when>"`, `"<anon>"`).
    isSyntheticName = name: lib.hasPrefix "<" name && lib.hasSuffix ">" name;
  };

  # Adapted from `denful/den@614dec5e` `modules/context/perHost-perUser.nix`.
  perHost =
    aspect:
    lib.warn "den.lib.perCtx [host] is deprecated — use a plain function ({ host, ... }: ...) instead" (
      { host, ... }:
      if lib.isFunction aspect && !builtins.isAttrs aspect then aspect { inherit host; } else aspect
    );

  perUser =
    aspect:
    lib.warn
      "den.lib.perCtx [host,user] is deprecated — use a plain function ({ host, user, ... }: ...) instead"
      (
        { host, user, ... }:
        if lib.isFunction aspect && !builtins.isAttrs aspect then aspect { inherit host user; } else aspect
      );

  perHome =
    aspect:
    lib.warn "den.lib.perCtx [home] is deprecated — use a plain function ({ home, ... }: ...) instead" (
      { home, ... }:
      if lib.isFunction aspect && !builtins.isAttrs aspect then aspect { inherit home; } else aspect
    );
in
{
  __hasLandedAspect = { entity, within ? {} }:
    let origin = den.core.registryRecords.originOf entity;
    in if origin ? landing then origin.landing entity
    else throw "den: __hasLandedAspect: no registered origin, created records require a finalized delivery query";
  inherit
    acceptance
    aspects
    home-env
    nh
    __findFile
    take
    canTake
    parametric
    argsName
    enforcement
    migrations
    nsTypes
    strict
    schema
    schemaUtil
    synthesizePolicies
    perHost
    perUser
    perHome
    ;
}
// lib.optionalAttrs (flakeModule != null) { inherit nixModule; }
