# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
# Entity kinds as declared data, and their instances as graph nodes.
#
# A kind is a gen-schema kind. What the kernel needs to know about it is stated on the kind itself, in collections:
#   registry    the name its instances are declared under (`hosts`); null = not an entity kind
#   perSystem   whether that registry has a system level (`hosts.<system>.<name>`)
#   parent      gen-schema's own: the kind whose instances contain this kind's (`user.parent = "host"`)
#   realize     coordinate -> record -> { class; instantiate; intoAttr; pkgs ?; hostPlatform ?; } | null: how an
#               instance becomes an artifact
#   includes    aspects every instance of the kind has
#   admits      what an instance takes from others: { default; allow; deny; }
# Nothing in this file names a Den kind.
#
# IDENTITY. An instance is identified by where it is declared, its coordinate { kind; system; path; }, `path` being the
# names from its root instance down. `keyOf` encodes it injectively. The coordinate is never read from the instance's
# record, so no field a configuration declares or sets can change it.
#
# DEFINITIONS. A registry is given as its raw definitions, [ { file; value; } ], and only the module system merges them:
# two declarations of one host are two definitions of one instance.
{
  lib,
  schema,
  merge,
}:
let
  M = merge;
  esc = builtins.replaceStrings [ "%" "/" ] [ "%25" "%2F" ];
  keyOf =
    c:
    builtins.concatStringsSep "/" (
      map esc (
        [
          c.kind
          (if c.system == null then "" else c.system)
        ]
        ++ c.path
      )
    );
  moduleOf = at: d: {
    _file = d.file;
    config = lib.setAttrByPath at d.value;
  };

  # ---- definitions read by their shape, their conditions and priorities intact (adapted from Den, nix/lib/entities/user.nix)
  isWrapped = t: t == "if" || t == "override" || t == "order";
  # one definition of an attribute set as attribute sets with the wrappers on each value, so its names need no condition
  pushDown =
    v:
    let
      t = v._type or null;
      onto = f: map (builtins.mapAttrs (_: f)) (pushDown v.content);
    in
    if t == "merge" then
      lib.concatMap pushDown v.contents
    else if t == "if" then
      onto (lib.mkIf v.condition)
    else if t == "override" then
      onto (lib.mkOverride v.priority)
    else if t == "order" then
      onto (lib.mkOrder v.priority)
    else
      [ v ];
  # whether a definition holds, reading only its conditions
  active =
    v:
    let
      t = v._type or null;
    in
    if t == "merge" then
      builtins.any active v.contents
    else if t == "if" then
      v.condition && active v.content
    else if isWrapped t then
      active v.content
    else
      true;
  # whether a definition can say `field`, by shape alone; then whether it does. A condition is read only where the shape says so
  mentions =
    field: v:
    let
      t = v._type or null;
    in
    if t == "merge" then
      builtins.any (mentions field) v.contents
    else if isWrapped t then
      mentions field v.content
    else
      builtins.isAttrs v && v ? ${field};
  says =
    field: v:
    mentions field v
    && builtins.any (p: builtins.isAttrs p && p ? ${field} && active p.${field}) (pushDown v);
  # a definition rewritten below its wrappers; one left empty loses them too, as an empty `mkForce` would still outrank
  empty = lib.mkMerge [ ];
  isEmpty = v: v._type or null == "merge" && v.contents == [ ];
  rewrite =
    f: v:
    let
      t = v._type or null;
      contents = map (rewrite f) v.contents;
      content = rewrite f v.content;
    in
    if t == "merge" then
      if builtins.all isEmpty contents then empty else v // { inherit contents; }
    else if isWrapped t then
      if isEmpty content then empty else v // { inherit content; }
    else
      f v;
  without =
    fields:
    rewrite (
      v:
      if !(builtins.isAttrs v) || lib.isFunction v || v ? _type then
        v
      else if v != { } && removeAttrs v fields == { } then
        empty
      else
        removeAttrs v fields
    );
  dataOnly = rewrite (v: if lib.isFunction v then empty else v);

  # every definition of one attribute, conditions and priorities already discharged by the module system
  collected = M.mkOptionType {
    name = "definitions";
    description = "raw definitions";
    # a fold receives its definitions in reverse module order
    merge = _: defs: lib.reverseList (map (d: { inherit (d) file value; }) defs);
  };
  # the same by shape: { <name> = [ { file; value; } ]; }, each value with the wrappers that stood above it
  writtenByName =
    defs:
    builtins.zipAttrsWith (_: lib.id) (
      lib.concatMap (
        d:
        map (builtins.mapAttrs (
          _: value: {
            inherit (d) file;
            inherit value;
          }
        )) (pushDown d.value)
      ) defs
    );
  # a field of a shared entry, merged with no schema: attribute sets by key, lists joined, else they must agree
  field = M.mkOptionType {
    name = "registryField";
    description = "registry field";
    check = _: true;
    merge =
      loc: defs:
      let
        values = map (d: d.value) defs;
      in
      if builtins.length values == 1 && !(builtins.isAttrs (builtins.head values)) then
        builtins.head values
      else if builtins.all (v: builtins.isAttrs v && !(lib.isStringLike v)) values then
        (M.evalModuleTree { } (
          [ { options.at = M.mkOption { type = M.types.lazyAttrsOf field; }; } ]
          ++ map (d: {
            _file = d.file;
            config.at = d.value;
          }) (lib.reverseList defs)
        )).config.at
      else if builtins.all builtins.isList values then
        builtins.concatLists values
      else if builtins.length values == 1 || builtins.all (v: v == builtins.head values) values then
        builtins.head values
      else
        throw "den: the option `${lib.showOption loc}' has conflicting definitions";
  };
  definitionsByName =
    defs:
    (M.evalModuleTree { } (
      [
        {
          options.at = M.mkOption {
            type = M.types.attrsOf collected;
            default = { };
          };
        }
      ]
      ++ map (moduleOf [ "at" ]) defs
    )).config.at;

  unique = what: {
    default = null;
    identity = false;
    merge =
      acc: val:
      if acc != null && val != null then
        throw "den: a kind's `${what}` is declared twice"
      else if val == null then
        acc
      else
        val;
  };
  # accepted by name so that using one is refused; `instantiate` reads each, so the refusal always fires
  unsupported = [
    "admits"
  ];
  # who may exclude the policies an entity of the kind registers: of what the layers say, the strictest holds
  enforcement = [ "lenient" "per-policy" "strict" ];
  strictest =
    a: b:
    let
      rank = v: lib.lists.findFirstIndex (e: e == v) (throw "den: a kind's `policyEnforcement` is one of ${builtins.concatStringsSep ", " enforcement}; got ${builtins.toJSON v}") enforcement;
    in
    if a == null then (if b == null then null else builtins.seq (rank b) b)
    else if b == null || rank a >= rank b then a
    else b;
  # what a kind includes or excludes names a policy or an aspect by its value, as in Den; a list of them is one entry
  references = what: {
    default = [ ];
    identity = false;
    merge =
      let
        check = v:
          if builtins.isList v then map check v
          else if builtins.isAttrs v || lib.isFunction v then v
          else throw "den: den.schema.<kind>.${what}: expected a policy or aspect reference, got ${if builtins.isString v then ''"${v}"'' else builtins.typeOf v}";
      in
      a: b: a ++ map check b;
  };
  collections = {
    registry = unique "registry";
    isEntity = {
      default = false;
      merge = a: b: a || b;
    };
    realize = unique "realize";
    perSystem = {
      default = false;
      identity = false;
      merge = a: b: a || b;
    };
    isStrict = {
      default = false;
      identity = false;
      merge = a: b: a || b;
    };
    includes = references "includes";
    excludes = references "excludes";
    # what an entity of the kind takes from others: a layer that says "deny" is not loosened by one that says nothing
    admits = {
      default = {
        default = null;
        allow = [ ];
        deny = [ ];
      };
      identity = false;
      merge = a: b: {
        default = if a.default or null == "deny" || b.default or null == "deny" then "deny" else b.default or (a.default or null);
        allow = a.allow or [ ] ++ b.allow or [ ];
        deny = a.deny or [ ] ++ b.deny or [ ];
      };
    };
    policyEnforcement = {
      default = null;
      identity = false;
      merge = strictest;
    };
    isolated = {
      default = false;
      identity = false;
      merge = a: b: a || b;
    };
  };
in
{
  inherit keyOf definitionsByName;

  # schemaDefs     [ { file; value; } ]: definitions of the kinds, Den's own first
  # registryDefs   { <registry> = [ { file; value; } ]; }: definitions of every registry. For a contained kind these are
  #                shared: each reaches every parent that lists the name
  # atCoordinate   kind -> { system; name; } -> [ module ]: what an instance takes from its coordinate
  # systems        the names read as a system level; any other key is an instance that states its `system` itself
  # sharedOnly     kind -> the fields of a shared entry that say something about it and are no instance's
  # declaredBeside registry -> names a configuration declares as options beside the shared entries; an instance of that name
  #                is refused
  # sharedFile     the label shared definitions carry
  instantiate =
    {
      schemaDefs,
      registryDefs,
      specialArgs ? { },
      atCoordinate ? _: _: [ ],
      systems ? lib.systems.flakeExposed,
      sharedFile ? "<den.users registry delivery>",
      sharedOnly ? { },
      declaredBeside ? { },
      # the finished kinds, where another evaluation of this configuration has them: a kind is built once
      finished ? null,
    }:
    let
      args = {
        inherit lib;
      }
      // specialArgs;
      # The option itself, as Den declares it, and no pass that resolves parents by name: a kind may name what it inherits by
      # value, read off this very result, and such a pass looks at each entry to see whether it is a name
      kinds =
        if finished != null then finished else
        (M.evalModuleTree { } (
          [
            {
              options.schema = schema.mkSchemaOption {
                strict = false;
                specialArgs = args;
                inherit collections;
                computed = values: defs: {
                  isEntity = values.isEntity || builtins.any (d:
                    !builtins.isAttrs d.value || removeAttrs d.value (builtins.attrNames collections ++ [ "parent" "collisionPolicy" ]) != { }
                  ) defs;
                };
              };
            }
            { schema = lib.genAttrs [ "default" "flake" "flake-parts" "flake-system" "fleet" ] (_: { }); }
          ]
          ++ map (moduleOf [ "schema" ]) schemaDefs
        )).config.schema;

      entityKinds = builtins.filter (k: kinds.${k}.registry != null) kinds._kindNames;
      parentOf = lib.genAttrs entityKinds (
        k:
        let
          p = kinds.${k}.parent;
        in
        # a parent with no registry declares no instances: what is below one is known when a policy creates it
        if p == null || builtins.elem p entityKinds then p else null
      );
      cyclic = builtins.filter (
        k:
        builtins.foldl' (p: _: if p == null then null else parentOf.${p}) k ([ 0 ] ++ entityKinds) != null
      ) entityKinds;
      childrenOf = k: builtins.filter (c: parentOf.${c} == k) entityKinds;
      rootKinds = builtins.filter (k: parentOf.${k} == null) entityKinds;
      registryName = k: kinds.${k}.registry;
      kindOfRegistry =
        let
          by = lib.groupBy registryName entityKinds;
          clash = lib.filterAttrs (_: ks: builtins.length ks > 1) by;
        in
        if clash != { } then
          throw "den: registry `${builtins.head (builtins.attrNames clash)}` is declared by kinds ${builtins.concatStringsSep ", " (builtins.head (builtins.attrValues clash))}"
        else
          builtins.mapAttrs (_: builtins.head) by;
      unknown = builtins.filter (r: !(kindOfRegistry ? ${r})) (builtins.attrNames registryDefs);

      # ---- shared definitions of a contained kind
      shared = lib.genAttrs (builtins.filter (k: parentOf.${k} != null) entityKinds) (
        k: writtenByName (registryDefs.${registryName k} or [ ])
      );
      # a shared entry reaches the parents that list its name themselves, whatever a condition elsewhere says
      listedIn =
        reg: options:
        builtins.attrNames (
          definitionsByName (
            builtins.filter (d: d.file != sharedFile) options.${reg}.definitionsWithLocations
          )
        );
      sharedModule =
        child:
        { options, ... }:
        let
          reg = registryName child;
          listed = listedIn reg options;
        in
        {
          _file = sharedFile;
          config.${reg} =
            builtins.mapAttrs (
              n: defs:
              lib.mkIf (builtins.elem n listed) (
                lib.mkMerge (map (d: without (sharedOnly.${child} or [ ]) d.value) defs)
              )
            ) shared.${child}
            # a name that is a declared option of the shared registry, not an entry
            // lib.genAttrs (declaredBeside.${reg} or [ ]) (
              n:
              lib.mkIf (builtins.elem n listed) (
                throw "den.${reg}.${n} is a declared option, not a ${child}, but a ${parentOf.${child}} lists a ${child} named `${n}`; rename the ${child} or the option."
              )
            );
        };

      # ---- registries
      # `parent` is the containing instance's kind and record; its record is the child's module argument of that name
      registryOption = registryWith [ ];
      registryWith =
        also: system: parent: kind:
        schema.mkInstanceRegistry {
          strict = kinds.${kind}.isStrict;
          specialArgs = args // { denRegistered.strict = kinds.${kind}.isStrict; };
          extraModules =
            lib.optional (parent != null) { config._module.args.${parent.kind} = parent.record; }
            ++ [ ({ name, ... }: { imports = atCoordinate kind { inherit system name; }; }) ]
            ++ lib.concatMap (child: [
              (
                { config, ... }:
                {
                  options.${registryName child} = registryOption system {
                    inherit kind;
                    record = config;
                  } child;
                }
              )
              (sharedModule child)
            ]) (childrenOf kind)
            ++ also;
        } kinds.${kind};

      # `<registry>.<system>` as declared, and an instance written without the system level under the `system` it states
      bySystem =
        reg:
        let
          split = definitionsByName (registryDefs.${reg} or [ ]);
          flat = builtins.filter (n: !(builtins.elem n systems)) (builtins.attrNames split);
          systemOf =
            n:
            let
              s =
                (M.evalModuleTree { } (
                  [
                    {
                      options.at.system = M.mkOption {
                        type = M.types.nullOr M.types.str;
                        default = null;
                      };
                      config._module.freeformType = M.types.lazyAttrsOf M.types.raw;
                    }
                    { config._module.args = { inherit lib; }; }
                  ]
                  ++ map (d: {
                    _file = d.file;
                    config.at.system = lib.mkIf (d.value ? system) d.value.system;
                  }) split.${n}
                )).config.at.system;
            in
            if s != null then
              s
            else
              throw "den: ${reg}.${n}: `${n}` is not a system, and an instance declared without one must state its `system`";
          nested = lib.concatMap (
            sys:
            map (d: {
              inherit sys;
              inherit (d) file value;
            }) split.${sys}
          ) (builtins.filter (n: builtins.elem n systems) (builtins.attrNames split));
          lifted = lib.concatMap (
            n:
            map (d: {
              sys = systemOf n;
              inherit (d) file;
              value.${n} = d.value;
            }) split.${n}
          ) flat;
        in
        lib.groupBy (d: d.sys) (nested ++ lifted);
      systemsOf = lib.genAttrs (builtins.filter (k: kinds.${k}.perSystem) rootKinds) (
        k: bySystem (registryName k)
      );

      registries =
        (M.evalModuleTree { } (
          lib.concatMap (
            kind:
            let
              reg = registryName kind;
            in
            if kinds.${kind}.perSystem then
              lib.concatLists (
                lib.mapAttrsToList (
                  sys: defs:
                  [ { options.den.${reg}.${sys} = registryOption sys null kind; } ]
                  ++ map (moduleOf [
                    "den"
                    reg
                    sys
                  ]) defs
                ) systemsOf.${kind}
              )
            else
              [ { options.den.${reg} = registryOption null null kind; } ]
              ++ map (moduleOf [
                "den"
                reg
              ]) (registryDefs.${reg} or [ ])
          ) rootKinds
        )).config.den or { };

      # one instance of a contained kind outside any parent's registry, from the shared definitions of its name plus `extra`
      # (a standalone home's user): its container is whatever `parent` the caller gives
      sharedInstance =
        kind:
        {
          system,
          parent,
          name,
          extra ? { },
        }:
        let
          reg = registryName kind;
          at = [
            "den"
            reg
            name
          ];
        in
        (M.evalModuleTree { } (
          [
            { options.den.${reg} = registryWith [ extra ] system parent kind; }
            # present with no entry, and below a whole entry of any priority
            { config = lib.setAttrByPath at (lib.mkOptionDefault { }); }
          ]
          ++ map (d: {
            _file = sharedFile;
            config = lib.setAttrByPath at (without (sharedOnly.${kind} or [ ]) d.value);
          }) (shared.${kind}.${name} or [ ])
        )).config.den.${reg}.${name};

      # ---- nodes: every instance, containers before what they contain
      nodesUnder =
        system: parent: kind: instances:
        lib.concatMap (
          name:
          let
            coordinate = {
              inherit kind system;
              path = (if parent == null then [ ] else parent.coordinate.path) ++ [ name ];
            };
            node = {
              inherit
                coordinate
                kind
                name
                system
                ;
              key = keyOf coordinate;
              parent = if parent == null then null else parent.key;
              record = instances.${name};
            };
          in
          [ node ]
          ++ lib.concatMap (c: nodesUnder system node c node.record.${registryName c}) (childrenOf kind)
        ) (builtins.attrNames instances);
      nodes = lib.concatMap (
        kind:
        let
          reg = registryName kind;
        in
        if kinds.${kind}.perSystem then
          lib.concatMap (sys: nodesUnder sys null kind registries.${reg}.${sys}) (
            builtins.attrNames systemsOf.${kind}
          )
        else
          nodesUnder null null kind registries.${reg}
      ) rootKinds;

      # what a shared registry says by itself: no parent's values and no schema default
      sharedEntries =
        k: defs:
        (M.evalModuleTree { } (
          [
            {
              options.den.${registryName k} = M.mkOption {
                default = { };
                type = M.types.attrsOf (
                  M.types.submodule { config._module.freeformType = M.types.lazyAttrsOf field; }
                );
              };
            }
          ]
          ++ lib.concatLists (
            lib.mapAttrsToList (
              n:
              map (d: {
                _file = d.file;
                config.den.${registryName k}.${n} = d.value;
              })
            ) defs
          )
        )).config.den.${registryName k};
      sharedView = lib.mapAttrs' (
        k: byName: lib.nameValuePair (registryName k) (sharedEntries k byName)
      ) shared;
      # the shared entries that say `name`, each as its data alone: a function may need its parent, and a priority on the whole
      # entry ranks its fields. Which entries these are is read from their shape first, so another entry's condition may read
      # what this decides
      sharedSaying =
        k: name:
        let
          byName = builtins.mapAttrs (_: map (d: d // { value = dataOnly d.value; })) shared.${k};
          named = lib.filterAttrs (
            n: defs:
            builtins.addErrorContext
              "while finding user assignments: den.${registryName k}.${n} could not be evaluated"
              (builtins.any (d: says name d.value) defs)
          ) byName;
        in
        builtins.mapAttrs (
          n: defs:
          (sharedEntries k {
            ${n} = lib.concatMap (d: map (value: d // { inherit value; }) (pushDown d.value)) defs;
          }).${n}
        ) named;
      # what a configuration reads as `den.schema` waits for none of these: a kind may be written from another kind
      checked =
        if unknown != [ ] then
          throw "den: definitions were given for registry `${builtins.head unknown}`, which no kind declares"
        else if
          builtins.any (k: builtins.any (c: builtins.seq kinds.${k}.${c} false) unsupported) kinds._kindNames
        then
          null
        else if cyclic != [ ] then
          throw "den: kind `${builtins.head cyclic}` is contained in itself, which this kernel does not support"
        else
          true;
    in
    {
      inherit keyOf kinds;
    }
    // builtins.mapAttrs (_: builtins.seq checked) {
      inherit
        entityKinds
        parentOf
        nodes
        sharedInstance
        sharedSaying
        ;
      # what a configuration reads as `den.<registry>`
      registry = registries // sharedView;
    };
}
