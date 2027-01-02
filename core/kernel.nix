# The native Den kernel. EXPERIMENTAL.
#
# One graph per fleet: entities (core/kinds.nix) and aspects (gen-aspects) are nodes, containment and `includes` are
# edges. What an entity receives is gen-delivery's projection of that graph in declared pre-order; content that crosses
# to another entity is a declared route; the module system runs last, once per realized entity. The kernel states kinds,
# routes and builders as data and walks nothing itself.
#
# ARGUMENTS
#   gen           the Gen hub's roster (`gen.lib.roster`)
#   lib           nixpkgs' lib
#   env           what a configuration's inputs supply, all optional and refused where missing:
#                 { nixosSystem; darwinSystem; homeManagerConfiguration; homeManagerModules.<class>; pkgsFor = system: pkgs; }
#   specialArgs   extra arguments of kind modules (`lib` is always there)
#   moduleArgs    names of further arguments the class module systems supply (`inputs`, `self'`): a class module that
#                 requires a name neither listed here nor a kind is refused
#   and the configuration, each part as its RAW definitions, [ { file; value; } ], unmerged (an option's
#   `definitionsWithLocations`):
#   schema        den.schema.<kind>
#   registries    { hosts; homes; users; <a custom kind's registry>; }
#   declaredBeside  { users = [ name ]; }: the options a configuration declares under `den.users`, left out of `registries`
#   aspects       den.aspects
#   default       den.default
#   classes       den.classes
#   classesBeside  { <class> = declaration; }: those that the aspects of `den.ful` and its namespaces declare
#   attributes    den.attributes, `{ description; type; from; }` each (core/attributes.nix)
#   reservedKeys  den.reservedKeys
#   predicates    den.predicates, for `den.users.<name>.hosts`; `quietPredicates` silences the warning for an inline function
#   bare          an entity has what it says itself and nothing its kind or the configuration gives every entity (`resolve`)
#   collisionPolicy  den.config.classModuleCollisionPolicy: "error", "den-wins" or "class-wins"
#   batteries     den.batteries, what a configuration adds to the catalog
#   batteryArgs   what the batteries take from the configuration: `inputs`, `withSystem`, `policy`, `den`
{
  gen,
  lib,
  env ? { },
  specialArgs ? { },
  moduleArgs ? [ ],
  schema ? [ ],
  registries ? { },
  declaredBeside ? { },
  aspects ? [ ],
  default ? [ ],
  classes ? [ ],
  classesBeside ? { },
  attributes ? [ ],
  reservedKeys ? [ ],
  batteries ? [ ],
  policiesDecl ? { },
  policyValues ? { },
  builtinPolicies ? [ ],
  declaredSystems ? [ ],
  outputPolicies ? [ ],
  policyAt ? { },
  policyBindsDecl ? { },
  batteryArgs ? { },
  predicates ? { },
  quietPredicates ? false,
  bare ? false,
  boundKinds ? [],
  collisionPolicy ? "error",
  finishedKinds ? null,
}@configuration:
let
  # selected: null, or the scopes policies created and who stands in them: { hosts; frames; kinds; systems; }
  view = selected:
let
    M = gen.merge;
    file = "<den>";

    settings = import ./settings.nix {
      inherit lib;
      inherit (gen) merge;
    };

    # ---- classes
    toHost = "den:to-host";
    classOption =
      description: type: default:
      M.mkOption { inherit description type default; };
    # as in Den, a description has no default: reading one nobody wrote is an error
    describes =
      description:
      M.mkOption {
        inherit description;
        type = M.types.str;
      };
    # An aspect may declare a class (`den.aspects.<name>.classes.<class>`), and another definition of `den.aspects` may be a part of that tree. So the
    # tree that is read for the declarations, and that a configuration reads, is made with the classes of `den.classes` alone.
    statedClasses = classesFrom classes;
    declaredClasses = builtins.foldl' (all: n: all // statedTree.aspects.${n}.classes or { }) classesBeside
      (builtins.sort builtins.lessThan (lib.concatMap (a: builtins.filter (n: a.${n} ? classes || a.${n} ? _type) (builtins.attrNames a)) writtenAspects));
    # the definitions of `den.aspects`, as the module system settles them
    writtenAspects = standingOf (map (d: d.value) aspects);
    classesOf = if declaredClasses == { } then statedClasses else classesFrom (classes ++ [ { file = "<den.aspects.*.classes>"; value = declaredClasses; } ]);
    classesFrom = classes:
      (M.evalModuleTree { } (
        [
          {
            options.classes = M.mkOption {
              type = M.types.attrsOf (
                M.types.submodule {
                  options = {
                    description = describes "what this class configures";
                    receivesOs = classOption "whether a host of this class receives `os` content" M.types.bool false;
                    forwardTo =
                      classOption
                        "for a class whose content a forward delivers: { class; path; }, where it goes by default"
                        (M.types.nullOr M.types.raw)
                        null;
                    parentPath =
                      classOption
                        "for a nested class, a function from a member's name to its place in the enclosing configuration"
                        (M.types.nullOr M.types.raw)
                        null;
                    parentArg =
                      classOption "for a nested class, the argument naming the enclosing configuration"
                        (M.types.nullOr M.types.str)
                        null;
                  };
                }
              );
            };
            config.classes = catalog.environments.classes // {
              nixos = {
                description = lib.mkDefault "NixOS system configuration";
                receivesOs = lib.mkDefault true;
              };
              darwin = {
                description = lib.mkDefault "nix-darwin system configuration";
                receivesOs = lib.mkDefault true;
              };
              external.description = lib.mkDefault "A machine described in den but not built by den";
              os.description = lib.mkDefault "Convenience class forwarding to both nixos and darwin";
              user = {
                description = lib.mkDefault "Lightweight user environment forwarding to OS users.users";
                parentArg = lib.mkDefault "osConfig";
              };
              homeManager = {
                description = lib.mkDefault "Home Manager user environment";
                parentArg = lib.mkDefault "osConfig";
                parentPath = lib.mkDefault (userName: [
                  "home-manager"
                  "users"
                  userName
                ]);
              };
              # what a user's aspect sets on its host whatever the host accepts, as Den's account batteries do
              ${toHost} = { };
            };
          }
        ]
        ++ map (d: {
          _file = d.file;
          config.classes = d.value;
        }) classes
      )).config.classes;
    classNames = builtins.attrNames classesOf;
    parentArgsOf = classes: builtins.filter (a: a != null) (map (c: c.parentArg) (builtins.attrValues classes));
    parentArgs = parentArgsOf classesOf;

    # ---- attributes
    attributesDeclared =
      let
        fields = [
          "description"
          "type"
          "from"
        ];
        written = kindsLib.definitionsByName attributes;
        declared =
          name: defs:
          let
            stray = lib.unique (
              lib.concatMap (
                d:
                lib.optionals (builtins.isAttrs d.value && !(d.value ? _type)) (
                  lib.subtractLists fields (builtins.attrNames d.value)
                )
              ) defs
            );
            by = builtins.head stray;
          in
          if stray != [ ] then
            throw "den: den.attributes.${name} has no field `${by}`; a Den attribute declaration takes `description` and `type`. Definition values:${
              lib.options.showDefs (
                map (d: d // { value = d.value.${by}; }) (
                  builtins.filter (d: builtins.isAttrs d.value && d.value ? ${by}) defs
                )
              )
            }"
          else
            (M.evalModuleTree { } (
              [
                {
                  options.attributes = M.mkOption {
                    default = { };
                    type = M.types.attrsOf (
                      M.types.submodule {
                        options = {
                          description = describes "what this attribute carries";
                          type = classOption "the type each value is merged by" (M.types.nullOr M.types.raw) null;
                          from = classOption "what a node of each kind reads besides its own values" (M.types.attrsOf (
                            M.types.listOf M.types.raw
                          )) { };
                        };
                      }
                    );
                  };
                }
              ]
              # a bare string is an attribute's description
              ++ map (d: {
                _file = d.file;
                config.attributes.${name} =
                  if builtins.isString d.value then { description = d.value; } else d.value;
              }) defs
            )).config.attributes.${name};
        both = builtins.filter (n: statedClasses ? ${n}) (builtins.attrNames written);
      in
      if both != [ ] then
        throw "den: den.classes and den.attributes both define '${builtins.concatStringsSep "', '" both}'; use distinct names."
      else
        builtins.mapAttrs declared written;
    attributeNames = builtins.attrNames attributesDeclared;
    # The positions an attribute stands at in this graph: the entities and, beside them, the scopes a policy opened below one.
    positionsHere = {
      nodes = nodes // opened;
      keys = keys ++ builtins.attrNames opened;
      inherit (effects) pipes unheard bindings;
      configOf = key: if isOpened key then null else if builds ? ${key} then configOf key else builtOf key;
      configless = key: let at = nodeOver key; in isCreated at && builtOf at == null;
      # what stands in an opened scope is evaluated with the entity it was opened for
      producerArgs = place:
        let
          key = nodeOver place;
          n = nodes.${key};
          hostConfig = configOf n.parent;
          classes = if n.kind == "user" then n.record.classes else [];
          nested = lib.findFirst (c: classesOf.${c}.parentPath or null != null) null classes;
        in if builds ? ${key} then { config = configOf key; }
        else if isCreated key then { config = builtOf key; }
        else if nested != null then {
          config = lib.attrByPath (classesOf.${nested}.parentPath n.record.userName)
            (throw "den: no ${nested} configuration at ${key}") hostConfig;
          ${classesOf.${nested}.parentArg or "osConfig"} = hostConfig;
        } else { config = throw "den: a Den attribute value emitted at ${scopeName place} reads `config`, but ${label key} has no configuration of its own"; };
      contextOf = key: if isOpened key then contextOf opened.${key}.row // opened.${key}.own else contextOf key;
      itemsAt = key: lib.optionals (!(isOpened key)) (itemsAt key) ++ brought key;
      # how an item was written: a policy's include says it of itself, what the graph delivers is asked by its node
      unnamed = _: item: item.unnamed or (authored.isUnnamed (item.eid.id or item.eid) item.entry);
      inherit scopeName;
      opened = isOpened;
      spawned = key: parentViews ? ${"parent-view:" + key} && effects.spawnsAt key != [ ];
      spawnItems = key: itemsIn "parent-view:${key}" key;
      peerGroup = k: if regional k then selected.hosts.${k}.parent else null;
    };
    attributeValues =
      if scoped then selected.attributeValues else
      let graph = whole.positionsHere; in
      import ./attributes.nix {
        inherit lib gen entityKinds;
        attributes = attributesDeclared;
        inherit (graph) pipes bindings configOf configless producerArgs;
        configArgs = lib.unique ([ "config" ] ++ parentArgs);
        graph = graph // {
          nameOfItem = item:
            let
              name = item.entry.name or (item.label or item.oid);
              loc = item.entry.meta.loc or [ ];
              inline = builtins.length loc >= 3 && lib.last (lib.init loc) == "includes" && lib.last loc == name;
              pos = builtins.match ''[[].*,"includes",([0-9]+)[]]'' name;
            in
            if inline && pos != null then
              "${lib.last (lib.init (lib.init loc))}/<anon>:${builtins.head pos}"
            else name;
        };
      };
    opened = lib.listToAttrs (map (s: lib.nameValuePair s.key (s // { system = s.own.system or nodes.${s.row}.system; })) effects.scopes);
    isOpened = key: !(nodes ? ${key});
    nodeOver = key: if isOpened key then opened.${key}.row else key;
    openedAt = builtins.groupBy (s: s.row) effects.scopes;
    # What a policy includes where the same declaration stands by itself is there once.
    brought = key:
      let given = effects.emittedAt key; in
      if given == [ ] then [ ] else
      let stands = if isOpened key then { } else lib.genAttrs (map (item: item.oid) (itemsAt key)) (_: true); in
      builtins.filter (x: !(stands ? ${x.oid})) (gen.graph.expandPreorder { } { roots = given; key = x: x.oid; edges = _: [ ]; }).nodes;
    # the arguments a class module evaluated for `key` receives beside the module system's own
    attributeArgs = key: args:
      if isSystemScope key then lib.genAttrs attributeNames (name: throw "den: `${name}` is read in the scope of a system itself, which holds no attributes yet; read it in a scope a policy creates there")
      else attributeValues.argsAt key (removeAttrs args attributeNames);
    isSystemScope = key: lib.hasPrefix "scope/" key && builtins.any (f: scopeKey f == key) (builtins.attrValues systemsAbove);
    attributeModule =
      key:
      { config, lib, ... }@args:
      builtins.seq (attributeValues.typed == [ ] || builtins.all attributeValues.validateAt ([ key ] ++ map (s: s.key) (openedAt.${key} or [ ]))) {
        _file = file;
        _module.args = attributeArgs key (args // config._module.args);
      };
    # the entities a node is evaluated with: itself and what contains it
    contextOf =
      key: lib.listToAttrs (map (a: lib.nameValuePair nodes.${a}.kind suppliedOf.${a}) (ancestorsOf key));
    # v1's scope id, which orders nodes and names them in messages: the sorted `kind=name` pairs, `system` among them
    scopeName = key: builtins.concatStringsSep "," (lib.mapAttrsToList (k: v: "${k}=${v}") (namesAt key));
    namesAt = key:
      if isOpened key then namesAt opened.${key}.parent // { ${opened.${key}.kind} = opened.${key}.name; }
      else lib.listToAttrs (map (a: lib.nameValuePair nodes.${a}.kind nodes.${a}.name) (ancestorsOf key))
        // lib.optionalAttrs (nodes.${key}.system != null) { inherit (nodes.${key}) system; };
    # What a node reaches, each item once in the delivered pre-order. An item is whose list it stands in, whatever it was applied to: a host's function
    # of one of its users gives to the host. It is another's only if it was given another entity of a kind the node's own scope holds.
    itemsAt = key: itemsIn key key;
    itemsIn = itemsOf projected;
    # One element is asked for by its key where the graph answers that: listing the keys may need another entity.
    itemsOf =
      projection: node: key:
      let
        g = projection.contentGraph.${node};
        own = (scopeOf key).sources;
        isOwn =
          item:
          let
            id = (if g ? itemAt then g.itemAt item else g.items.${item}).eid;
            vertex = if builtins.isString id then row.vertices.${id} or null else null;
          in
          vertex == null || builtins.all (k: !(kinds ? ${k} && own ? ${k}) || own.${k} == vertex.formals.${k}) (builtins.attrNames vertex.formals);
        row = rowOf node;
        order = gen.graph.expandPreorder { } {
          inherit (g) roots;
          key = x: x;
          edges = x: if isOwn x then (if g ? itemAt then g.itemAt x else g.items.${x}).successors else [ ];
        };
      in
      map (x: (if g ? itemAt then g.itemAt x else g.items.${x}) // { key = x; }) (builtins.filter isOwn order.nodes);

    # ---- entities
    conditions = import ./conditions.nix { inherit lib gen; };
    denKinds = import ./den-kinds.nix { inherit lib env; query = askResolved; };
    kindsLib = import ./kinds.nix {
      inherit lib;
      inherit (gen) schema merge;
    };
    entities = kindsLib.instantiate {
      schemaDefs = denKinds.schemaDefs ++ [ catalog.environments.schema ] ++ schema;
      registryDefs = registries;
      finished = if scoped then selected.kinds else finishedKinds;
      inherit specialArgs;
      inherit (denKinds) sharedOnly;
      inherit declaredBeside;
      atCoordinate = denKinds.atCoordinate (
        entities
        // {
          inherit configOf mainModuleOf;
          assigns = conditions.assigns {
            systemsOf =
              name:
              builtins.filter (s: entities.registry.hosts.${s} ? ${name}) (
                builtins.attrNames entities.registry.hosts
              );
            inherit predicates;
            quiet = quietPredicates;
          };
        }
      );
    };
    inherit (entities) kinds;
    partsKind = "flake-parts";
    systemIncludes = builtins.filter (p: p.__isPolicy or false && !(builtins.elem p.name rootCuts)) (kinds."flake-system".includes or []);
    systemPolicies = map (name: { inherit name; __isPolicy = true; fn = policiesDecl.${name}; }) (policyAt.system or [ ]);
    # A policy of the flake or of a system that asks for an entity fires at the first one below that has all it asks for. Den's own are listed
    # there by themselves, for they need no scope above to be decided first.
    rootPolicies = builtins.mapAttrs (kind: _: builtins.filter (p:
      builtIn p && !(builtins.elem p.name rootCuts)
      && builtins.any (a: builtins.elem a entityKinds) (builtins.attrNames (lib.filterAttrs (_: o: !o) (lib.functionArgs p.fn)))
    ) kinds.${kind}.includes) asksRoot;
    # Which aspects there are must not depend on what the kinds include: an entry may be an aspect
    asksRoot = lib.filterAttrs (kind: _: !bare && (kinds.${kind}.includes or [ ]) != [ ]) { flake = null; flake-system = null; };
    # a scope the flake creates, and what stands in it, is below no system
    rootsAbove = n:
      let above = n.frame.above or (if regional n.key then selected.hosts.${n.key}.above else null);
      in builtins.filter (kind: above == null || builtins.any (f: f.kind == kind) above) (builtins.attrNames asksRoot);
    # a policy of the flake or of a system other than Den's own can bind, exclude or register something for all below
    flakeGives = !bare && builtins.any (v: !(builtIn v)) (kinds.flake.includes or [ ]);
    askedSystems =
      if !flakeGives && (kinds."flake-system".includes or [ ]) == [ ] && systemPolicies == [ ] && stockRoutes == [ ] || builtins.elem "flake-to-systems" (cutsAt "flake") then
        [ ]
      else if configuration ? declaredSystems then
        lib.unique declaredSystems
      else
        lib.unique (builtins.filter (x: x != null) (map (n: n.system) entities.nodes));
    stockRoutes = builtins.filter (p:
      !(builtins.elem p.name rootCuts || builtins.any (q: p.name == q.name) systemIncludes)
    ) outputPolicies;
    # The finite positions come from the declaration. Only a fired resolve selects one.
    partsEnabled = !bare && kinds ? flake-parts && systemIncludes != [] && !(builtins.elem "flake-to-systems" (cutsAt "flake"));
    partsKey = system: entities.keyOf {kind=partsKind; inherit system; path = [ "flake-parts-${system}" ];};
    partsNodes = lib.optionals partsEnabled (map (system: {
      key = partsKey system;
      kind = partsKind;
      inherit system;
      parent = null;
      name = "flake-parts-${system}";
      record = { name = "flake-parts-${system}"; class = partsKind; };
    }) (lib.unique declaredSystems));
    # Loading an aspect must not depend on whether that very aspect activates a system policy.
    entityKinds = entities.entityKinds ++ createdKinds ++ lib.optional (kinds ? flake-parts) partsKind;
    # a kind that names no registry has no instances until a policy creates one; that it is a kind is declared all the same
    createdKinds = builtins.filter (k: kinds.${k}.registry == null) (
      lib.subtractLists [ "aspect" "conf" "default" "flake" partsKind "flake-system" ] kinds._kindNames
    );
    scopeKinds = entityKinds ++ lib.subtractLists entityKinds boundKinds;
    # A declared aspect is read before any scope is found, so what policies will bind there is not known. A function that asks
    # for a name nobody declares asks for its scope as a whole, and is given that name when it is applied in one (asked.nix).
    wholeScope = import ./asked.nix { inherit lib; };
    coordinates = lib.unique (scopeKinds ++ [ "system" wholeScope.scope "denLate" ]);

    builtIn = v: v.__isPolicy or false && ((import ./policy-origin.nix).isChannel v || builtins.elem v.name builtinPolicies);
    aspectsOnly = refs: builtins.filter (r: !(builtIn r)) refs;
    excludedPolicies = refs: map (r: r.name) (builtins.filter builtIn (lib.flatten refs));
    cutsAt = kind: excludedPolicies (kinds.${kind}.excludes or [ ]);
    rootCuts = cutsAt "flake" ++ cutsAt "flake-system";
    enabled = key: name:
      !(builtins.elem name rootCuts || builtins.any (n:
        builtins.elem name (cutsAt nodes.${n}.kind ++ excludedPolicies (nodes.${n}.record.excludes or [ ]))
      ) (ancestorsOf key));
    scoped = selected != null;
    isCreated = key: nodes.${key}.created or false;
    # a scope a policy created of a kind that has no registry, as a node: known by its place, for one record may stand in two
    scopeKey = f: "scope/${f.key}";
    isScope = f: builtins.elem f.kind createdKinds;
    scopeAbove = f:
      let above = builtins.filter isScope f.above;
      in if above == [ ] then null else scopeKey (lib.last above);
    scopeNodes = lib.optionals scoped (map (f:
      let bound = f.context.${f.kind} or null; record = if builtins.isAttrs bound then bound else { };
      in {
        key = scopeKey f;
        inherit (f) kind name;
        system = f.context.system or null;
        parent = scopeAbove f;
        position = f.key;
        created = true;
        frame = f;
        record = { inherit (f) name; } // record // { includes = record.includes or [ ] ++ f.includes; };
      }) selected.frames);
    # What an entity lists of a kind it is the parent of, under the kind's plural as a host lists its `users`: an aspect that
    # asks for one is given each. No policy created these, so nothing is included there
    listing = builtins.filter (k: kinds.${k}.parent != null) createdKinds;
    withListed = ns: if listing == [ ] then ns else lib.concatMap (n:
      [ n ] ++ listedIn (map (c: { inherit (c) kind name; }) (n.frame.children or [ ])) n
    ) ns;
    listedIn = standing: node: lib.concatMap (kind:
      lib.concatMap (child:
        let
          listed = {
            key = "${node.key}/${entities.keyOf { inherit kind; inherit (node) system; path = [ child.name ]; }}";
            inherit kind;
            inherit (child) name;
            inherit (node) system;
            parent = node.key;
            created = true;
            listed = true;
            record = child;
          };
        in
        lib.optionals (builtins.isAttrs child && child ? name && !(builtins.elem { inherit kind; inherit (child) name; } standing)) (
          [ listed ] ++ listedIn [ ] listed
        )
      ) (let of = node.record."${kind}s" or { }; in if builtins.isAttrs of then builtins.attrValues of else [ ])
    ) (builtins.filter (k: kinds.${k}.parent == node.kind) listing);
    # Den gives an aspect that asks for two kinds, neither the other's parent, every pair of them. Gen has no such product, and
    # leaves the aspect out: it is refused where there is a pair to give
    kindsAbove = kind: let p = kinds.${kind}.parent or null; in if p == null then [ ] else [ p ] ++ kindsAbove p;
    askedTogether =
      let
        apart = a: b: a != b && !(builtins.elem a (kindsAbove b)) && !(builtins.elem b (kindsAbove a));
        pairOf = fn:
          let asked = builtins.filter (k: builtins.elem k entityKinds && kindsAbove k != [ ]) (builtins.attrNames (lib.filterAttrs (_: o: !o) (lib.functionArgs fn)));
          in lib.concatMap (a: map (b: { pair = [ a b ]; inherit asked; }) (builtins.filter (b: a < b && apart a b) asked)) asked;
      in
      if listing == [ ] then { } else
        lib.filterAttrs (_: ps: ps != [ ]) (lib.concatMapAttrs (_: builtins.mapAttrs (_: reg: if reg ? fn then pairOf reg.fn else [ ])) fleet.lambdas);
    productAt = key:
      let
        below = lib.groupBy (k: allNodes.${k}.kind) (builtins.filter (k: k != key) contained.${key});
        # one step at a time: a kind is given where the entity is its parent, or its parent is asked for as well
        given = p: builtins.all (k: below ? ${k} && (kinds.${k}.parent == nodes.${key}.kind || builtins.elem kinds.${k}.parent p.asked)) p.pair;
        bodies = v: if v ? fragments then map (p: p.guard.body.id or "") (builtins.filter (p: p.kind == "record") v.fragments) else [ (v.body.id or "") ];
        found = lib.concatMap (id:
          let v = facts.nodeData.${id}; in
          if gen.aspects.isGuardLeaf v then map (p: { inherit id; inherit (p) pair; }) (lib.concatMap (b: builtins.filter given (askedTogether.${b} or [ ])) (bodies v)) else [ ]
        ) reach.${key}.all;
        f = builtins.head found;
      in
      if askedTogether == { } || !(reach ? ${key}) || found == [ ] then null
      else "den: ${label key} reaches an aspect that asks for `${builtins.concatStringsSep "` and `" f.pair}` (${excluded.aspectOf f.id}), neither the other's parent: every pair of them is not supported yet; ask for one and read the other from its parent";
    # What the policies that place an entity at `f` say of it beside the registry (core/handed.nix), and what is included for it there.
    changedAt = f: n:
      let
        inherit (registry) hosts homes;
        known = { host = hosts.${n.system}.${n.name} or { }; home = homes.${n.system}.${n.name} or { }; user = hosts.${n.system}.${f.context.host.name or ""}.users.${n.name} or { }; }.${n.kind};
      in import ./handed.nix { inherit lib; } known f.label (f.handed or [ ]);
    saidAt = f: n: let record = n.record // changedAt f n; in record // lib.optionalAttrs (f.includes != [ ]) { includes = record.includes or [ ] ++ f.includes; };
    # An entity where a policy placed it, in the graph that finds the places: its record as the policy handed it over, and, where that lists otherwise
    # than the registry's, what it lists. That is no aspect of this tree, which is read before any place is found: the place holds it.
    asPlaced = builtins.mapAttrs (key: n: let f = walkedStanding.${key} or null; changed = changedAt f n; in if f == null || f ? inline then n else n // rec {
      record = saidAt f n;
      # what a function that is applied to it reads otherwise than the registry has it
      told = changed // lib.optionalAttrs (changed ? settings) { settings = settingsAt n changed; };
      lists = lib.optional (f.includes != [ ] || changed ? includes || changed ? aspect) { includes = lib.optional (record.aspect or null != null) record.aspect ++ record.includes or [ ]; };
      cuts = lib.optionals (changed ? excludes) (aspectsOnly (lib.flatten changed.excludes));
    }) (if scoped || !walked then { } else lib.filterAttrs (_: isPlaced) nodes);
    # `denAsSaid`: the value is what a scope below was given, or what is asked before any place is found, and nothing is said to it
    told = value: if value ? denAsSaid then value else value // asPlaced.${value.denKey}.told or { }
      // lib.optionalAttrs (value.host or null ? denKey) { host = told value.host; };
    # in a view a host or a home stands below the scopes it was created in
    stands = n:
      if builtins.elem n.kind [ "host" "home" ] && regional n.key then
        let f = selected.hosts.${n.key}; in
        n // { parent = scopeAbove f; record = saidAt f n; }
      else n;
    regional = k: scoped && selected.hosts ? ${k};
    declaredId = key: gen.identity.hashIdentity "den-entity" [ "coordinate" ] (_: key);
    declaredNodes = lib.listToAttrs (map (n: lib.nameValuePair n.key n) entities.nodes);
    grant = owner: frame:
      let
        host = selected.hosts.${owner}.context.host;
        user = frame.context.user;
        coordinate = { kind = "user"; system = host.system; path = [ host.name user.name ]; };
        key = entities.keyOf coordinate;
        existing = declaredNodes.${key} or null;
        base = if existing != null then existing else {
          inherit key coordinate;
          kind = "user";
          parent = owner;
          inherit (host) system;
          inherit (user) name;
          record = user // { inherit host; userName = user.userName or user.name; classes = user.classes or [ "user" ]; };
        };
      in
      if existing != null && frame.sources.user != declaredId key then
        throw "den: two different records for user `${user.name}` on `${host.name}`; pass the declared one: host.users.${user.name}"
      else base // {
        inherit frame;
        position = if existing == null then frame.key else declaredId key;
        record = if existing == null then base.record // { includes = (base.record.includes or []) ++ frame.includes; } else saidAt frame base;
      };
    granted = if !scoped then [] else lib.concatMap (k:
      map (grant k) (builtins.filter (f: f.kind == "user") selected.hosts.${k}.children)
    ) (builtins.attrNames selected.hosts);
    supported = lib.genAttrs (map (n: n.key) granted) (_: true);
    # the entity a view answers for, with all it contains; null where the view is of all
    landing = if scoped then selected.landing or null else null;
    visible = n: landing == null || n.key == landing || n.parent != null && visible declaredNodes.${n.parent};
    positions = withListed (if !scoped then entities.nodes else
      scopeNodes ++ map stands (
        lib.concatMap (f: lib.optional (f ? inline) f.inline) (builtins.attrValues selected.hosts) ++ granted ++ builtins.filter (n: visible n && !(supported ? ${n.key})) entities.nodes
      ));
    present = n: n.kind != "user" || n ? frame || enabled n.parent "host-to-users"
      || (builtins.elem "homeManager" (n.record.classes or []) && enabled n.parent "host-to-hm-users");
    allUsers = !scoped && !(builtins.elem "host-to-users" rootCuts)
      && !(builtins.elem "host-to-users" (cutsAt "host"))
      && builtins.all (n: n.kind != "host" || n.parent == null && n.record.excludes or [] == []) positions;
    activeNodes = (if allUsers then positions else builtins.filter present positions) ++ partsNodes;
    # The stock output policies stand at a declared system, and publish what is declared for that system alone.
    unasked = lib.optionals (configuration ? declaredSystems) (
      builtins.filter (s: s != null && !(builtins.elem s declaredSystems)) (lib.unique (map (n: n.system) entities.nodes))
    );
    defaultOutput = key:
      let kind = nodes.${key}.kind; in
      (unasked == [ ] || !(builtins.elem nodes.${key}.system unasked)) &&
      !(builtins.elem "flake-to-systems" (cutsAt "flake")) &&
      !(builtins.elem (if kind == "host" then "system-to-os-outputs" else "system-to-hm-outputs") rootCuts && builtins.elem kind ["host" "home"]);

    # a home configures one user, which no registry declares: a node of its own, contained in the home, where the home stands
    homeUsers = map (n: {
      key = "home-${n.key}";
      kind = "user";
      parent = n.key;
      name = n.record.userName;
      record = n.record.user;
      ofHome = true;
    }) (builtins.filter (n: n.kind == "home") positions);
    nodes = lib.listToAttrs (map (n: lib.nameValuePair n.key n) (positions ++ partsNodes));
    allNodes = nodes // lib.listToAttrs (map (n: lib.nameValuePair n.key n) homeUsers);
    keys = map (n: n.key) activeNodes;
    realizeOf = key: kinds.${nodes.${key}.kind}.realize;
    # how each realized entity is built; every read of an instance's own fields goes through its kind's `realize`
    builds = lib.genAttrs (builtins.filter (k: realizeOf k != null) keys) (
      k: realizeOf k nodes.${k}.coordinate nodes.${k}.record
    );
    realizedKeys = builtins.filter (k: builds ? ${k}) keys;
    # What builds an entity, as a policy is handed it: it says whose it is. That stands in the value, so it is gone where the value is replaced;
    # what somebody merged into it is told by where its fields are written. Which fields there are the record says, and nothing else is asked.
    marked = key: record: builtins.mapAttrs (f: v:
      let
        written = x: builtins.mapAttrs (n: _: builtins.unsafeGetAttrPos n x) x;
        self = (if f == "pkgs" || builtins.isAttrs v then v else { __functor = _: v; }) // { __denOrigin = x: if written x == written self then key else null; };
      in self) (builtins.intersectAttrs { instantiate = null; pkgs = null; } record);
    ancestorsOf = key: if key == null then [ ] else [ key ] ++ ancestorsOf allNodes.${key}.parent;
    sourceIds = builtins.mapAttrs (key: n: n.position or (declaredId key)) nodes;
    sourceId = key: sourceIds.${key} or (declaredId key);

    # ---- aspects
    catalog = import ./batteries.nix {
      inherit lib gen;
      inherit (statedTree) aspects;
      read = readBack;
      classes = classesOf;
      attributes = attributesDeclared;
      args = batteryArgs;
      definitions = batteries;
    };
    kindAspect = kind: "den:kind:${kind}";
    policyNode = name: gen.aspects.pathKey [ "den:policy:${name}" ];
    # what a place holds that no aspect lists: what it was given itself, and what policies bring that stand above it (core/decide.nix)
    placeNode = part: "den:place:${part}";
    anchor = class: "den:anchor:${class}";
    denAspects = words: let prepared = preparedAt words 0; in {
      "den:default" = { };
    }
    // lib.mapAttrs' (kind: policies: lib.nameValuePair "den:root:${kind}" (prepared { value.includes = policies; }).value) rootPolicies
    // catalog.aspects
    # each declared policy, as an aspect: what it brings stands where it is listed, and an exclude names it
    // lib.optionalAttrs (!bare) (lib.mapAttrs' (n: p: lib.nameValuePair "den:policy:${n}" (elements.standing (builtins.head (elements.element p)))) policyValues
      // lib.genAttrs' [ "here" "above" "aside" ] (part: lib.nameValuePair (placeNode part) (elements.standing { payload.${part} = true; })))
    // lib.genAttrs' entityKinds (
      k: lib.nameValuePair (kindAspect k) (prepared {
        value.includes = builtins.filter (v: !((import ./policy-origin.nix).isGroup v)) kinds.${k}.includes;
      }).value
    )
    # an entity is realized also when nothing gives it content of its class
    // lib.genAttrs' (builtins.attrNames words.classes) (c: lib.nameValuePair (anchor c) { ${c}.imports = [ ]; });
    conditional = import ./conditional.nix { inherit lib; };
    who = import ./occurrence.nix { inherit lib gen; };
    callable = import ./callable.nix { inherit lib who; isContent = n: statedClasses ? ${n} || attributesDeclared ? ${n}; };
    reservation = import ./reserved-keys.nix { inherit lib; inherit (gen) merge; };
    # `den.reservedKeys`. What an aspect is made of cannot be reserved, as in Den. In a function's result nobody can read one, and it goes
    reservedNames = builtins.attrNames reserved;
    # how a tree is read where `classes` are the classes there are
    vocabulary = classes: rec {
      inherit classes;
      # Without a reservation what is written under `settings` stands for whoever reads it, outside the tree (`aside` in readBack): an aspect or data
      free = !(reserved ? settings || classes ? settings || attributesDeclared ? settings);
      # one that is also a class or an attribute stays what it is, and the tree holds nothing under it
      withheld = builtins.filter (n: classes ? ${n} || attributesDeclared ? ${n}) reservedNames;
      native = lib.genAttrs (entityKinds ++ [ "system" "class" "tags" wholeScope.scope "denLate" ]) (_: true) // cnf.moduleArgs;
      needsScope = wholeScope.wrap { known = native; classes = builtins.attrNames classes; };
      cnf = cnfOf classes withheld;
    };
    statedWords = vocabulary statedClasses;
    words = if declaredClasses == { } then statedWords else vocabulary classesOf;
    reserved = removeAttrs (lib.genAttrs reservedKeys (_: reservation.facet)) (builtins.attrNames structure);
    # the keys an aspect is made of, whoever declares them: Gen, its module engine, its loader, and the core
    structure = ownFacets // lib.genAttrs (gen.aspects.structuralKeys ++ M.engineOptionNames.submodule ++ M.engineOptionNames.freeformSubmodule ++ [ "provides" "_" "lambdas" toHost ]) (_: null);
    # as in Den, what begins with `__` is somebody's mark on an aspect and no key of it
    isStructuralKey = k: lib.hasPrefix "__" k || structure ? ${k} || reserved ? ${k};
    # whether a condition may ask for a name that not every scope has
    isKind = n: kinds ? ${n} || builtins.elem n scopeKinds || n == "system" || n == "self";
    elements = import ./policy-elements.nix {
      inherit isKind;
      inherit (who) settled;
      policyNode = payload: let n = payload.name; in
        if bare || payload.origin or null == null || !(policyValues ? ${n}) || (import ./policy-origin.nix).path policyValues.${n} != payload.origin then null else policyNode n;
      inherit gen lib;
      cnf = cnf0;
      inherit (import ./effects.nix) policy;
    };
    # what a host takes from its users: { users; } their own content, null for every user's; { provides; } their `provides`
    ownFacets = {
      "den:settings" = settings.facet;
      admits = {
        category = "facet";
        option = M.mkOption {
          type = M.types.submodule {
            options = {
              default = classOption "Receiver default" (M.types.nullOr (lib.types.enum [ "allow" "deny" ])) null;
              allow = classOption "Allowed origins" (M.types.listOf M.types.raw) [];
              deny = classOption "Denied origins" (M.types.listOf M.types.raw) [];
            };
          };
          default = {};
        };
      };
      # who may exclude the policies this entity registers. An exclude of a policy by anyone else is refused by name today,
      # whatever this says (core/excludes.nix)
      policyEnforcement = {
        category = "facet";
        option = M.mkOption {
          type = M.types.nullOr (lib.types.enum [ "strict" "per-policy" "lenient" ]);
          default = null;
        };
      };
      # the classes it declares for itself
      classes = {
        category = "facet";
        option = M.mkOption {
          type = M.types.attrsOf M.types.raw;
          default = { };
        };
      };
      policies = {
        category = "facet";
        option = removeAttrs (import ./policy-api.nix { inherit lib; }).registry [ "apply" ];
      };
      # classes of this entity delivered as another class of its own: { fromClass; intoClass; intoPath; }
      "den:forwards" = {
        category = "facet";
        option = M.mkOption {
          type = M.types.listOf M.types.raw;
          default = [ ];
        };
      };
      "den:accepts" = {
        category = "facet";
        option = M.mkOption {
          type = M.types.listOf M.types.raw;
          default = [ ];
        };
      };
      "den:cuts" = {
        category = "facet";
        option = M.mkOption { type = M.types.listOf M.types.raw; default = [ ]; };
      };
      excludes = {
        category = "facet";
        option = M.mkOption {
          type = M.types.listOf M.types.raw;
          default = [ ];
          apply = builtins.filter (ref: !(builtins.isList ref && ref == [ ]));
          description = "aspects taken out of everything below the entity this aspect configures";
        };
      };
    };
    cnf0 = words.cnf;
    cnfOf = classes: withheld: {
      elementSemantics.policy = { };
      nodeKinds = coordinates;
      keySemantics =
        builtins.mapAttrs (_: _: {
          category = "class";
        }) classes
        // lib.genAttrs attributeNames (_: {
          category = "channel";
          option = M.mkOption attributeValues.carrier;
        })
        // builtins.removeAttrs reserved withheld
        // ownFacets;
      moduleArgs = lib.genAttrs (
        [
          "config"
          "lib"
          "modulesPath"
          "options"
          "pkgs"
        ]
        ++ parentArgsOf classes
        ++ moduleArgs
        ++ lib.concatLists (builtins.attrValues policyBindsDecl)
        ++ attributeNames
      ) (_: true);
      aspectModules = [ (gen.rules.lambdasMount "lambdas") ];
    };
    # What an exclude names that is a node of the tree, by key: an aspect and what is nested in it, or a declared policy. Nothing for what a
    # reading looks for itself, a battery call or an aspect of another flake, and for what has no name (core/decide.nix).
    cutsIn = ref:
      let key = if !(builtins.isAttrs ref) || ref ? key && ref ? id_hash && !(ref ? meta.denOf) && !(ofTree ref) then null else if ref.__isPolicy or false then elements.nodeOf ref else who.declared (who.named ref); in
      if key == null || !(declaredFacts.nodeIdOf ? ${key}) then [ ] else [ key ] ++ nestedIn.${key} or [ ];
    # Whether nothing that is in `v` can be a policy or an exclude: content, and aspects of the tree that lead to no function and no policy.
    # What is in them is not looked at.
    isClosed = v: if builtins.isList v then builtins.all isClosed v else
      builtins.isAttrs v && !(lib.isFunction v || gen.aspects.isGuardLeaf v || v ? _type || v ? __includeElement || v.__isPolicy or false || v ? meta.guard || v.excludes or [ ] != [ ])
      && (if v ? key then ofTree v && builtins.unsafeGetAttrPos "includes" v == null && closedNodes.${declaredFacts.nodeIdOf.${v.key}} else isClosed (v.includes or [ ]));
    closedNodes = let
        sites = declaredFacts.includeSitesOf;
        static = builtins.all (s: s.kind == "local" || s.kind == "content" && static s.sites);
        targets = builtins.concatMap (s: if s.kind == "local" then [ s.target ] else targets s.sites);
        plain = builtins.mapAttrs (id: v: !(gen.aspects.isGuardLeaf v) && v.excludes or [ ] == [ ] && static sites.${id}) declaredFacts.nodeData;
        follow = gen.graph.reachableFrom { edges = id: if plain.${id} then targets sites.${id} else [ ]; };
      in builtins.mapAttrs (id: _: builtins.all (id: plain.${id}) ([ id ] ++ follow id)) declaredFacts.nodeData;
    # Whether an exclude takes only such aspects, so that who stands does not hang on it. What is written under `settings` is not in the tree, and
    # not opened for this.
    isInert = ref: let keys = cutsIn ref; in !(ref.__isPolicy or false) && keys != [ ] && builtins.all (k: closedNodes.${declaredFacts.nodeIdOf.${k}}
      && !(statedWords.free && builtins.any (a: builtins.isAttrs a && a ? settings) (writtenAt (lib.splitString "/" k)))) keys;
    # aspect key -> the keys of all that is nested in it
    nestedIn = builtins.mapAttrs (_: map (x: x.key)) (builtins.groupBy (x: x.above) (lib.concatMap (key:
      let path = lib.splitString "/" key; in map (n: { inherit key; above = builtins.concatStringsSep "/" (lib.take n path); }) (lib.range 1 (builtins.length path - 1))
    ) (builtins.filter (lib.hasInfix "/") (builtins.attrNames declaredFacts.nodeIdOf))));
    loadWith = cnf: gen.rules.defunctionalize {
      inherit cnf;
      declared = coordinates;
      key = "den";
      lambdasPath = [ "lambdas" ];
      aspectPaths = [ [ "aspects" ] ];
    };
    same = import ./same.nix { inherit (declaredFacts) nodeData; };
    effectRows = import ./effect-rows.nix {
      inherit discovery registryRecords kinds marked;
      usersAt = k: let h = nodes.${k}; in
        builtins.mapAttrs (name: user: user // {
          id_hash = declaredId (entities.keyOf {kind = "user"; inherit (h) system; path = [h.name name];});
        }) h.record.users;
      policyClass = prepareClass;
      readingAt = if attributeNames == [ ] then null else readingAt;
      inherit placedKey callsMeet scopeName;
      memberAt = key: whole.graph.hasAspect key;
      positiveAt = earlyMembership.positive;
      survivesAt = cutMembership.positive;
      inherit (excluded) callsAt goneFrom;
      # null where the place has more names than what is built of it
      listedAt = key: if byItself key then null else readingOf projection.contentGraph.${key} (rowOf key).instantiates (rowOf key).vertices;
      describe = g: item:
        let
          id = item.eid.id or item.eid; of = g.instantiates.${toString id} or null; e = item.entry;
          key = if of != null then excluded.aspectOf (excluded.declaredOf (builtins.head of)) else if builtins.isAttrs e && e ? key && e ? id_hash then e.key else null;
          origin = if same.qualified e != null then { path = same.qualified e; } else if key == null || !(declaredFacts.registry ? ${key}) || lib.hasPrefix "den:p" key then null else { inherit key; };
        in {
          inherit origin;
          unnamed = authored.isUnnamed (if origin ? key then facts.nodeIdOf.${origin.key} or null else null) (if origin ? path then { name = origin.path; } else e);
        };
      inherit same;
      acceptedAt = k: acceptedStill.${k} or [ ];
      acceptsOffer = still: k: nodes.${k}.kind == "user" && acceptsProvidesIn (if still then acceptedStill else accepted) (hostOf k) nodes.${k}.name;
      inherit admissionAt;
      checkOrigin = origin:
        let
          source = builtins.fromJSON origin;
          entries = declaredFacts.references.registry.entries;
          matches = builtins.filter (n:
            let ref = entries.${n}.policies.${source.name} or null;
            in ref != null && (import ./policy-origin.nix).path ref == origin
          ) (builtins.attrNames entries);
          locations = map (n: "${n}.policies.${source.name}") matches;
        in if source.scope or null == "aspect" && builtins.length matches > 1 then
          throw "den: ${builtins.concatStringsSep " and " locations} share a function site and a name. Give one of them another name."
        else origin;
      attributes = attributesDeclared;
      nodes = lib.genAttrs (builtins.filter (k: !(nodes.${k}.listed or false)) keys) (k: asPlaced.${k} or nodes.${k});
      # a policy registered at the flake or a system alone is no host's: at a user it gives what the user itself would
      rootOnly = lib.subtractLists (map (p: p.name) (builtins.filter (p: p.__isPolicy or false) (lib.flatten (kinds.host.includes or [ ])))) (map (p: p.name) (lib.concatLists (builtins.attrValues rootPolicies)));
      policyCuts = key: if !scoped then [ ] else builtins.filter (p: p.__isPolicy or false) (
        lib.concatMap (a: lib.optionals (isCreated a) (lib.flatten (kinds.${nodes.${a}.kind}.excludes ++ nodes.${a}.record.excludes or [ ]))) (ancestorsOf key)
      );
      nothingAbove = !scoped && systemsAbove == { } && !(walked && walkedStanding != { });
      systemOver = system: if system == null then null else systemsAbove.${system} or null;
      placeBefore = key: if sameTree then selected.settledPlace key else null;
      currentScope = k: if scoped then selected.hosts.${k} or (nodes.${k}.frame or null)
        else if walked then walkedStanding.${k} or null else null;
      inherit
        gen
        lib
        builds
        ancestorsOf
        sourceId
        entityKinds
        policiesDecl
        policyValues
        policyBindsDecl
        takenByHost
        classNames
        ;
      # every entity's policies are found before any entity is built, so one that must refuse does not stop the others here
      itemsAt = key:
        let
          own = itemsOf projection key key;
          local = lib.genAttrs (map (item: item.oid) own) (_: true);
          source = "provided-${key}";
          given = itemsOf projection source key;
          origins = lib.genAttrs (map (item: item.oid) given) (_: true);
          annotate = item: item // {
            provided = origins ? ${item.oid};
            foreign = !(local ? ${item.oid});
          };
        in if !(gives ? ${source}) then own else
          map annotate (own ++ builtins.filter (item: !(local ? ${item.oid})) given);
      inherit askAt;
      # whether the host still takes, of what a user gives him, the item with this id
      stillGiven = key: let source = "provided-${key}"; there = lib.genAttrs (map (i: i.oid) (itemsOf projected source key)) (_: true); in oid: there ? ${oid};
      # Keep discovery lazy. Only a module or binding that reaches a receiver checks its source.
      checkSource = key: receiver:
        let reason = excluded.refusalAt rowOf key projection.contentGraph.${key}.items;
        in if reason == null then true else throw "den: ${label key} acts on ${label receiver}, but the source refuses. ${reason}";
      cnf = cnf0;
      policyAt = removeAttrs policyAt [ "system" ];
    };
    discovery = import ./discover.nix {
      aspectAt = name: readBack.${name} or {};
      positiveAt = earlyMembership.positive;
      inherit gen lib kinds sourceId conditional isKind;
      isChannel = builtIn;
      inherit isClosed isInert;
      aspectIds = ref:
        map (k: facts.nodeIdOf.${k}) (cutsIn ref);
      isNode = f: isScope f || f.kind == "host";
      # A host that a policy placed is one place, and it is asked there as the entity: of its whole list, with the names given above it. A home gives
      # no users, and what it opens is the walk's to find.
      placeOf = f:
        let key = if scoped || f.above == [ ] || f.kind != "host" then null else bySource.${f.context.host.id_hash or ""} or null; in
        if key != null && walkedStanding.${key}.key or null == f.key then effects.startAt key else null;
      inherit (effectRows) doorAt;
      inherit same;
      # a policy is heard when what it waits for is there, and each of them may move the readings a few times; the rest is for those without a name
      rounds = 64 + 4 * builtins.length (builtins.attrNames policyValues);
      registered = rootEntities;
      systems = askedSystems;
      systemPolicies = systemPolicies ++ stockRoutes;
      inherit askAt;
    };
    rootEntities = builtins.filter (n: n.parent == null && nodes ? ${n.key} && defaultOutput n.key) entities.nodes;
    # what policies want to know of the aspects while they are decided: one relation for the fleet at each step (core/late.nix)
    askAt = import ./late.nix {
      inherit lib;
      # the entities, and the places policies are asked at before any entity
      names = keys ++ [ "flake" ] ++ map (n: "root/${n.key}") rootEntities ++ map (s: "system/${s}") askedSystems;
      asked = name: if nodes ? ${name} then effects.askedAt name else discovery.askedAt.${name} or null;
      unasked = lib.genAttrs [ "entity" "here" "above" "aside" ] (_: false) // lib.genAttrs [ "context" "cuts" "sources" ] (_: { }) // { late = nothingLate; };
      readingsOf = places:
        let
          isEntity = p: p.path == [ ] && nodes ? ${p.name};
          # read as an entity of the fleet: itself, or what stands there beside its own question
          ofFleet = p: isEntity p || p.q.entity;
          keyOf = p: if isEntity p then p.name else p.q.of or p.name;
          # what is read aside (the question's last step 0, core/late.nix) is read at the same place, and stands there under the same names
          placeOf = { name, path, ... }@p: if ofFleet p then (lateOf nodes.${keyOf p}).denLate else sourceId "late/${name}/${builtins.toJSON (if path != [ ] && lib.last path == 0 then lib.init path else path)}";
          membersOf = { q, ... }@p: lib.optionals q.entity (aspectsAt.${keyOf p} or [ ]) ++ lib.optional (q.here || !q.entity) (placeNode "here") ++ lib.optional q.above (placeNode "above") ++ lib.optional q.aside (placeNode "aside");
          # What a scope a policy opened was given is known by where it comes from: an entity of the fleet, or that scope itself.
          givenTo = { q, ... }@p: builtins.mapAttrs (n: _: if (supplied.suppliers.${q.sources.${n}} or { }) ? ${n} then q.sources.${n} else "${placeOf p}") (builtins.intersectAttrs (lib.genAttrs (lib.remove "denLate" coordinates) (_: null)) q.context);
          # A scope is read with its own values: what one asks of its host is answered early, or refused. Which entity it is stays said: an exclude
          # written on one holds for what is opened below it (core/excludes.nix).
          valueAt = p: n: id: let own = supplied.suppliers.${id}.${n} or null; v = p.q.context.${n}; in if own ? denKey then v // { inherit (own) denKey; denAsSaid = true; } // settledAs own.denKey else v;
          scopeAt = p: if ofFleet p then (let s = scopeOf (keyOf p); in if byItself (keyOf p) then s // { lookup = placedIn (keyOf p) // s.lookup or { }; } else s) else { sources.denLate = placeOf p; lookup = givenTo p; };
          relate = containment: places: related {
            suppliers = supplied.suppliers // lib.optionalAttrs (builtins.any ofFleet (builtins.attrValues places)) suppliedScopes // lib.concatMapAttrs (_: p: lib.zipAttrsWith (_: lib.mergeAttrsList) ([ { ${placeOf p}.denLate = p.q.late; } ]
              ++ lib.optionals (!(ofFleet p)) (lib.mapAttrsToList (n: id: { ${id}.${n} = valueAt p n id; }) (givenTo p)))) places;
            inherit containment;
            cuts = builtins.mapAttrs (_: p: p.q.cuts) places;
          } (builtins.mapAttrs (_: p: scopeAt p // { members = map (a: facts.nodeIdOf.${a}) (membersOf p); }) places);
          # The entities stand in one relation. Any other place has its own: a relation reads the names of all that its scopes hold, and has one value
          # for each, while what a scope asks of its host is answered early. The rows make one reading, so the tree is walked for all of them once. Gen
          # asks what an entity contains only of those a scope has as its own sources: of what is read beside an entity's question, and of no opened scope.
          treesOf = p: lib.mergeAttrsList (map (id: treeOf.${id} or { }) (builtins.attrValues (scopeAt p).sources));
          together = relate containment (lib.filterAttrs (_: isEntity) places);
          relationOf = builtins.mapAttrs (slot: p: if isEntity p then together else relate (treesOf p) { ${slot} = p; }) places;
          each = field: builtins.mapAttrs (slot: r: r.${field}.${slot}) relationOf;
        in
        builtins.mapAttrs (slot: g: readingOf g relationOf.${slot}.byNode.${slot}.instantiates relationOf.${slot}.byNode.${slot}.vertices) (gen.delivery.project {
          handledElements.policy = true;
          selectNodes = v: v.nodes;
          instances = lib.genAttrs [ "declined" "instantiates" "nestedAt" "reaches" "vertices" ] (field: throw "den: a reading has its `${field}` by place") // { inherit containment; } // lib.genAttrs [ "byNode" "cut" "innermost" ] each;
        } asking (fleet // { aspects = excluded.tree; nodes = builtins.mapAttrs (_: p: { aspects = membersOf p; }) places; })).membershipGraph;
    };
    # an entity, by where it comes from -> what stands with it under one root
    treeOf = lib.mapAttrs' (k: c: lib.nameValuePair c.identity (lib.getAttrs contained.${lib.last (ancestorsOf k)} containment)) containment;
    # the facts of the tree are built once, for every question
    related = gen.aspects.instancesFor asking excluded.tree;
    asking = cnf // { keySemantics = cnf.keySemantics // { "den:cuts" = { category = "cut"; }; }; };
    # one scope's graph as the places read it (core/decide.nix)
    readingOf = g: instantiates: vertices: rec {
      inherit (g) roots;
      inherit instantiates;
      itemAt = g.itemAt or (k: g.items.${k});
      aspectOf = item: builtins.head (instantiates.${item.eid.id or item.eid} or [ (item.eid.id or item.eid) ]);
      # the aspect of the tree that an exclude can name it by; a part of what a function gave has none
      nodeOf = item: let id = aspectOf item; in if facts.nodeData ? ${id} then id else null;
      rootOf = part: lib.findFirst (k: aspectOf (itemAt k) == facts.nodeIdOf.${placeNode part}) null roots;
      aboveIs = id: (instantiates.${id} or [ ]) == [ facts.nodeIdOf.${placeNode "above"} ];
      brought = { };
      givenTo = item: builtins.intersectAttrs kinds (vertices.${item.eid.id or item.eid}.formals or { });
    };
    # The systems' own scopes, where a policy other than Den's own could bind or exclude something there. A view has the graph's.
    systemsAbove =
      if scoped then selected.systems
      else if bare || !(flakeGives || builtins.any (v: !(builtIn v)) (kinds."flake-system".includes or [ ])) then { }
      else discovery.systemScopes;
    # whether a policy may create anything outside a host: the walk is not started otherwise
    walked = !bare && !((kinds.flake.includes or [ ]) == [ ] && askedSystems == [ ]);
    createdFrames = if !walked then [ ] else builtins.filter isScope (discovery.through (f: f.kind == "host"));
    # registry key of a host -> the scopes it stands in without a request to build it
    unplaced = if !walked then { } else lib.groupBy (f: bySource.${f.context.${f.kind}.id_hash}) (
      builtins.filter (f: isPlaced f && f.above != [ ] && bySource ? ${f.context.${f.kind}.id_hash or ""} && requestsAt f == [ ]) placedScopes
    );
    isPlaced = f: f.kind == "host" || f.kind == "home";
    placedScopes = discovery.through isPlaced;
    requestsAt = f:
      let host = f.context.${f.kind};
      in builtins.filter (d: d.ctor == "realize" && (
        if host ? id_hash then (d.target.id_hash or null) == host.id_hash
        else !(d.target ? id_hash) && d.target.name or null == host.name
          && d.target.system or null == host.system && d.target.class or null == host.class
      )) (lib.last f.above).fired;
    walkedHosts = if !walked then {} else
      let
        select = f:
          let
            host = f.context.${f.kind};
            coordinate = { kind = "host"; inherit (host) system; path = [ host.name ]; };
            key = entities.keyOf coordinate;
            requests = requestsAt f;
            terminal = builtins.head requests;
            names = builtins.sort builtins.lessThan (map (r: r.support.policy) requests);
            inline = {
              inherit key coordinate;
              inherit (host) name system;
              kind = "host";
              parent = null;
              position = f.key;
              record = host // {
                aspect = host.aspect or {};
                home-manager = host.home-manager or { enable = false; };
                inherit (terminal.target) intoAttr;
                instantiate = terminal.invoke;
              };
            };
          in
          if f.above == [] || requests == [] then []
          else if host ? id_hash then [ (lib.nameValuePair bySource.${host.id_hash} f) ]
          else if f.kind == "home" then []
          else if !(host ? users) then throw "den: inline host `${host.name}` requires users"
          else if declaredNodes ? ${key} then throw "den: two different records for host `${host.name}`; pass the registered host"
          else if builtins.length requests > 1 then throw "den: inline host `${host.name}` has multiple realization requests from ${builtins.concatStringsSep " and " names}"
          else [ (lib.nameValuePair key (f // { inherit inline; })) ];
        candidates = lib.concatMap select (builtins.filter isPlaced placedScopes);
        unique = key: entries:
          let
            first = (builtins.head entries).value;
            sources = builtins.concatStringsSep " and " (map (e: (lib.last e.value.above).label) entries);
          in if builtins.length entries == 1 then first
          else throw "den: two scopes deliver ${first.name}: host `${first.name}` has multiple realization requests from ${sources}";
      in builtins.mapAttrs unique (builtins.groupBy (e: e.name) candidates);
    # Explicit user grants and hosts reached from a parent use the same position table. A host that the walk reached is asked there, and not
    # a second time by itself, where nothing stands above it.
    hostPositions = (if scoped then { } else lib.filterAttrs (_: f: f != null) (lib.genAttrs (builtins.filter (k: nodes.${k}.kind == "host" && !(walkedHosts ? ${k})) keys) effects.frameAt)) // walkedHosts;
    # the same of one host, which is known without the others
    positionOf = key: walkedHosts.${key} or (if scoped then null else effects.frameAt key);
    inlineSpecs = lib.concatMap (f: lib.optional (f ? inline) {
      inherit (f.inline) key system;
      creator = (lib.last f.above).label;
      path = f.inline.record.intoAttr;
    }) (builtins.attrValues walkedHosts);
    # where a host stands in a view: the scope that has it built, else the one it was only created in, where that is one
    walkedStanding = lib.mapAttrs (_: builtins.head) (lib.filterAttrs (k: fs: !(walkedHosts ? ${k}) && builtins.length fs == 1) unplaced) // walkedHosts;
    # One whose users cannot be told is given none, and refuses in its own build: no other host waits for it but one that reads it (`broken`).
    standing = builtins.mapAttrs (_: f: let told = builtins.deepSeq (map (c: c.key) f.children) null; in if (builtins.tryEval told).success then f else f // { children = [ ]; broken = told; }) (walkedStanding // hostPositions);
    # The graph with all that the policies created and who stands there. Where they created nothing it is this graph.
    whole = if scoped || standing == { } && createdFrames == [ ] then { inherit positionsHere modulesAt configurationOf contentBy builtFor sheetsOf askedFrom; graph = { inherit hasAspect suppliedOf; }; }
      else view { inherit kinds attributeValues rooted builtOf declaredTree statedTree; systems = systemsAbove; hosts = standing; frames = createdFrames; inherit settledPlace listBefore excluded; };
    # Whether what was read in the graph before this one may be taken over: only where both read one tree. An exclude that a policy hands over is known to
    # this graph alone, and puts an aspect behind a condition for everybody who holds it (core/excludes.nix), so a place read before it lacks that aspect.
    sameTree = scoped && landing == null && excluded.conditions == selected.excluded.conditions;
    # An entity's place, for a graph that has it with the users it was given: there it is not read again. `listed`: what its list held, where a
    # function of the list waits for a user. Null where what a policy brings may ask for one it gave, or one could not say what it gives.
    settledPlace = key: let
        place = if asPlaced.${key}.lists or [ ] != [ ] then null else effects.answeredAt key;
        row = rowOf key;
        asksWhom = builtins.any (v: builtins.any (n: kinds.${n}.parent or null != null) (builtins.attrNames (v.formals or { }))) (builtins.attrValues row.vertices)
          || row.declined.reaches != [ ] || builtins.any (xs: xs != [ ]) (builtins.attrValues row.declined.nestedAt);
        isPlain = d: !(d.payload ? refusal) && isClosed (d.payload.includes or [ ]);
        given = effects.givesUser place;
        # a declared user whose record the policy that gives him changed: who was applied to him there read the registry's
        changed = builtins.any (f: let n = declaredNodes.${entities.keyOf { kind = "user"; inherit (nodes.${key}) system; path = [ nodes.${key}.name f.name ]; }} or null; in n != null && changedAt f n != { })
          (builtins.filter (f: f.kind == "user") place.children);
        # one that cannot be read is opened in its own build, and refuses there
        readable = if place != null && (builtins.tryEval (given && asksWhom && changed)).success then place else null;
      in if readable == null || given && asksWhom && changed || given && !(builtins.all isPlain (builtins.filter (d: d ? payload) place.fired)) then null
        else { inherit place; listed = if given && asksWhom then lib.genAttrs (effectRows.listedIn key) (_: null) else null; };
    effects = effectRows.result;
    policy = (import ./effects.nix).policy // {
      inherit (elements) mkPolicy when;
    };
    # what a configuration reads as `den.aspects`
    standingOf = reservation.standing;
    # what several definitions have by a name
    below =
      n: here: lib.concatMap (a: lib.optionals (builtins.isAttrs a && !(a ? _type)) (lib.optional (n == "provides" && a ? _ && !(a ? key || a ? meta.denChain)) a._ ++ lib.optional (a ? ${n}) a.${n})) here;
    writtenAt = lib.foldl' (here: n: standingOf (below n here)) writtenAspects;
    # the function an aspect was written as, for a copy that stands by itself; where several definitions make it, the aspect
    functionOf = v: let here = writtenAt v.meta.loc; in
      if builtins.length here == 1 && lib.isFunction (builtins.head here) then builtins.head here else gen.aspects.aspectKey v;
    readBack =
      let
        isFactory = v: builtins.isFunction v && builtins.functionArgs v == { };
        isAspect = v: builtins.isAttrs v && (gen.aspects.isGuardLeaf v || v ? key && v ? id_hash);
        writes = here: n: builtins.any (a: builtins.isAttrs a && a ? ${n}) here;
        # what the tree hands out tells no place
        unplaced = builtins.mapAttrs (_: x: x);
        # the reserved keys somebody wrote, and `settings` that is data, with what is written there. What a module function gives is in the
        # aspect alone
        kept = inside: place: here: v:
          let plain = here != [ ] && builtins.all builtins.isAttrs here || gen.aspects.isGuardLeaf v; in
          unplaced (lib.genAttrs (builtins.filter (n: writes here n || !plain && v.${n} or null != null) reservedNames
            ++ lib.optional (statedWords.free && !(v ? settings) && writes here "settings") "settings"
            # below such a `settings`, what the tree does not hold, and what it holds as the content of a class, which may be an option's name
            ++ lib.optionals (statedWords.free && builtins.elem "settings" (lib.drop 1 place)) (builtins.filter (n: !(v ? ${n} && !(statedClasses ? ${n}) || isStructuralKey n)) (lib.unique (lib.concatMap builtins.attrNames (builtins.filter builtins.isAttrs here)))))
            (n: if n == "settings" && statedWords.free then aside inside (place ++ [ n ]) (standingOf (below n here))
              else if plain then (if reserved ? ${n} then reservation.settled place else reservation.together) (standingOf (below n here)) else v.${n}));
        asideOf = inside: place: here: v: lib.optionalAttrs (statedWords.free && !(v ? settings) && writes here "settings") { settings = aside inside (place ++ [ "settings" ]) (standingOf (below "settings" here)); };
        # What stands under `settings` is no part of the tree, since what nobody reads there is not to be opened. Where somebody reads it, the names
        # tell an aspect from data, and an aspect says by itself what it is declared as (core/occurrence.nix); data reads back as it is written.
        says = n: statedClasses ? ${n} || attributesDeclared ? ${n} || n == "includes" || n == "provides" || n == "_";
        aside = inside: place: here:
          let
            names = lib.unique (lib.concatMap builtins.attrNames (builtins.filter builtins.isAttrs here));
            parts = lib.optionals (builtins.elem "options" names) [ "options" "config" "imports" ];
            at = "den.aspects.${builtins.concatStringsSep "." place}"; meta = reservation.together ([ { } ] ++ below "meta" here);
            named = let n = own.name or (toString (lib.last place)); in if builtins.isString n then n else throw "den: the `name` of `${at}` is ${if builtins.isAttrs n then "a set" else "a ${builtins.typeOf n}"}, and a name is a string";
            called = { name = named; meta = meta // { aspect-chain = if meta ? aspect-chain then throw "den: `${at}` defines `meta.aspect-chain`, which renders the declared path and is read by nobody; remove the definition" else inside; denOf = { of = "aspects:${gen.aspects.pathKey place}"; aside = true; }; }; };
            own = lib.genAttrs (lib.subtractLists [ "_" ] names) (n: let given = standingOf (below n here); in
              if builtins.elem n parts || given == [ ] then reservation.together ([ { } ] ++ given)
              else if statedClasses ? ${n} then reservation.classOf "${at}.${n}" given
              else if n != "provides" && (says n || isStructuralKey n || reserved ? ${n}) then reservation.together given
              else aside (if n == "provides" then inside else inside ++ [ named ]) (place ++ [ n ]) given);
          in
          if here == [ ] then { }
          else if builtins.length here == 1 && isFactory (builtins.head here) then callable.factory "aspects:${gen.aspects.pathKey place}" (builtins.head here)
          else if builtins.any (v: lib.isFunction v && !(v ? key || v ? _type)) here then
            # as in Den, a set beside a function is one more part of it
            let split = lib.partition lib.isFunction here; said = if split.wrong == [ ] then { } else aside inside place split.wrong; in
            unplaced (callable.call "aspects:${gen.aspects.pathKey place}" false split.right { } (called // said // { inherit (called) meta; includes = split.right ++ said.includes or [ ]; }))
          else if !(builtins.all (v: builtins.isAttrs v && !(v ? _type || v ? key || v ? __functor || v ? outPath)) here) then reservation.together here
          else if !(builtins.any says (lib.subtractLists parts names)) then own
          else unplaced (own.provides or { } // called // own // { inherit (called) name meta; } // lib.genAttrs [ "provides" "_" ] (_: provided here own));
        provided = here: own:
          lib.genAttrs (builtins.filter (n: !(lib.hasPrefix "__" n || n == "_")) (lib.unique (lib.concatMap (a: lib.optionals (builtins.isAttrs a) (builtins.attrNames a)) (standingOf (below "provides" here)))))
            (n: own.provides.${n})
          // { __functor = _: _: { includes = builtins.attrValues (lib.filterAttrs (n: x: !(isStructuralKey n || classesOf ? ${n}) && (isAspect x || builtins.isAttrs x && x ? meta.denOf)) own); }; };
        # `names`: the authored names above; `place`: the keys; `slot`: Gen's own `provides`, which is no name. An aspect's chain is read on the way down: facts of the whole tree would ask an
        # aspect that is still being declared
        at =
          slot: names: place: values: v:
          let
            here = standingOf values;
          in
          if gen.aspects.isGuardLeaf v then
            if builtins.length here == 1 && isFactory (builtins.head here) then callable.factory "aspects:${gen.aspects.pathKey place}" (builtins.head here)
            else if builtins.any lib.isFunction here then callable.call "aspects:${gen.aspects.pathKey place}" (builtins.length place == 1 && !(lib.hasPrefix "den:" (builtins.head place))) here (kept (names ++ [ v.name ]) place here v) v else v
          else if isAspect v then
            let
              inside = if slot then names else names ++ [ v.name ];
              own = builtins.mapAttrs (n: x: if !(reserved ? ${n}) && isAspect x then at (n == "provides") inside (place ++ [ n ]) (below n here) x
                # one of its functions that names an entity stands in the aspect's `includes` by now
                else if statedClasses ? ${n} && writes here n && !(builtins.any lib.isFunction (standingOf (below n here))) then reservation.classOf "den.aspects.${builtins.concatStringsSep "." place}.${n}" (standingOf (below n here))
                else x) v;
            in
            # an aspect's `provides` is also spelt `_`, and what it provides reads as its own where it has nothing by that name. Either holds
            # what was provided and, as in Den, a call that gives all the aspect has nested in it
            (if reservedNames == [ ] then lib.id else own: removeAttrs own reservedNames) (
              if isAspect (own.provides or null) && !(gen.aspects.isGuardLeaf own.provides) then
                lib.filterAttrs (_: isAspect) own.provides // own // lib.genAttrs [ "provides" "_" ] (_: provided here (own // asideOf inside place here v))
              else
                own // { _ = provided here (own // asideOf inside place here v); }
            )
            // kept inside place here v
            # the names above it, as their authors gave them. Gen writes the keys above its place; any other chain came with an
            # aspect assigned by value, and stands
            // lib.optionalAttrs (v ? meta.aspect-chain) {
              meta = v.meta // { aspect-chain = if v.meta.aspect-chain == lib.init place then names else v.meta.aspect-chain; };
            }
          else
            v;
        # as they were written: the module system hands them over last first
        top = standingOf (map (d: d.value) (lib.reverseList (aspects ++ catalog.definitions)));
      in
      # Den registers an empty aspect for every entity, so `den.aspects ? <name>` holds
      lib.genAttrs
        (map (n: n.name) (builtins.filter (n: n.record ? class || n.record ? classes) entities.nodes))
        (name: {
          inherit name;
          includes = [ ];
        })
      // builtins.mapAttrs (n: at false [ ] [ n ] (below n top)) statedTree.aspects;
    # A policy already has its graph context. Written classes receive theirs from the loader.
    prepareClass =
      context: meta: value:
      let
        several = builtins.isList (reservation.definitionsOf value);
        # a list in the list is left for the module system to refuse
        all = map (x: if builtins.isList x then x else prepareClass context meta x) (reservation.definitionsOf value);
        raw = guarded meta value;
        # Content reads an entity as the graph that applies it knows it when it is settled, whoever gave it. The tree is every graph's, so a value
        # that is an early one brings that with it. A closed function is handed what it names, as it is without this.
        settledIn = builtins.mapAttrs (n: v: if !(builtins.elem n scopeKinds && v ? denKey) then v else if v ? denSettled then v.denSettled null
          else if scoped && allNodes ? ${v.denKey} then suppliedOf.${v.denKey} else v);
        formals = lib.functionArgs raw;
        closed = let p = gen.prelude.patternOf raw; in p.kind == "set" && !p.ellipsis;
        fn = if !(lib.isFunction raw) || !(builtins.any (n: formals ? ${n}) scopeKinds) then raw
          else lib.setFunctionArgs (args: raw (settledIn (if closed then builtins.intersectAttrs formals args else args))) formals;
        # what a policy bound where the content stands is the content's, as an entity there is
        coordinates = lib.filterAttrs (n: _: builtins.elem n scopeKinds
          || context != null && n != "self" && context ? ${n} && !(cnf0.moduleArgs ? ${n})) formals;
        module = removeAttrs formals (builtins.attrNames coordinates);
        bind = scope:
          let bound = builtins.intersectAttrs coordinates scope;
          in lib.setFunctionArgs (args: fn (args // bound))
            (servedOf (removeAttrs formals (builtins.attrNames bound)));
      in
      # Several are each a definition of its own, so that one which names an entity is asked for it
      if several then (if context == null && builtins.any (f: lib.isFunction f && builtins.any (n: builtins.elem n scopeKinds) (builtins.attrNames (lib.functionArgs f))) all then lib.mkMerge all else { imports = all; })
      else if !lib.isFunction value || formals == {} then value
      else if context != null then bind context
      else if builtins.all (n: cnf0.moduleArgs ? ${n}) (builtins.attrNames module) then fn
      else if coordinates == {} then { imports = [ (bind {}) ]; }
      else lib.setFunctionArgs (scope: { imports = [ (bind scope) ]; }) coordinates;
    settledAs = key: lib.optionalAttrs (scoped && allNodes ? ${key}) { denSettled = _: suppliedOf.${key}; };
    # A class module that names entities beside the module system's arguments, where that system also supplies one of those
    # names (`_module.args`): the aspect's `meta.collisionPolicy`, else the entity's own, else the configuration's.
    # gen-rules applies the entities, so the check stands in the module it applies.
    guarded =
      meta: v:
      let
        formals = lib.functionArgs v;
        named = builtins.filter (n: builtins.elem n scopeKinds) (builtins.attrNames formals);
      in
      if !(lib.isFunction v) || named == [ ] || removeAttrs formals named == { } then
        v
      else
        {
          __functionArgs = formals // {
            options = false;
          };
          __functor =
            _:
            { options, ... }@args:
            let
              supplied = options._module.args.value or { };
              policyOf =
                n:
                if builtins.isAttrs meta && meta.collisionPolicy or null != null then
                  meta.collisionPolicy
                else if args.${n}.collisionPolicy or null != null then
                  args.${n}.collisionPolicy
                else
                  collisionPolicy;
              bound = builtins.filter (n: args ? ${n}) named;
              system = n: if policyOf n == "class-wins" && supplied ? ${n} then supplied.${n} else args.${n};
              found = lib.concatMap (
                n:
                lib.optional (supplied ? ${n}) (
                  {
                    class-wins = "den: class module arg '${n}' collision — class-wins, den value dropped";
                    den-wins = "den: class module arg '${n}' collision — den-wins, module-system value shadowed";
                  }
                  .${policyOf n}
                  or (throw "den: class module arg '${n}' collides with module-system arg — set collisionPolicy to resolve")
                )
              ) bound;
            in
            {
              imports = [ (v (args // lib.genAttrs bound system)) ];
            }
            // {
              # a target without `warnings` is told where it is evaluated, and given no definition
              config = if options ? warnings then { warnings = lib.mkIf (found != [ ]) found; }
                else { _module.check = lib.mkIf (lib.foldr lib.warn false found) true; };
            };
        };
    # raw definitions as they are loaded: a battery that is also a function stands in an includes list by its name
    prepared = preparedAt words 0;
    preparedAt = words: position: (preparing position).definition words false;
    # the same of the tree itself, where every name is an aspect's, that of a class or of a key an aspect has among them
    treeAt = words: position: (preparing position).definition words true;
    preparing =
      position:
      let
        # Of two descriptions or names of a nested aspect Den keeps the first definition in the module system's order, which
        # is the last import. Of an aspect at the root it refuses two, as the module system does. A name nobody meant
        # (`<anon>`) leaves the key's. The priority is above that of a value read from another aspect.
        firstOf = at: lib.mkOverride (90 + at.position * 1.0e-4);
        settled =
          at: v:
          if at.depth <= 1 || !(builtins.isString v) then
            v
          else
            firstOf at (if v == "<anon>" && at ? called then at.called else v);
        # where an aspect's `name` is written, and, of one written in an includes list, the value itself (core/claims.nix).
        # The value is behind a function, so nothing merges or compares it on the way.
        stamped =
          at: v:
          let
            place = builtins.unsafeGetAttrPos "name" v;
            stamp = {
              __defPos =
                if v.name._type or null == "override" then
                  v.name // { content = placeText; }
                else
                  firstOf at placeText;
            }
            // lib.optionalAttrs (at.inline or false) { __defValue = firstOf at (_: v); };
            placeText = "${place.file}:${toString place.line}:${toString place.column}";
          in
          # a function's result may hold no function, and its names claim nothing (core/claims.nix)
          if at.applied or false || !(v ? name) || place == null || !(builtins.isString v.name || v.name._type or null == "override") then
            v
          else
            v
            // {
              meta = if v ? meta._type then lib.mkMerge [ v.meta stamp ] else v.meta or { } // stamp;
            };
        # what the tree holds is written nowhere, so a place says that somebody changed it
        editOf = v: who.written (classNames ++ lib.optionals (!(v ? __functor || lib.hasPrefix "den:" v.key)) [ "name" "includes" "excludes" ]) v;
        # a function with a name of its own
        isRenamed = v: who.declared (who.of v) != gen.aspects.aspectKey v;
        # a key that an aspect made a class still reads as an aspect, and the tree has none there
        contentKey = v: lib.findFirst (n: !(statedClasses ? ${n}) && declaredClasses ? ${n}) null (builtins.tail (lib.splitString "/" (gen.aspects.aspectKey v)));
        element =
          v:
          if builtins.isList v then
            map element v
          else if declaredClasses != { } && builtins.isAttrs v && v ? key && (gen.aspects.isGuardLeaf v || v ? id_hash) && contentKey v != null then
            throw "den: `den.aspects.${builtins.concatStringsSep "." (lib.splitString "/" (gen.aspects.aspectKey v))}` is no aspect: an aspect declares `${contentKey v}` as a class (`classes.${contentKey v}`), and this is content of it. Include the aspect that holds it"
          else if builtins.isAttrs v && v ? key && v ? id_hash && editOf v != null then
            let
              edit = editOf v;
              body = builtins.intersectAttrs (lib.genAttrs (classNames ++ [ "name" "includes" "excludes" ]) (_: null)) v;
            in body // {
              meta = {
                __defPos = "declaration:${v.key}";
                __defValue = _: body;
                denChain = (v.meta.aspect-chain or []) ++ [v.name];
                denOf = who.of v;
                __editAt = "${edit.file}:${toString edit.line}:${toString edit.column}";
              };
            }
          else if builtins.isAttrs v && !(v ? key) && v ? meta.denOf.id then who.settled v
          # one that is declared outside the tree, under `settings`, as a copy of one that stands in it
          else if builtins.isAttrs v && !(v ? key) && v ? meta.denOf.aside then
            let own = who.of v; change = if own.once then null else who.written (classNames ++ attributeNames ++ [ "includes" "excludes" ]) v; body = builtins.intersectAttrs (lib.genAttrs (classNames ++ attributeNames ++ [ "name" "includes" "excludes" ]) (_: null)) (callable.written v); in
            body // { meta = removeAttrs v.meta [ "aspect-chain" ] // { __defPos = "declaration:${v.meta.denOf.of}"; __defValue = _: body; denChain = v.meta.aspect-chain or [ ] ++ [ v.name ]; denOf = removeAttrs own [ "aside" ]; } // lib.optionalAttrs (change != null) { __editAt = "${change.file}:${toString change.line}:${toString change.column}"; }; }
          else if builtins.isAttrs v && v ? __functor && v ? key then
            v.key
          # a set of such ones is the place they stand at
          else if builtins.isAttrs v && !(v ? meta || v ? name || v ? _type || builtins.any (n: statedClasses ? ${n} || attributesDeclared ? ${n}) (builtins.attrNames v)) && who.named v != null then
            let o = who.named v; at = lib.splitString "/" o.of; in element (v // { name = lib.last at; meta = { aspect-chain = lib.init at; denOf = o // { aside = true; }; }; })
          # a set that says nothing itself and is called with nothing is what it gives (`_` of an aspect)
          else if builtins.isAttrs v && v ? __functor && !(v ? name || v ? includes || v ? __functionArgs) && lib.functionArgs v == { } then v.__functor v { }
          # a function that came in under `den.ful` stands in a part that bears its name
          else if v.meta.__denFul or false then { inherit (v) name meta; includes = [ v.__fn ]; }
          else if gen.aspects.isGuardLeaf v && isRenamed v then { inherit (v) name; meta.denOf = who.of v; includes = [ (functionOf v) ]; }
          # an aspect defined by several functions is named by its place: Gen takes the value at its own place alone
          else if gen.aspects.isGuardLeaf v && (v ? fragments || bare && v.meta.loc or [ ] != [ ] && builtins.head v.meta.loc != "den:unbound") then
            gen.aspects.aspectKey v
          else
            v;
        discharged = v: if builtins.isAttrs v && v._type or null == "if" then lib.optionals v.condition (discharged v.content) else [ v ];
        # What a policy brings is given by a function, which may hold none: a declared aspect is named there, and a copy that was changed, or
        # is another evaluation's, is what it holds.
        valueless = e: if builtins.isList e then map valueless e else if e ? meta.__defValue then e // { meta = removeAttrs e.meta [ "__defValue" ]; } else e;
        # A battery by which a host takes what its users write: that is settled before a policy brings anything, and who delivers it there says so
        # (`modulesAt`, core/effects.nix). Applied as any function it would bring a part of it.
        asksOfUsers = v: let key = if builtins.isAttrs v then toString v.key or "" else ""; asks = declaredFacts.nodeData.${declaredFacts.nodeIdOf.${key} or ""}."den:accepts" or [ ]; in
          if lib.hasPrefix "den:batteries:" key && asks != [ ] then { inherit (v) name; "den:accepts" = asks; meta.denOf = who.of v; } else null;
        lateElement = v:
          if builtins.isList v then map lateElement v
          else if asksOfUsers v != null then asksOfUsers v
          else if !(builtins.isAttrs v) then v
          else if gen.aspects.isGuardLeaf v then
            if same.applied (gen.aspects.aspectKey v) v true == true then gen.aspects.aspectKey v
            else if isRenamed v then element v
            else (lib.findFirst (table: table ? ${v.body.id or ""}) (throw "den: a policy includes a changed copy of `${gen.aspects.aspectKey v}`, an aspect written as a function; include the aspect, or declare the copy")
              (builtins.attrValues fleet.lambdas)).${v.body.id}.fn
          else if v ? key && v ? id_hash && editOf v == null then
            if same.aspect v == v.key then v.key
            else builtins.intersectAttrs (lib.genAttrs (classNames ++ attributeNames ++ [ "name" "includes" "excludes" ]) (_: null)) v // { meta = { __defPos = same.aspect v; denOf = who.of v; denChain = v.meta.aspect-chain or [ ] ++ [ v.name ]; }; }
          else valueless (element v);
        # what an aspect says of itself may stand in another definition of it
        metaAt = at: v: if at ? place then (lib.attrByPath at.place { } fleet.aspects).meta or null else v.meta or null;
        # `depth` is 0 for the attribute set of aspects itself, 1 for an aspect declared there
        aspectAt =
          at: v': let v = if v'.meta.__denFul or false && v' ? __functor then v'.__fn else callable.written v'; in
          let
            top = at.depth == 0;
            below = removeAttrs at [ "inline" "called" "tree" "place" ] // {
              depth = at.depth + 1;
            };
            # `_` and `provides` of one definition are two; below an aspect's own `provides` wins
            half = at // {
              depth = at.depth + 1;
              step = at.step / 2;
            };
          in
          if lib.isFunction v && !(top || gen.aspects.isGuardLeaf v) then
            # Gen decides such a function by who holds its names, and `class` is held by nobody
            if at.applied or false && lib.functionArgs v ? class && !(lib.functionArgs v).class then
              throw "den: a function in an aspect function's result asks for `class`, which no entity gives an aspect; write the content under its class"
            else if at.loose or false && at.applied or false then returning (at.words.needsScope v)
            else if bare then at.words.needsScope v
            # the chain of aspects a function stands in is a name nobody gives
            else if lib.functionArgs v ? aspect-chain then at.words.needsScope v
            else elements.reading (n: at.words.native ? ${n}) v
          else if !(builtins.isAttrs v) || lib.isFunction v || lib.isDerivation v || gen.aspects.isGuardLeaf v then
            v
          else if v._type or null == "if" || v._type or null == "override" then
            v // { content = aspectAt at v.content; }
          else if v._type or null == "merge" then
            let
              step = at.step / builtins.length v.contents;
            in
            v
            // {
              contents = lib.imap0 (
                i: aspectAt (at // { inherit step; position = at.position + i * step; })
              ) v.contents;
            }
          # a function that gives back an aspect brings it, as one that lists it does
          # and one that is declared as another that stands outside the tree
          else if at.applied or false && at.depth == 1 && v ? key && v ? id_hash || !(at.inline or false) && v ? meta.denOf.aside then aspectAt at { includes = [ v ]; }
          else if at.applied or false && ofTree v then
            { inherit (v) key id_hash; }
          else if v ? __includeElement || v ? _type || v ? key && v ? id_hash then
            v
          # of an aspect of `den.ful`, `_` is what reads back, and holds its `provides` again
          else if v ? _ && v ? meta.denChain then aspectAt at (removeAttrs v [ "_" ])
          else if v ? _ && !(top || at.words.classes ? _) then
            aspectAt at (removeAttrs v [ "_" ] // lib.optionalAttrs (!(v ? provides)) { provides = v._; })
            // lib.optionalAttrs (v ? provides) {
              provides = lib.mkMerge [
                (aspectAt (half // lib.optionalAttrs (at.depth > 1) { position = at.position + half.step; }) v._)
                (aspectAt half v.provides)
              ];
            }
          else
            let
              unread = (if at.applied or false then reservedNames else at.words.withheld) ++ lib.optional (!top && at.words.free) "settings";
              kept = if unread == [ ] then v else removeAttrs v unread;
              u = if v ? excludes && !top then kept // { excludes = underProperties callable.written v.excludes; } else kept;
            in
            carried at (cutting at u (builtins.mapAttrs (
              n: x:
              if at.tree or false then
                aspectAt (below // { called = n; place = [ n ]; } // lib.optionalAttrs (n == "den:unbound") { loose = true; }) x
              else if n == "includes" then
                underProperties (x: if !(builtins.isList x) then aspectAt (below // { called = n; }) x else
                lib.concatMap (i: lib.concatMap (i: map (aspectAt (below // { inline = true; })) (elements.placed (at.loose or false || bare)
                  (if at.late or false then lateElement i else if at.applied or false then valueless (element i) else element i))) (if at.applied or false then discharged i else [ i ])) x) x
              else if !top && (n == "description" || n == "name") then
                if n == "name" then settled at x else settled (removeAttrs at [ "called" ]) x
              else if reserved ? ${n} then x
              else if at.words.classes ? ${n} then
                # what a function gives is merged by nobody
                let given = prepareClass null (metaAt at v) x; in if at.applied or false && given._type or null == "merge" then { imports = given.contents; } else given
              else if n == "excludes" && at.late or false then x
              else if n == "excludes" && at.applied or false && at.depth > 1 && readAs n x != [ ] then
                # a part of the result is no declared aspect, and nothing finds an exclude on it (core/excludes.nix)
                throw "den: a part of an aspect function's result has `excludes`: a position inside the graph, and that is not supported yet; put it on the host, a kind or the root"
              else if n == "excludes" && at.applied or false then
                # a guard's output holds no function: of a battery call it needs the call alone
                underProperties (refs: if builtins.isList refs then map (r: if builtins.isAttrs r && r.__isPolicy or false then { inherit (r) __isPolicy name; } else if ofTree r then { inherit (r) key id_hash; } else named r) refs else refs) x
              else if attributesDeclared ? ${n} || n == "meta" || n == "classes" || n == "admits" || n == "policies" || n == "excludes" then
                x
              else
                # what an aspect provides, written again, without the call it reads with
                aspectAt (below // { called = n; } // lib.optionalAttrs (at ? place) { place = at.place ++ [ n ]; }) (if n == "provides" && builtins.isAttrs x then removeAttrs x [ "__functor" ] else x)
            ) (if top then u else stamped at u)));
        # Gen's door reads all that a function's result says, and what a call was given is not to be read for that: who the call is goes beside it
        carried = at: v: if !(at.applied or false) || at.loose or false || bare || !(v ? meta.denOf.once && v.meta.denOf ? id) then v
          else v // { meta = v.meta // { denOf = removeAttrs v.meta.denOf [ "id" "paths" ] // { beside = true; }; }; includes = v.includes or [ ] ++ [ (elements.carrying { "den:call" = { inherit (v.meta.denOf) id; paths = v.meta.denOf.paths or null; }; }) ]; };
        # What a function gives may exclude as an aspect does, below itself: by the names of the nodes, since it may hold no function. What is no
        # node stays as it is written: where a policy brought it a reading looks for it, elsewhere it is refused where it is read.
        named = ref: if builtins.isAttrs ref && (ref ? meta.denOf || ref.meta.__denFul or false || gen.aspects.isGuardLeaf ref && isRenamed ref || !(ref ? key || ref ? __isPolicy) && who.named ref != null) then lib.optionalAttrs (ref ? name) { inherit (ref) name; } // { meta.denOf = who.named ref; } else ref;
        cutting = at: written: v:
          let
            refs = lib.flatten written.excludes; others = builtins.filter (ref: cutsIn ref == [ ]) refs;
            reads = written ? excludes && (at.late or false || builtins.isList written.excludes && others == [ ]);
            # What has its node is carried as well, since a copy of it has none and a reading looks for it. What was written as a function is
            # carried by its name, for a result may hold none.
            carried = lib.optionals reads (map named (builtins.filter (ref: !(gen.aspects.isGuardLeaf ref && !(isRenamed ref)) && (at.late or false || cutsIn ref == [ ] || ref.__isPolicy or false)) refs));
            data = lib.optionalAttrs (at.late or false) (builtins.intersectAttrs (attributesDeclared // classesOf) written) // lib.optionalAttrs (carried != [ ]) { excludes = carried; };
          in
          if at.loose or false || bare then v
          else if !(at.applied or false) then v // lib.optionalAttrs (written ? excludes) { "den:cuts" = underProperties (refs: if builtins.isList refs then lib.concatMap cutsIn (lib.flatten refs) else [ ]) written.excludes; }
          else removeAttrs v (lib.optional (reads && (at.late or false || at.depth > 1)) "excludes" ++ builtins.attrNames (removeAttrs data [ "excludes" ]))
            // lib.optionalAttrs reads { "den:cuts" = lib.unique (lib.concatMap cutsIn refs); }
            // lib.optionalAttrs (data != { }) { includes = [ (elements.carrying data) ] ++ v.includes or [ ]; };
      in
      {
        inherit aspectAt element asksOfUsers;
        definition =
          words: tree: d:
          d
          // {
            value = aspectAt {
              inherit position tree words;
              ${if tree then null else "place"} = [ "den:default" ];
              depth = 0;
              step = 1.0;
            } d.value;
          };
      };
    # an aspect of the tree, where a function names it: the tree holds what it says, and a copy of it may hold itself
    ofTree = v: builtins.isAttrs v && v ? key && v ? id_hash && (declaredFacts.nodeData.${declaredFacts.nodeIdOf.${v.key} or ""}.id_hash or null) == v.id_hash;
    # a value, or the values the module system's properties hold
    underProperties = f: v:
      let t = v._type or null; in
      if t == "if" || t == "override" || t == "order" then v // { content = underProperties f v.content; }
      else if t == "merge" then v // { contents = map (underProperties f) v.contents; }
      else f v;
    # What an aspect function returns is prepared as an aspect written in place is, before the door lowers it. A list of
    # effects stays one: `lowerRegistrations` makes it a policy.
    # What a policy brings may exclude, as an aspect may: `late`.
    preparedIn = loose: late: v: if loose then preparedLoose v else if !late then preparedClosed v else preparedLate v;
    # what comes of it is marked: to look up who asked would read every aspect's functions
    preparedLate = v: let p = preparing 0; asks = p.asksOfUsers v; r = p.aspectAt { position = 0; depth = 1; step = 1.0; applied = true; late = true; inherit words; } (if asks != null then asks else v); in r // { meta = r.meta or { } // { __late = true; }; };
    preparedLoose = preparedAs true;
    preparedClosed = preparedAs false;
    preparedAs = loose: (preparing 0).aspectAt {
      position = 0;
      depth = 1;
      step = 1.0;
      applied = true;
      inherit loose words;
    };
    # What a function may return beside an aspect: a condition, which stands in it as in a list, and in content that is resolved by
    # itself, where no policy fires, a list of what it includes.
    asAspect = loose: r:
      if conditional.is r then { includes = [ r ]; }
      else if loose && builtins.isList r then {
        includes = lib.concatMap (d: if !(d ? __policyEffect) then [ d ] else lib.optional (d.__policyEffect == "include" && !(d ? __at)) d.value) r;
      }
      else if builtins.isAttrs r then callable.written r
      else r;
    # A function that a function in such content returned is not registered, and Gen judges its result before anyone prepares it. So it
    # is applied to the scope here, and hands on what is prepared. For a scope without a name it needs it is not.
    returning = v:
      let
        formals = lib.functionArgs v;
        needed = builtins.filter (n: !formals.${n}) (builtins.attrNames formals);
        prepare = r: if builtins.isAttrs r && !(lib.isFunction r) then preparedIn true false r else r;
      in
      if builtins.any (n: cnf0.moduleArgs ? ${n}) needed then v
      else { denScope, ... }:
        let held = denScope // { inherit denScope; }; in
        if builtins.all (n: held ? ${n}) needed then prepare (asAspect true (v (builtins.intersectAttrs formals held))) else { };
    # the registrations written in content that is resolved by itself, not in a declared aspect
    looseBodies = if !bare then { } else lib.genAttrs (lib.concatMap (v:
      lib.optionals (gen.aspects.isGuardLeaf v && builtins.elem "den:unbound" (v.meta.loc or [ ]))
        (if v ? fragments then map (f: f.guard.body.id) (builtins.filter (f: f.kind == "record") v.fragments) else [ (v.body.id or "") ])
    ) (builtins.attrValues declaredFacts.nodeData)) (_: true);
    # the functions of an aspect that is defined at several places: Gen merges what they return into one list, so each part
    # says which function it came from, and where it stood (authored.nix)
    # registration id -> the entities it requires
    severally =
      let
        ids = lib.genAttrs (lib.concatMap (
          v:
          lib.optionals (gen.aspects.isGuardLeaf v && v ? fragments) (
            map (f: f.guard.body.id) (builtins.filter (f: f.kind == "record") v.fragments)
          )
        ) (builtins.attrValues declaredFacts.nodeData)) (_: true);
      in
      if ids == { } then
        { }
      else
        lib.mapAttrs (_: reg: builtins.attrNames (lib.filterAttrs (n: optional: !optional && builtins.elem n scopeKinds) (lib.functionArgs reg.fn))) (
          lib.filterAttrs (id: reg: ids ? ${id} && reg ? fn) (lib.mergeAttrsList (builtins.attrValues fleet.lambdas))
        );
    located =
      id: r:
      if !(builtins.isAttrs r && builtins.isList (r.includes or null)) then
        r
      else
        r
        // {
          includes = lib.imap0 (
            index: p:
            if !(builtins.isAttrs p) || p ? key || p ? _type || p ? __functor || gen.aspects.isGuardLeaf p || p ? meta._type then
              p
            else
              p
              // {
                meta = p.meta or { } // {
                  __at = {
                    function = id;
                    inherit index;
                    name = if r.name or "<anon>" == "<anon>" then null else r.name;
                  };
                };
              }
          ) r.includes;
        };
    lambdas = elements.lowerRegistrations (
      builtins.mapAttrs (
        _:
        builtins.mapAttrs (
          _: reg:
          # a table of an aspect's own closures stands beside the records of a declaration site
          if !(reg ? fn) then
            reg
          else
            reg
            // {
              fn = lib.setFunctionArgs (
                args:
                let
                  loose = looseBodies ? ${reg.id or ""};
                  held = builtins.mapAttrs captured args;
                  given = reg.fn held;
                  # as in Den, a function of no name that a function gives is called as well
                  result = asAspect loose (if builtins.isFunction given && builtins.functionArgs given == { } then given held else given);
                  # by what it asks for: one that names nothing is handed all there is
                  prepare = preparedIn loose (lib.functionArgs reg.fn ? denLate);
                in
                if builtins.isList result then
                  result
                else if severally ? ${reg.id} then
                  located reg.id (prepare result)
                else
                  prepare result
              ) (lib.functionArgs reg.fn);
            }
        )
      ) fleet.lambdas
    );
    treeFrom = words: defs: (M.evalModuleTree { } ([
      { options.aspects = (gen.aspects.mkAspectSchema words.cnf).mkAspectOption { }; }
      { options.lambdas = gen.rules.lambdas; }
    ] ++ map (loadWith words.cnf) defs)).config;
    treeWith = words: treeFrom words ([ { _file = file; config.aspects = denAspects words; } ]
      # a key of its own for each definition: Gen names a function by it, and two definitions of one aspect may each be one
      ++ lib.imap0 (i: d: { _file = d.file; key = "den:default:${toString i}"; config.aspects."den:default" = d.value; }) (lib.imap0 (preparedAt words) default)
      ++ lib.imap0 (i: d: { _file = d.file; key = "den:${toString i}"; config.aspects = d.value; }) (lib.imap0 (treeAt words) (catalog.definitions ++ aspects)));
    # What the configuration declares is merged once, and every graph has it from the first; a second time where its aspects declare classes.
    statedTree = if scoped then selected.statedTree else treeWith statedWords;
    declaredTree = if scoped then selected.declaredTree else if declaredClasses == { } then statedTree else treeWith words;
    # A graph adds what its own entities list. Both have a table of what stands in the aspects, by the aspect.
    fleet =
      let own = treeFrom words [ { _file = file; config.aspects = (treeAt words 0 { value = entityAspects; }).value; } ]; in
      {
        aspects = declaredTree.aspects // own.aspects;
        lambdas = declaredTree.lambdas // own.lambdas // builtins.mapAttrs (at: table: declaredTree.lambdas.${at} // table) (builtins.intersectAttrs declaredTree.lambdas own.lambdas);
        nodes = builtins.mapAttrs (_: aspects: { inherit aspects; }) aspectsAt;
      };
    cnf = cnf0 // {
      ref =
        args:
        let
          r = checked args (applyAspect args);
        in
        r;
    };
    # An entity as a function is handed it. Where the place is read in this graph, what was applied there stays in the settled one, so it asks as it
    # would there, and reads the record that the policy handed over.
    captured = n: value:
      if !(builtins.isAttrs value && value ? denKey) then value
        else if !scoped then told value // { hasAspect = walkedStanding.${value.denKey}.context.${allNodes.${value.denKey}.kind or "host"}.hasAspect or (
          let settled = (if nodes ? ${value.denKey} then whole.graph.suppliedOf.${value.denKey} else value).hasAspect; in {
            # what is no aspect is refused before the settled graph is asked
            __functor = _: ref: if builtins.isAttrs ref then settled ref else value.hasAspect ref;
            inherit (settled) forClass forAnyClass aspects allAspects aspectsForClass;
          }); }
        else if !(isCreated value.denKey || regional value.denKey) then value else value // settledAs value.denKey // {
          hasAspect = selected.hosts.${value.denKey}.context.${allNodes.${value.denKey}.kind}.hasAspect or
            (throw "den: hasAspect on a captured ${n} in a created scope requires its pre-placement graph");
        };
    # what a policy is told of the place it is listed at is the door's own name for it, which says who it stands there for
    # A function inside a function's result comes to the door as `captured`: what it gives is prepared as what any function gives is.
    applyAspect = args: aspectDoor (args
      // lib.optionalAttrs (args.context ? denLate) { context = args.context // { denLate = args.context.denLate (placeOnly args.id); }; }
      // lib.optionalAttrs (args.captured or null != null) { captured = lib.setFunctionArgs (a:
        let r = asAspect bare (args.captured (if scoped then a else builtins.mapAttrs (_: v: if v ? denKey then told v else v) a)); in
        if builtins.isList r then { includes = [ (elements.listing r) ]; }
        else if !(builtins.isAttrs r) || r ? _type || r ? __functor || r ? meta._type then r
        else preparedIn bare (lib.functionArgs args.captured ? denLate) r // { meta = r.meta or { } // { __returned = true; }; }) (lib.functionArgs args.captured); });
    # The place of what a function gave for an entity, without who read it there: the host and the user who list one application list one thing.
    placeOnly = id: let of = v: if lib.hasPrefix "{" v then (builtins.fromJSON v).nested or { } else { }; n = of id; in
      if n ? sources.denLate && builtins.intersectAttrs kinds (of n.outer).sources or { } != { } then builtins.toJSON { nested = n // { sources = removeAttrs n.sources [ "denLate" ]; }; } else id;
    nothingLate = at: el: { includes = [ (el // { payload = el.payload // { inherit at; }; }) ]; };
    aspectDoor = gen.rules.mkApply {
      inherit lambdas;
      # a function of no named argument is given the entities of its scope, and not what else the scope holds
      cnf = cnf0 // { nodeKinds = lib.genAttrs coordinates (_: false) // lib.genAttrs scopeKinds (_: true); };
      declared = coordinates;
    };
    # the aspects as the configuration reads them; `facts` is of the aspects as the excludes leave them
    # what a part written in place provides stands in the tree as an aspect of its own (parts.nix)
    parts = if landing != null then reachedHere else import ./parts.nix {
      inherit lib gen factsOf;
      declared = builtins.attrNames cnf0.keySemantics;
      inherit (fleet) aspects;
      facts = writtenFacts;
    };
    writtenFacts = gen.aspects.projectionFacts cnf fleet.aspects;
    # In the view of one entity the lists of the aspects it does not reach are nobody's question (reached.nix).
    reachedHere = import ./reached.nix {
      inherit lib gen cnf;
      inherit (fleet) aspects;
      facts = writtenFacts;
      roots = lib.unique (lib.concatMap rootsOf keys);
      names = lib.unique (lib.concatMap addressed keys);
    };
    # a tree made from the aspects -> its facts
    factsOf = if landing != null then reachedHere.factsOf else gen.aspects.projectionFacts cnf;
    # A tree and its facts -> its facts, for reading what the graph holds: there what only a function's result includes is found too.
    found = lib.concatMap (n:
      let
        row = rowOf n;
        targets = lib.concatMap (s: if s.kind == "local" then [ s.target ] else if s.kind == "content" then targets s.sites else [ ]);
      in
      map excluded.aspectOf (builtins.concatLists (builtins.attrValues row.instantiates) ++ lib.concatMap targets (builtins.attrValues row.sites))
    ) (builtins.attrNames aspectsAt);
    # What policies include is known after they fired; they read the names without it.
    included = lib.concatMap (x: lib.optional (x.origin ? key) (facts.nodeIdOf.${x.origin.key} or "")) (builtins.concatLists effects.occurrences);
    factsFound = if landing == null then _: facts: facts else reachedHere.including found;
    declaredFacts = parts.facts;
    # whether an aspect says `excludes`, read from the finished tree: what an aspect says may depend on another aspect
    writesExcludes = builtins.any (
      a: !(gen.aspects.isGuardLeaf a) && (a.excludes or [ ] != [ ] || a ? meta.handleWith || a.meta.denConstraints or null != null)
    ) (builtins.attrValues declaredFacts.nodeData);
    inherit (excluded) facts;
    # what an instance says itself, as an aspect of its own: its `aspect` and its `includes`
    entityAspect = key: "den:entity:${key}";
    statesAspects = n: n.record.aspect or null != null || n.record.includes or [ ] != [ ];
    entityAspects = lib.listToAttrs (
      map (n: {
        name = entityAspect n.key;
        value.includes = lib.optional (n.record.aspect or null != null) n.record.aspect ++ n.record.includes or [ ];
      }) positions
    );
    # what an entity includes by being that entity, by the aspects' registry keys
    rootsOf =
      key:
      if nodes.${key}.listed or false then [ ] else
      let
        n = asPlaced.${key} or nodes.${key};
        wanted = if n.kind == partsKind || n.created or false then [ ] else lib.unique (denKinds.aspectNames n);
        present = builtins.filter (a: fleet.aspects ? ${a}) wanted;
        # `den.aspects.<host>.<user>` is the user's own on that host
        nested =
          if n.kind != "user" then
            [ ]
          else
            builtins.filter (k: writtenFacts.nodeIdOf ? ${k}) (
              map (
                a:
                gen.aspects.pathKey [
                  a
                  n.name
                ]
              ) (denKinds.aspectNames nodes.${n.parent})
            );
      in
      map (a: gen.aspects.pathKey [ a ]) (
        if bare then
          [ (anchor builds.${key}.class) ]
        else
          lib.optional (builds ? ${key}) (anchor builds.${key}.class)
          # Den gives `den.default` to hosts, users and homes
          ++ lib.optional (!(n.created or false)) "den:default"
          ++ [ (kindAspect n.kind) ]
          ++ lib.optionals (n.parent == null) (map (kind: "den:root:${kind}") (rootsAbove n))
          ++
            lib.warnIf (present == [ ] && wanted != [ ] && nested == [ ])
              "den.aspects.${builtins.concatStringsSep " / den.aspects." wanted} not defined — entity gets empty aspect"
              present
      )
      ++ nested
      ++ lib.optional (statesAspects n && n.lists or [ ] == [ ]) (gen.aspects.pathKey [ (entityAspect key) ]);

    # ---- what one entity provides to another: an aspect's `provides.<to>`, for every aspect its giver includes
    # The keys an aspect's `provides` answers to at an entity, as Den reads them: its own name, wherever it stands; at a user
    # and at a `user@host` home also `to-users`, `to-hosts`, the host's name and the user's, whichever of host and user
    # brought the aspect. What is provided is evaluated there, and may itself provide.
    toUser = key: [
      "to-users"
      nodes.${key}.record.name
    ];
    toHostOf = key: [
      "to-hosts"
      nodes.${hostOf key}.record.name
    ];
    addressed =
      key:
      let
        n = nodes.${key};
      in
      if n.kind == "user" then
        toUser key ++ toHostOf key
      else if n.kind == "home" then
        [ n.record.userName ]
        ++ lib.optionals (n.record.host != null) [
          "to-users"
          "to-hosts"
          n.record.host.name
        ]
      else
        [ ];
    # an aspect's own name is no address: what stands there is the aspect's, wherever it is included
    providedBy = names: id: providedAt (builtins.filter (n: n != ownName id) names) id;
    noPartProvides = parts.given == { };
    declaredAt =
      names: id:
      builtins.filter (a: facts.nodeIdOf ? ${a}) (
        map (
          to:
          gen.aspects.pathKey (
            gen.aspects.parsePath id
            ++ [
              "provides"
              to
            ]
          )
        ) names
      );
    providedAt =
      if noPartProvides then declaredAt else
      names: id:
      if givers ? ${id} then map (to: givers.${id}.${to}) (builtins.filter (to: givers.${id} ? ${to}) names) else declaredAt names id;
    # node -> what the part it stands for provides, once per configuration: an aspect that is no such part pays one look
    givers = lib.concatMapAttrs (id: _:
      let part = excluded.declaredOf id;
      in lib.optionalAttrs (parts.given ? ${part}) { ${id} = parts.given.${part}; }
    ) facts.nodeData;
    ownName =
      if noPartProvides then id: lib.last (gen.aspects.parsePath id)
      else id: if givers ? ${id} then facts.nodeData.${id}.name else lib.last (gen.aspects.parsePath id);
    # every aspect an entity includes or is provided, before any condition is decided, and what each of them provides it
    # each once, in their order: a list made longer one by one is copied every time
    distinct = xs: map (x: x.key) (builtins.genericClosure { startSet = map (key: { inherit key; }) xs; operator = _: [ ]; });
    reach = lib.genAttrs keys (
      key:
      let
        names = addressed key;
        given = id: providedAt [ (ownName id) ] id ++ providedBy names id;
        reached = gen.graph.reachableFrom {
          edges = id: excluded.includesAt key id ++ map (a: facts.nodeIdOf.${a}) (given id);
        };
        start = rootsOf key ++ lib.optionals (nodes.${key}.kind == "user") (givenAbove key names);
        from =
          aspects:
          let
            ids = map (a: facts.nodeIdOf.${a}) aspects;
          in
          distinct (ids ++ lib.concatMap reached ids);
        all = from start;
      in
      {
        inherit all;
        members = distinct (start ++ lib.concatMap given all);
      }
    );
    reachedBy = key: reach.${key}.all;
    # what everything a user stands in gives it
    givenAbove = user: names: lib.concatMap (a: givenBy a names) (builtins.tail (ancestorsOf user));
    givenBy = giver: names: lib.unique (lib.concatMap (providedBy names) (reachedBy giver));
    # What a host admits, by its kind and by its own aspect. Den's channels (accounts, home environments) are always admitted
    # unless denied by their policy; the two batteries below are asked for by their own record.
    # The admission-free path looks at declaration keys only. Property wrappers take the general path.
    anyAdmission = builtins.any (d:
      d.value ? _type || builtins.any (v: v ? admits || v ? _type || v ? imports) (builtins.attrValues d.value)
    ) (aspects ++ schema);
    admissionAt =
      key: if !anyAdmission then [ ] else [ (kinds.${nodes.${key}.kind}.admits or { }) ] ++ map (n: fleet.aspects.${n}.admits or { }) (denKinds.aspectNames nodes.${key});
    admitsBattery =
      host: name:
      let
        layers = admissionAt host;
        named = rule: builtins.any (l: builtins.any (v: v.key or null == catalog.entries.${name}.key) (l.${rule} or [ ])) layers;
      in
      if named "deny" then
        "denied"
      else if builtins.any (l: l.default or null == "deny") layers && !(named "allow") then
        "refused"
      else
        "admitted";
    deniesPolicy =
      host: name: builtins.any (l: builtins.elem name (excludedPolicies (l.deny or [ ]))) (admissionAt host);
    # what a host's batteries ask for from its users, and what of it the host admits
    hostsOfUsers = lib.unique (map hostOf (builtins.attrValues gives));
    askedIn = graph: host: lib.concatMap (i: i.entry."den:accepts" or [ ]) (builtins.attrValues graph.${host}.items);
    acceptedIn = graph: host:
      let all = askedIn graph host; in
      if !anyAdmission then all else builtins.filter (a: admitsBattery host (if a ? users then "user-aspects" else "mutual-provider") == "admitted") all;
    accepted = lib.genAttrs hostsOfUsers (acceptedIn unjoined.contentGraph);
    # The same without what a policy excludes there. Policies are decided with what a user gives his host, so they are asked with the first, and what is
    # delivered with this one.
    acceptedStill = lib.genAttrs hostsOfUsers (acceptedIn projected.contentGraph);
    # why a host that denies by default refuses what is brought to it; asked of the host alone, so others build
    admissionRefusal =
      host:
      let
        name = nodes.${host}.record.name;
        own = builtins.any (a: a ? users); all = askedIn unjoined.contentGraph host;
        unasked = lib.findFirst (
          k: hostOf k == host && givenBy k (toHostOf k) ++ givenBy host (toHostOf k) != [ ]
        ) null (builtins.attrValues gives);
        provided = builtins.head (givenBy unasked (toHostOf unasked) ++ givenBy host (toHostOf unasked));
        policy = builtins.concatStringsSep "/" (builtins.filter (s: s != "provides") (gen.aspects.parsePath provided));
      in
      if !(accepted ? ${host}) then
        null
      else if own all && admitsBattery host "user-aspects" == "refused" then
        "den: ${name} includes den.batteries.user-aspects but admits.default = \"deny\" and it is not in admits.allow; add it to admits.allow"
      else if
        builtins.any (a: a.provides or false) all
        && admitsBattery host "mutual-provider" == "refused"
        && !(own accepted.${host})
        && unasked != null
      then
        "den: delivery of `${policy}` from ${nodes.${unasked}.record.name} denied on ${name}: `admits.default = \"deny\"`; to admit it, add `den.batteries.mutual-provider` to `admits.allow`"
      else
        null;
    # accepting a user's own content accepts what its aspects provide too
    acceptsProvidesIn = accepted: host: name: builtins.any (a: a.provides or false) accepted.${host} || acceptsUserIn accepted host name;
    acceptsUserIn = accepted: host: name:
      !kinds.user.isolated && builtins.any (a: a ? users && (a.users == null || builtins.elem name a.users)) accepted.${host};
    # what a user gives its host is evaluated as that user and lands in the host's own class: a node beside the user's.
    # It holds what the host accepts: the user's own content for the host's class, and what the user's aspects provide
    gives = lib.listToAttrs (
      map (k: lib.nameValuePair "provided-${k}" k) (builtins.filter (k: builds ? ${hostOf k}) userNodes)
    );
    parentViews = lib.listToAttrs (map (k: lib.nameValuePair "parent-view:${k}" k) (builtins.attrValues gives));
    parentRoots = k:
      let h = hostOf k; in
      builtins.filter (a: facts.nodeIdOf ? ${a}) (map (name: gen.aspects.pathKey [name]) (denKinds.aspectNames nodes.${h}))
      ++ lib.optional (statesAspects nodes.${h}) (gen.aspects.pathKey [ (entityAspect h) ]);
    # What a host gives a user is evaluated as the user, and its content for the host's class returns to the host. The rest of
    # what is provided stays with the user, with what else the user has.
    aspectsAt =
      lib.genAttrs keys (key: reach.${key}.members)
      // builtins.mapAttrs (_: parentRoots) parentViews
      // builtins.mapAttrs (_: givenIn accepted) gives;
    givenIn = accepted: k: lib.unique (
      givenAbove k (toUser k)
      ++ lib.optionals (acceptsUserIn accepted (hostOf k) nodes.${k}.record.name) reach.${k}.members
      ++ lib.optionals (acceptsProvidesIn accepted (hostOf k) nodes.${k}.record.name) (givenAbove k (toHostOf k) ++ givenBy k (toHostOf k)));

    # ---- excludes on a host, a home, a kind or the root
    containment = builtins.mapAttrs (k: n: {
      inherit (n) parent;
      key = n.kind;
      identity = sourceId k;
      marked = false;
      # what the user of a host holds of the host's it holds through the host
      bindings = if n.parent == null then heldAt n else classOf n // lateOf n;
    }) (if allUsers then allNodes else lib.filterAttrs (_: n: n.ofHome or false || present n) allNodes);
    contained = import ./contained.nix {
      inherit (gen) graph;
      inherit containment;
    };
    # contained in no declared entity: a scope a policy created takes nothing from what stands in it
    isTop = k: nodes.${k}.parent == null || isCreated nodes.${k}.parent;
    isTopKind = kind: kinds.${kind}.parent == null || builtins.elem kinds.${kind}.parent createdKinds || builtins.elem kind createdKinds;
    says = where: lib.filter (w: w.excludes != [ ]) where;
    stated =
      map (
        k:
        {
          name = "the ${label k}'s excludes";
          excludes = let refs = aspectsOnly nodes.${k}.record.excludes; in
            if nodes.${k}.kind == "host" then aspectsOnly (builtins.filter (r: builtins.isAttrs r || builtins.isFunction r) (lib.flatten refs))
            else refs;
        }
        // {
          key = k;
          inherit (nodes.${k}) kind;
          below = !(isTop k);
        }
      ) (builtins.filter (k: nodes.${k}.record.excludes or [ ] != [ ]) keys)
      ++ says (
        map (
          kind:
          {
            name = "den.schema.${kind}.excludes";
            # the policies a created scope excludes are cut where they fire (`policyCuts`)
            excludes = builtins.filter (r: !(builtins.elem kind createdKinds && r.__isPolicy or false)) (aspectsOnly (lib.flatten kinds.${kind}.excludes));
          }
          // { kinds = [ kind ]; below = !(isTopKind kind); }
        ) entityKinds
        # the root: the flake every host and home belongs to
        ++
          map
            (kind: {
              name = "den.schema.${kind}.excludes";
              excludes = aspectsOnly (lib.flatten (kinds.${kind}.excludes or [ ]));
              kinds = builtins.filter isTopKind entityKinds;
            })
            [
              "flake"
              "flake-system"
            ]
      );
    # What an aspect function gives is a value no option has read: a key may stand under a condition or a priority, and of an aspect of
    # several definitions, a function among them, Gen hands a key with an option of its own on as one `mkMerge`. Whoever reads such a
    # key outside Gen's tree reads it by that option. (`excludes` is the one read here; attributes.nix has its own reader)
    readAs = key: v: if v._type or null == null then v else
      (M.evalModuleTree { } [ { options.value = cnf0.keySemantics.${key}.option; } { config.value = v; } ]).config.value;
    appliedResult = r: if r.excludes._type or null == null then r else r // { excludes = readAs "excludes" r.excludes; };
    # a host's or a home's own aspect that is a function: what it says there, read by applying it to that entity alone. Its
    # `excludes` stand on that entity, so they are known before the graph is built
    ownFunctions = lib.concatMap (
      key:
      map
        (a: {
          aspect = gen.aspects.pathKey [ a ];
          value = fleet.aspects.${a};
          owner = {
            inherit key;
            inherit (nodes.${key}) kind;
          };
        })
        (
          builtins.filter (a: gen.aspects.isGuardLeaf (fleet.aspects.${a} or null)) (
            lib.unique (denKinds.aspectNames nodes.${key})
          )
        )
    ) (builtins.filter isTop keys);
    ownResults = builtins.mapAttrs (
      _:
      map (f: {
        inherit (f) owner;
        result =
          let
            key = f.owner.key;
            home = lib.optionalAttrs (allNodes ? "home-${key}");
          in
          appliedResult ((gen.aspects.mkGuardVocab (cnf0 // { ref = applyAspect; })).applyGuardWith {
            # (what it excludes is known before any place is found, so it is asked of the registry's record)
            context = {
              ${f.owner.kind} = suppliedOf.${key} // { denAsSaid = true; };
            }
            // home { user = suppliedOf."home-${key}"; };
            sources = {
              ${f.owner.kind} = sourceId key;
            }
            // home { user = sourceId "home-${key}"; };
            scope = { };
          } f.value);
      })
    ) (builtins.groupBy (f: f.aspect) ownFunctions);
    # the registrations those functions are applied through
    ownRegistrations = lib.listToAttrs (
      lib.concatMap (
        f:
        map (g: lib.nameValuePair (g.body.id or "") true) (
          if f.value ? fragments then
            map (p: p.guard) (builtins.filter (p: p.kind == "record") f.value.fragments)
          else
            [ f.value ]
        )
      ) ownFunctions
    );
    excluded =
      if
        stated == [ ]
        && !writesExcludes
        && builtins.all (rs: builtins.all (o: o.result.excludes or [ ] == [ ]) rs) (
          builtins.attrValues ownResults
        )
      then
        {
          tree = parts.aspects;
          facts = declaredFacts;
          contentKey = key: key;
          heldAt = _: null;
          includesAt = _: id: declaredFacts.includesOf.${id} or [ ];
          isGone = _: _: false;
          refusalAt = _: _: _: null;
          callsAt = _: [ ];
          goneFrom = _: [ ];
          conditions = { aspects = { }; calls = { }; };
          guarded = _: p: p;
          aspectOf = id: id;
          cut = p: p;
          declaredOf = id: id;
        }
      else
        import ./excludes.nix {
          inherit
            lib
            gen
            cnf
            contained
            stated
            ownResults
            label
            classNames
            attributeNames
            ;
          inherit factsOf;
          entries = if landing != null then reachedHere.entries else declaredFacts.registry;
          cutsWith = import ./cuts.nix;
          entitiesOf = kind: builtins.filter (k: nodes.${k}.kind == kind) keys;
          entityAt = node: gives.${node} or (parentViews.${node} or node);
          tree = parts.aspects;
          facts = declaredFacts;
          tops = map (key: {
            inherit key;
            inherit (nodes.${key}) kind;
          }) (builtins.filter isTop keys);
          owners = builtins.groupBy (o: o.name) (
            lib.concatMap (
              key:
              map (a: {
                inherit key;
                inherit (nodes.${key}) kind;
                name = gen.aspects.pathKey [ a ];
                top = isTop key;
              }) (denKinds.aspectNames nodes.${key})
            ) keys
          );
        };
    # an aspect function's result, checked as it is applied: its `excludes` would otherwise be dropped in silence
    checked = checkedWith true;
    # who can be provided to, by every name a `provides` may use
    addresses = lib.genAttrs ([ "to-users" "to-hosts" ] ++ map (k: nodes.${k}.name) keys ++ map (n: n.name) homeUsers) (_: true);
    providesIn =
      v:
      builtins.isAttrs v
      && !(gen.aspects.isGuardLeaf v)
      && !(v ? key || v ? __includeElement || v ? _type)
      && (
        builtins.isAttrs (v.provides or null) && builtins.any (to: addresses ? ${to}) (builtins.attrNames v.provides)
        || builtins.isList (v.includes or null) && builtins.any providesIn v.includes
      );
    checkedWith =
      inGraph: args: r:
      let
        out = r.right.output or null;
        own = ownRegistrations ? ${args.id or ""};
        late = out ? meta.__late;
      in
      if out ? meta.handleWith then throw "den: meta.handleWith is no longer supported"
      # who belongs to an entity is settled before a function of the graph is applied
      else if inGraph && !own && !late && providesIn out then
        throw "den: an aspect function's result `provides` to other entities, and that is not supported yet; write the `provides` outside the function, and let what it provides be a function"
      else if out.excludes or null == null then
        r
      else if own || out ? "den:cuts" || readAs "excludes" out.excludes == [ ] then
        r
        // {
          right = r.right // {
            output = removeAttrs out [ "excludes" ];
          };
        }
      else
        throw "den: an aspect function's result has `excludes`: an exclude there stands on the function's own position, not on a host, and that is not supported yet; put it on the host, a kind or the root";

    # ---- what an aspect receives of an entity: its record, and the question whether an aspect is in its graph
    label = key: "${allNodes.${key}.kind} `${allNodes.${key}.name}`";
    membership = membershipOf true projected;
    earlyMembership = membershipOf false beforeEffects;
    cutMembership = membershipOf false ((cutsBy { aspectsAt = effects.excludedFirst; }).cut beforeEffects);
    membershipOf = settled: projected: import ./membership.nix {
      inherit (effects) occurrencesAt checkSettlement;
      inherit
        lib
        facts
        rowOf
        projected
        label
        ;
      # what a user provides to its host is the host's
      contained = builtins.mapAttrs (
        key: below: below ++ map (k: "provided-${k}") (builtins.filter (k: k != key) below)
          ++ lib.optionals settled (lib.concatMap (k:
            lib.optional (effects.spawnsAt k != [ ] && parentViews ? ${"parent-view:" + k}) "parent-view:${k}"
          ) below)
      ) contained;
      inherit (gen) prelude aspects graph;
          inherit who;
      inherit (declaredFacts) references;
      inherit (excluded) contentKey isGone declaredOf;
      authored = if settled && landing != null then authoredIn (reachedHere.including (found ++ included) parts.aspects declaredFacts) else authored;
      inherit (claims) sameAmong;
      inherit attributeNames;
      sourceName = s: sourceName.${s} or s;
      requiredBy = f: severally.${f};
      isWithin = n: kind: builtins.any (k: allNodes.${k}.kind == kind) (ancestorsOf (gives.${n} or (parentViews.${n} or n)));
      # what Den has at every entity: its kind, and an aspect of its name, which is empty where nobody declared one
      alwaysAt = builtins.mapAttrs (
        key: n: {
          kind = n.kind;
          name = if bare || n.record.aspect or null != null || !(n.record ? name) || lib.any (a: fleet.aspects ? ${a}) (denKinds.aspectNames n) then null else n.record.name;
        }
      ) nodes;
      classesOf = builtins.mapAttrs (
        k: n:
        if builds ? ${k} then
          [ builds.${k}.class ]
        else
          n.record.classes or (
            if n.record ? class then
              [ n.record.class ]
            else
              throw "den.schema.conf.hasAspect: entity has no `class` or `classes`"
          )
      ) nodes;
      # what lands in an entity's own evaluation: its content, and what is routed into its class from anywhere. What is
      # routed to a place inside it, such as a user's home, is that user's
      landings =
        node: class:
        lib.mapAttrsToList
          (n: from: {
            node = n;
            classes = map (f: f.class) from;
            data = n == node || gives ? ${n};
          })
          (
            builtins.groupBy (f: f.node) (
              [ { inherit node class; } ]
              ++ map (r: r.from) (
                builtins.filter (r: r.recipe.importsAt == [ ]) (routes.${class}.${node} or [ ])
              )
            )
          );
    };
    hasAspect = membership.received;
    # what Den calls the places a configuration writes aspects in beside `den.aspects`
    places = {
      "den:default" = { name = "default"; };
    }
    // lib.genAttrs' entityKinds (k: lib.nameValuePair (kindAspect k) { name = k; })
    # an entity's own includes follow its kind's
    // lib.genAttrs' positions (
      n:
      let record = n.record.aspect or null != null; in
      lib.nameValuePair (gen.aspects.pathKey [ (entityAspect n.key) ]) {
        name = n.kind;
        before = builtins.length kinds.${n.kind}.includes - (if record then 1 else 0);
        inherit record;
      }
    );
    # what each node of the aspect graph is called, as its author wrote it
    authored = authoredIn (factsFound parts.aspects declaredFacts);
    authoredIn = facts: import ./authored.nix {
      inherit lib facts;
      inherit (gen.aspects) isGuardLeaf;
      instantiates = lib.mergeAttrsList (map (n: (rowOf n).instantiates) (builtins.attrNames aspectsAt));
      inherit (excluded) declaredOf;
      inherit places;
      unbound = declaredFacts.nodeIdOf.${gen.aspects.pathKey [ "den:unbound" ]} or null;
    };
    # node -> its path from the root, and the entities an applied aspect is bound to; of what a function returned as well
    identityOf =
      authored.declared
      // lib.foldl' (acc: g: acc // authored.ofItems g.items) { } (builtins.attrValues projected.contentGraph);
    formalsOf = builtins.mapAttrs (id: _: builtins.mapAttrs (_: s: sourceName.${s} or s) (relation.vertices.${id}.formals or { })) identityOf;
    suppliedOf = builtins.mapAttrs (
      key: n:
      n.record
      // {
        denKey = key;
        # a home's user is configured by the home
        hasAspect = hasAspect (if n.ofHome or false then n.parent else key);
        inherit (hasAspect (if n.ofHome or false then n.parent else key)) aspects;
      }
      // lib.optionalAttrs (n.kind == "host" && settingsOf != null) { settings = settingsAt n n.record; }
      // lib.optionalAttrs (n.kind == "user") {
        host = if n.ofHome or false then homeHost n.parent else suppliedOf.${n.parent};
      }
    ) allNodes;
    settingsAt = n: record: settingsOf [ "den" "hosts" n.system n.name "settings" ] (
      lib.optional (record ? settings) {
        _file = "<den.hosts>";
        config = record.settings;
      }
    );
    settingsOf = settings.read (
      map (v: {
        at = v.meta.loc;
        settings = lib.toList (if v."den:settings" or null == null then [ ] else v."den:settings");
      }) (builtins.attrValues writtenFacts.registry)
    );
    # the registries as a configuration reads them: each instance with what the graph says of it. The graph is read only
    # through the fields that need it, so reading one instance evaluates no other
    registryRecords = import ./registry-record.nix {
      inherit lib gen;
      hosts = entities.registry.hosts or { };
    };
    # A registry question has one root: the view of that entity and what it contains. It asks nothing of the others, and
    # their policies do not fire for it; what an entity asks of another inside such a view is that one's own question.
    rooted = if scoped then selected.rooted else builtins.mapAttrs (owner: _:
      let
        alone = at: view {
          systems = systemsAbove;
          inherit kinds attributeValues rooted builtOf declaredTree statedTree;
          # what another lists may be asking here, so its place is not taken from the graph that holds the others
          settledPlace = _: null; listBefore = _: null;
          landing = owner;
          hosts = lib.optionalAttrs (at != null) { ${owner} = at; };
          frames = if at == null then [] else builtins.filter isScope at.above;
        };
        plain = alone null;
        # where the entity stands: a policy placed it, or gave it users itself
        at = walkedHosts.${owner} or (plain.graph.effects.frameAt owner);
      in if at == null then plain else alone at
    ) nodes;
    registry =
      let
        read =
          key: record:
          let
            owner = if nodes.${key}.kind == "user" then hostOf key else key;
            answer = builtins.addErrorContext "while asking the registry's ${nodes.${key}.kind} `${record.name}`. If this is an infinite recursion, its answer depends on itself: two entities ask each other, or what it reaches asks it. Ask it inside a class module instead."
              (if scoped then membership.registered key else rooted.${owner}.graph.registered key);
            # Origin lookup needs the record shape before placement is known.
            ask = builtins.mapAttrs (field: _: answer.${field}) (membership.registered key);
          in
          record
          // {
            resolved = resolveEntity nodes.${key}.kind (
              lib.genAttrs' (ancestorsOf key) (k: lib.nameValuePair nodes.${k}.kind (nodes.${k}.record // {id_hash = sourceId k;}))
            );
            id_hash = sourceId key;
            aspect = if record.aspect or null != null then record.aspect else readBack.${record.name} or { };
            hasAspect = ask;
            includes = record.includes or [];
            excludes = record.excludes or [];
            inherit (ask) aspects;
          }
          // marked key record
          // lib.optionalAttrs (nodeSettings key record) { inherit (suppliedOf.${key}) settings; };
        nodeSettings = key: record: lib.hasPrefix "host/" key && record ? settings;
        keyAt =
          kind: system: path:
          entities.keyOf { inherit kind system path; };
        hosts = lib.mapAttrs (
          system:
          lib.mapAttrs (
            name: record:
            let
              key = keyAt "host" system [ name ];
              declared = read key record;
              publicId = registryRecords.publicId name;
              landing = entity:
                let
                  # What lands is asked of the fleet as it is built, so a list that throws elsewhere stops it, as it stops the build
                  at = positionOf key;
                  classes = if at == null || at.above == [] then lib.optional (defaultOutput key) builds.${key}.class
                    else map (d: d.target.class) (requestsAt at);
                  selectedClasses = if builtins.length classes < 2 then classes else
                    builtins.filter (c: builtins.elem c (entity.classes or [ entity.class ])) classes;
                  count = builtins.length selectedClasses;
                  query = rooted.${key}.graph.hasAspect key;
                in if builds.${key}.intoAttr == [] || classes == [] then
                  throw "den: __hasLandedAspect: `${name}` is not an entity the flake instantiates, nor one below such an entity named in `within`"
                else if count != 1 then
                  throw "den: a record matches ${toString count} of the ${toString (builtins.length classes)} instantiated roots sharing its id_hash by system and class"
                else query // { __functor = _: query.forClass (builtins.head selectedClasses); };
              self = declared // {
                id_hash = publicId;
                hasAspect = declared.hasAspect // {
                  __denOrigin = { inherit publicId landing; position = sourceId key; };
                };
                users = lib.mapAttrs (
                  user: r:
                  read (keyAt "user" system [
                    name
                    user
                  ]) r
                  // {
                    host = self;
                  }
                ) record.users;
              };
            in
            self
          )
        ) (entities.registry.hosts or { });
        homes = lib.mapAttrs (
          system:
          lib.mapAttrs (
            name: record:
            let
              declared = if record.hostName == null then null else hosts.${system}.${record.hostName} or null;
            in
            let
              self = read (keyAt "home" system [ name ]) record;
            in
            self
            # a home's user is configured by the home
            // {
              user = record.user // {
                inherit (self) hasAspect aspects;
              };
            }
            # on a declared host, the host's own user where it lists one
            // lib.optionalAttrs (declared != null) {
              host = declared;
              user = declared.users.${record.userName} or (record.user // { inherit (self) hasAspect aspects; });
            }
          )
        ) entities.registry.homes;
        # a custom kind's own registry
        custom = lib.genAttrs' (builtins.filter (
          k: entities.parentOf.${k} == null && k != "host" && k != "home"
        ) entities.entityKinds) (
          kind:
          let
            reg = kinds.${kind}.registry;
            at = system: lib.mapAttrs (name: read (keyAt kind system [ name ]));
          in
          lib.nameValuePair reg (
            if kinds.${kind}.perSystem then
              lib.mapAttrs at (entities.registry.${reg} or { })
            else
              at null (entities.registry.${reg} or { })
          )
        );
      in
      entities.registry
      // custom
      // lib.optionalAttrs (entities.registry ? hosts) { inherit hosts; }
      // lib.optionalAttrs (entities.registry ? homes) { inherit homes; };
    # the host a home names: the declared one, or the stand-in
    homeHost =
      home:
      let
        inherit (nodes.${home}.record) host;
        key = entities.keyOf {
          kind = "host";
          inherit (nodes.${home}) system;
          path = [ host.name ];
        };
      in
      if host == null then host
      else if nodes ? ${key} then suppliedOf.${key}
      else if landing != null && rooted ? ${key} then rooted.${key}.graph.suppliedOf.${key}
      else host;

    # ---- the instance relation: every aspect applied where its arguments hold
    scopeOf =
      key:
      let
        home = "home-${key}";
        host = nodes.${key}.record.host;
        lookup = lib.optionalAttrs (!(byItself key)) (placedIn key)
          # a `user@host` home reads the host its name binds; that host does not contain it
          // lib.optionalAttrs (nodes.${key}.kind == "home" && host != null) { host = sourceId "${home}/host"; };
      in
      {
        sources = lib.genAttrs' (ancestorsOf (if allNodes ? ${home} then home else key)) (
          a: lib.nameValuePair allNodes.${a}.kind (sourceId a)
        ) // heldAt nodes.${key};
        members = map (a: facts.nodeIdOf.${a}) aspectsAt.${key};
      }
      // lib.optionalAttrs (lookup != { }) { inherit lookup; };
    # The scopes that a policy placed an entity in, by kind, where the graph does not hold them as entities: the walk's own.
    placedIn = key: if scoped || !walked then { } else
      let at = lib.findFirst (k: walkedStanding ? ${k}) null (ancestorsOf key); in
      if at == null then { } else lib.listToAttrs (map (f: lib.nameValuePair f.kind f.key) (lib.reverseList (builtins.filter isScope walkedStanding.${at}.above)));
    # Whether what is built of it is what it is by itself (`mainModuleOf`): then only its place, which finds its users, knows the scopes it stands in.
    byItself = key: let at = lib.last (ancestorsOf key); in !scoped && walked && !(walkedHosts ? ${at}) && walkedStanding ? ${at} && !(underParent walkedStanding.${at});
    suppliedScopes = if scoped then { } else lib.listToAttrs (map (f: lib.nameValuePair f.key { ${f.kind} = (if builtins.isAttrs f.context.${f.kind} then f.context.${f.kind} else { }) // {
      denKey = scopeKey f;
      hasAspect = throw "den: pending hasAspect at ${f.label} while what stands below it is decided; ${(import ./early-binding.nix).instead}";
    }; }) createdFrames);
    # What the entities of the graph hold is what is declared. What their policies bind is found after their aspects are read.
    unsettled.${wholeScope.scope} = sourceId "unsettled";
    heldIn = lib.genAttrs (builtins.filter (s: s != null) (lib.unique (map (n: n.system or null) (builtins.attrValues allNodes))))
      (system: unsettled // { system = sourceId "system/${system}"; });
    # An aspect function that asks for `class` gets the class its entity is built with, a user the first of its own. One entry for each
    # entity, so that its record is read only where a function asks. The user a home stands for has none beside the home's.
    hasClass = n: builtins.elem n.kind [ "host" "home" "user" ] && !(n.ofHome or false);
    classOf = n: lib.optionalAttrs (hasClass n) { class = sourceId "class/${n.key}"; };
    classAt = n: if n.kind == "user" then lib.findFirst (_: true) null (n.record.classes or [ ]) else n.record.class or null;
    heldAt = n: (if n.system or null == null then unsettled else heldIn.${n.system}) // classOf n // lateOf n;
    # a home that stands alone holds the user it is for, and both are one place
    lateOf = n: { denLate = sourceId "late/${lib.removePrefix "home-" n.key}"; };
    supplied.suppliers =
            lib.mapAttrs' (k: n: lib.nameValuePair (sourceId k) { ${n.kind} = suppliedOf.${k}; }) allNodes
            // lib.listToAttrs (
              map (n: lib.nameValuePair (sourceId "${n.key}/host") { host = homeHost n.parent; }) homeUsers
              ++ [ (lib.nameValuePair unsettled.${wholeScope.scope} { ${wholeScope.scope} = null; }) ]
              ++ lib.mapAttrsToList (system: held: lib.nameValuePair held.system { inherit system; }) heldIn
              ++ map (n: lib.nameValuePair (sourceId "class/${n.key}") { class = classAt n; }) (builtins.filter hasClass (builtins.attrValues allNodes))
              ++ map (n: lib.nameValuePair (lateOf n).denLate { denLate = nothingLate; }) (builtins.attrValues allNodes)
            );
    relation =
      related
        {
          suppliers = supplied.suppliers // suppliedScopes;
          inherit containment;
          cuts = { };
        }
        (
          lib.genAttrs keys scopeOf
          // builtins.mapAttrs (
            n: k: scopeOf k // { members = map (a: facts.nodeIdOf.${a}) aspectsAt.${n}; }
          ) (gives // parentViews)
        );

    # ---- delivery
    takenByHost =
      node: class:
      gives ? "provided-${node}"
      && acceptsUserIn acceptedStill (hostOf node) nodes.${node}.record.name
      && builtins.elem class (takenAt (hostOf node));
    # content of a class that no build at the node takes stays there, on a key nothing realizes
    sink = class: "den:undelivered:${class}";
    noChannelCuts = !writesExcludes && cutsAt "host" == [ ] && cutsAt "user" == [ ] && rootCuts == [ ]
      && builtins.all (n: n.record.excludes or [ ] == [ ]) activeNodes;
    channelOpen = key: name:
      enabled key name && (!writesExcludes || !(builtins.any (k: builtins.any (n:
        builtins.elem name (excludedPolicies (fleet.aspects.${n}.excludes or [ ]))
      ) (denKinds.aspectNames nodes.${k})) (ancestorsOf key)));
    hmActive = k: channelOpen (hostOf k) "host-to-hm-users" || channelOpen k "hm-user-detect";
    receivers = builtins.filter (
      k: nodes.${k}.kind == "user" && builtins.elem "homeManager" nodes.${k}.record.classes && (noChannelCuts || hmActive k)
    ) keys;
    # A member route has its own target. It must not also enter the host's root through provided content.
    environmentPlan = catalog.environments.plan {
      inherit nodes keys hostOf builds route forwardAt forwardModule at;
    };
    takenAt =
      key:
      if builds ? ${key} then
        [ builds.${key}.class ]
        ++ map (f: f.fromClass) forwardsAt.${key}
        ++ lib.optional (nodes.${key}.kind == "host") toHost
        ++ lib.optional (classesOf.${builds.${key}.class}.receivesOs or false && enabled key "os-to-host") "os"
      else if nodes.${key}.kind == "user" then
        [ toHost ] ++ lib.optional (hasAccount key) "user"
        ++ lib.optional (builtins.elem key receivers) "homeManager"
      else
        [ ];
    deliveryClasses =
      lib.genAttrs keys (k: lib.genAttrs (lib.subtractLists (takenAt k ++ environmentPlan.classesAt k) classNames) sink)
      // builtins.mapAttrs (
        _: k: lib.genAttrs (lib.subtractLists (takenAt (hostOf k)) classNames) sink
      ) gives
      // builtins.mapAttrs (_: _: lib.genAttrs classNames sink) parentViews;
    beforeEffects = admissionGuarded (claims.guarded (excluded.guarded rowOf projection));
    # entity -> the battery calls excluded there -> the graph without them, and without what the entity's own last reading does not reach
    # `given`: what is cut of what an entity gives its host or is given, which stands at a node of its own
    cutsBy = { calls ? _: [ ], readAt ? _: null, aspectsAt ? _: [ ], given ? calls, plain ? null, rootsAt ? _: null }: import ./cuts.nix {
      inherit lib gen readAt plain rootsAt;
      excluders = {};
      functionsOf = node: item:
        let id = item.eid.id or item.eid;
        in if !(builtins.isString id) then [ ] else map (d: excluded.aspectOf (excluded.declaredOf d)) ((rowOf node).instantiates.${id} or [ ]);
      coveredAt = k: lib.concatMap (n: (if gives ? ${k} then given else calls) n ++ aspectsAt n) (ancestorsOf (gives.${k} or (parentViews.${k} or k)));
    };
    projected = (cutsBy {
      plain = projection.contentGraph;
      calls = key: builtins.filter (t: !(t ? declared)) (effects.cutAt key);
      given = effects.cutAt;
      readAt = node: if nodes ? ${node} then effects.readAt node else null;
      # of what a user gives his host, what is accepted there still
      rootsAt = node: if !(gives ? ${node}) || accepted.${hostOf gives.${node}} == acceptedStill.${hostOf gives.${node}} then null
        else lib.genAttrs (map (a: facts.nodeIdOf.${a}) (givenIn acceptedStill gives.${node})) (_: true);
    }).cut beforeEffects;
    # a host that refuses what is brought to it refuses in its own evaluation; no other entity asks
    # A deferred aspect module can return an unregistered policy after the policy door has closed.
    residueAt = node:
      let
        source = gives.${node} or (parentViews.${node} or node);
        raw = lib.findFirst (x: x ? __isPolicy) null (
          lib.concatMap (i: i.entry.includes or [ ]) (itemsOf projection node source)
        );
      in
      if attributeNames == [ ] || raw == null then null
      else "den: pipe-arg-deferred include at ${scopeName source} left undeliverable content (policy `${raw.name or "<anonymous>"}`)";
    admissionGuarded =
      p:
      if !anyAdmission && attributeNames == [ ] && askedTogether == { } then p else
      p
      // {
        nodes = builtins.mapAttrs (
          node: entry:
          let
            reason = if anyAdmission then admissionRefusal node else null;
            product = productAt node;
            refusal = if reason != null then reason else if product != null then product else residueAt node;
          in
          entry // { classes = builtins.mapAttrs (_: map (m: if refusal == null then m else throw refusal)) entry.classes; }
        ) p.nodes;
      };
    # What stands at each entity and at the node beside each user, by class: what the aspects' graph projects there, and what
    # the policies bring there. Every reader of content reads this: the routes, the terminals, `resolve`, an output's modules.
    # `projected` alone decides what the policies are, so it cannot hold what they bring.
    delivered =
      let
        placeOf =
          node: c:
          if c.kept or false && deliveryClasses.${node}.${c.class} or c.class == c.class then sink c.class
          else deliveryClasses.${node}.${c.class} or c.class;
        joined =
          node: field: of: lists:
          lists // builtins.mapAttrs (dc: cs: lists.${dc} or [ ] ++ lib.concatMap (c: map of c.modules) cs) (builtins.groupBy (placeOf node) (effects.broughtAt node));
      in
      projected
      // {
        nodes = builtins.mapAttrs (
          node: entry:
          if effects.broughtAt node == [ ] then entry else entry // {
            classes = joined node "classes" lib.id entry.classes;
            elementIds = joined node "elementIds" (_: null) entry.elementIds;
          }
        ) projected.nodes;
        instanceIds = builtins.mapAttrs (node: joined node "instanceIds" (m: m.key or "den:refused")) projected.instanceIds;
      };
    claims = import ./claims.nix {
      inherit lib gen who;
      instanceAt = node: id: let row = rowOf node; of = row.instantiates.${id} or null; in if of == null then null else { of = builtins.head of; given = row.vertices.${id}.formals or { }; };
      facts = factsFound excluded.tree facts;
      inherit (excluded) isGone;
      itemsAt = node: itemsOf projection node (gives.${node} or (parentViews.${node} or node));
      scopeName = node: scopeName (gives.${node} or (parentViews.${node} or node));
    };
    projection = labelled (claims.once unjoined);
    # what stands at each place, before anything asks whether two of it are one: what a user gives his host hangs on this, and that question on what he gives
    unjoined = readOnce (excluded.cut (asGraph (
        gen.delivery.project {
          handledElements.policy = true;
          selectNodes = v: v.nodes;
          inherit deliveryClasses;
          instances = relation;
          order = "preorder";
        } asking (fleet // { aspects = excluded.tree; })
      )));
    # What the fleet delivers and what each entity reaches there is one full read. The view of one entity is a question, so it
    # reads that entity's own reach, in Gen's `membershipGraph` and in the same entity's row of the relation, and opens no other.
    asGraph = p: if landing == null then p else p // { contentGraph = p.membershipGraph; };
    # What an entity lists by itself is the same in the graph that found its users, unless a function there waits for one, or a scope above cuts it.
    listedBefore = key: if sameTree then selected.listBefore key else null;
    listBefore = key: let p = if nodes ? ${key} && standing ? ${key} then settledPlace key else null; in
      if p == null || p.listed != null || standing.${key}.cut or [ ] != [ ] || standing.${key}.doubt or [ ] != [ ] then null else { row = rowOf key; graph = unjoined.contentGraph.${key}; };
    readOnce = p: if !scoped then p else p // { contentGraph = builtins.mapAttrs (node: g: let b = listedBefore node; in if b == null then g else b.graph) p.contentGraph; };
    rowOf = node: let b = listedBefore node; in if b == null then relation.byNode.${node} else b.row;
    # each delivered module carries where it comes from: Den's spelling `<class>@<aspect>`, with the bound entities of an
    # applied aspect; and a module key where it is one node of the graph, so an evaluation it reaches twice has it once
    # what meets in one evaluation: by the entity that is built, with everything contained below it
    evaluationOf =
      node:
      let
        at = gives.${node} or (parentViews.${node} or node);
        # a scope that a policy opened stands in the entity it was opened at
        above = ancestorsOf (if allNodes ? ${at} then at else opened.${at}.row or null);
      in
      if above == [ ] then node else lib.findFirst (k: builds ? ${k}) (lib.last above) above;
    # Whether another call of that aspect stands in the same evaluation, listed or brought. Until then nobody asks what it was called with.
    callsMeet = node: of: callsIn.${evaluationOf node}.${of} or 0 > 1;
    callsIn = builtins.mapAttrs (_: nodes: builtins.mapAttrs (_: builtins.length) (builtins.groupBy lib.id (lib.concatMap (n: projection.called.${n} or [ ]
      ++ builtins.filter (of: of != null) (map (x: x.called) (effects.emittedAt n))) nodes))) (builtins.groupBy evaluationOf (lib.unique (builtins.attrNames (removeAttrs projection.nodes (builtins.attrNames parentViews)) ++ keys ++ builtins.attrNames opened)));
    labelled =
      p:
      let
        # of equal calls, each is known by what they share
        shared = builtins.mapAttrs (_: members: lib.mergeAttrsList (map (n: p.shared.${n}) members)) (builtins.groupBy evaluationOf (builtins.attrNames p.nodes));
        same = builtins.mapAttrs (
          _: members:
          lib.zipAttrsWith (class: ids: claims.sameAmong class (builtins.filter builtins.isString (lib.concatLists ids))) (
            map (n: p.nodes.${n}.elementIds) members
          )
        ) (builtins.groupBy evaluationOf (builtins.attrNames p.nodes));
      in
      p
      // {
        nodes = builtins.mapAttrs (
          node: entry:
          entry
          // {
            classes = builtins.mapAttrs (
              class: modules:
              let
                authored = lib.findFirst (c: deliveryClasses.${node}.${c} or c == class) class classNames;
              in
              lib.zipListsWith (labelModule node authored same.${evaluationOf node}.${class} shared.${evaluationOf node}) entry.elementIds.${class} modules
            ) entry.classes;
          }
        ) p.nodes;
      };
    sourceName =
      lib.mapAttrs' (k: n: lib.nameValuePair (sourceId k) n.name) allNodes
      // lib.listToAttrs (
        map (n: lib.nameValuePair (sourceId "${n.key}/host") nodes.${n.parent}.record.host.name) (
          builtins.filter (n: nodes.${n.parent}.record.host != null) homeUsers
        )
      );
    # Den applies a class module that reads no entity with the arguments it requires, so a defaulted one takes its default;
    # nixpkgs would look it up and refuse. A declared attribute always has a value here, and gets it. Den today does it for
    # the module as written, not for what it imports.
    servedOf = lib.filterAttrs (n: defaulted: !defaulted || attributesDeclared ? ${n});
    serveDefaults =
      d:
      d
      // {
        imports = map (
          m:
          if lib.isFunction m then
            lib.setFunctionArgs (a: m a) (servedOf (lib.functionArgs m))
          else
            m
        ) d.imports;
      };
    isLocated = d: builtins.isAttrs d && d ? _file && d ? imports;
    # `whole`: the reading of a definition that has no place of its own; `part`: of the parts of one that has
    relabel = whole: part: label: d: {
      _file = label;
      imports = if isLocated d then lib.imap1 part d.imports else [ (whole (unlocated d)) ];
    };
    unlocated =
      m:
      if lib.isFunction m then
        lib.setFunctionArgs (a: unlocated (m a)) (lib.functionArgs m)
      else if builtins.isAttrs m then
        removeAttrs m [ "_file" ]
      else
        m;
    # an unnamed aspect is named by the aspect it is written in
    beforeIncludes =
      p: lib.take (lib.lists.findFirstIndex (s: s == "includes") (builtins.length p) p) p;
    isFile = m: builtins.isPath m || builtins.isString m && lib.hasPrefix "/" m;
    # KEYS. A module's key is a string to the module system, whatever is written, so what Den makes and what an author writes are two
    # sets of strings, told apart here and nowhere else.
    #   what Den makes   begins with `den:` or `den/`, or is a count below a key, `<key>:anon-<n>`, as the module system itself counts
    #                    an import nobody keyed
    #   an author's      is itself, a path among them, unless it would be one of those: then it stands behind `den/author`
    # `den/<kind>` gives the length of each part before it, so that no two readings of one text are possible and nothing written
    # inside a part, nor a count behind the last, makes another key.
    madeKey = kind: node: text: "den/${kind}:${toString (builtins.stringLength node)}:${node}:${toString (builtins.stringLength text)}:${text}";
    authoredKey = written:
      let text = toString written; in
      if builtins.substring 0 4 text == "den:" || builtins.substring 0 4 text == "den/" || builtins.replaceStrings [ ":anon-" ] [ "" ] text != text
      then madeKey "author" "" text else text;
    # what one position brings under a declaration's name, kept apart from every other position's
    placedKey = madeKey "place";
    readBy = m: lib.intersectLists attributeNames (builtins.attrNames (lib.functionArgs m));
    labelModule =
      node: class: same: shared: element: module:
      let
        id = element.id or element;
        vertex = (rowOf node).vertices.${id} or null;
        aspect = if vertex == null then id else builtins.head (rowOf node).instantiates.${id};
        written = beforeIncludes (gen.aspects.parsePath (excluded.aspectOf aspect));
        source = gives.${node} or (parentViews.${node} or node);
        atAspect = at: if attributeNames == [ ] then (m: m) else readingAt { inherit node source; written.path = written; key = { inherit name; at = ":anon-1${at}"; }; };
        call = shared.${id} or null;
        isShared = call != null && callsMeet node call.of && call.name != null && (vertex == null && builtins.isString element || !(who.isApplied module));
        name = "den:${class}@${if isShared then call.name else same.${id} or id}";
        bound = lib.mapAttrsToList (k: s: "${k}=${sourceName.${s}}") vertex.formals;
        label = "${class}@${builtins.concatStringsSep "/" written}${
          lib.optionalString (
            vertex != null && vertex.formals != { }
          ) "/{${builtins.concatStringsSep "," bound}}"
        }";
      in
      if element == null then
        module
      else
        {
          # a class key's content is a deferred module, one located definition each; an applied body's is one located
          # definition, or the value itself. All become labelled definitions at one import depth
          imports =
            if
              builtins.isAttrs module
              && builtins.attrNames module == [ "imports" ]
              && builtins.all isLocated module.imports
            then
              lib.imap1 (i: relabel (atAspect ":anon-${toString i}") (j: atAspect ":anon-${toString i}:anon-${toString j}") label) (if vertex == null then map serveDefaults module.imports else module.imports)
            else
              # one definition of a call counts as the one it is where the tree holds it
              [ (relabel (atAspect (lib.optionalString (call != null) ":anon-1:anon-1")) (j: atAspect ":anon-${toString j}") label module) ];
        }
        // lib.optionalAttrs (builtins.isString element || call != null) {
          key =
            if attributeNames == [ ] then name
            # what a policy opened is a position of its own. An aspect that a host and its users list is there once, for the first of them
            else placedKey (if isCreated source then source else "") name;
        };
    # Whether what lands at `node` stands elsewhere, so that the arguments there are not its own: a user's at its host, a created
    # scope's at the entity it was opened for.
    # A view of its host that a user is given is evaluated as the user.
    foreign = { source, node, ... }: gives ? ${toString node} || isCreated source || source != node && !(parentViews ? ${toString node});
    # A module as it reads its attributes where it stands: `source`, the position; `node`, where it lands; `written`, its declaration.
    #
    # WHAT A MODULE SAYS IS ITS TEXT'S, WHAT IT BRINGS IS ITS POSITION'S. The module system has a module once for each key, and with it
    # whatever it imports, so one key for a declaration that stands at several positions keeps one of them and all it reads. Each
    # module is therefore taken apart when its own body is called, which the module system does for every one it meets:
    #   its own content   keyed by its text, so that it is there once whoever brings it; by text and position where it reads an
    #                     attribute, or is written inside a function that does, for then it may hold what that function was given
    #   what it imports   beside the content, under a key of text and position, each import taken apart in its turn
    # `key`: { name; at; }, the declaration and the count below it, as the module system counts an import (`<parent>:anon-<n>`). An
    # author's own key, or a file, takes its place from there down.
    # Null where nothing else can bring the same declaration: then it is left whole, down to the files it imports.
    readingAt = { source, node, written, key ? null }:
      let
        own = foreign { inherit source node; };
        position = if written == null then null else if written ? path then gen.aspects.pathKey written.path else written.key or null;
        keyOf = inReader: at: if inReader then madeKey "reads" source at else at;
        # `inReader`: written inside a function that reads an attribute
        bindIn = inReader: at: m:
          if lib.isFunction m then
            let
              formals = lib.functionArgs m;
              reads = readBy m;
            in
            lib.setFunctionArgs (args:
              let
                forClass = if isSystemScope source then _: rest: rest else attributeValues.atAspect source position (removeAttrs (if own then given else args) attributeNames);
                # a value may ask the module system for what its reader did not name
                given = args // (args.config._module.args or { });
                select = name: forClass name (if own then (attributeArgs source given).${name} else args.${name});
              in parted (inReader || reads != [ ]) at (m (if reads == [ ] then args else args // lib.genAttrs reads select))
            ) formals
          # a priority or a condition round a whole module is one round its configuration
          else if m._type or null == "if" || m._type or null == "override" then
            if at == null then m else { key = keyOf inReader at; config = m; }
          else if builtins.isAttrs m && !(m ? _type) then
            parted inReader at m
          else if isFile m then
            # a file is known by its path, and holds nothing of who imports it
            let path = authoredKey m; in
            { _file = toString m; key = madeKey "file" source path; imports = [ (bindIn false path (import m)) ]; }
          else
            m;
        parted = inReader: given: m:
          if !(builtins.isAttrs m) then m else
          let
            at = if m ? key then authoredKey m.key else given;
            # the older spelling, which the module system knows in a module that is its configuration alone
            older = lib.optionals (!(m ? config || m ? options)) (m.require or [ ]);
            brings = older ++ m.imports or [ ];
            takesOut = m.disabledModules or [ ] != [ ];
            says = removeAttrs m ([ "imports" ] ++ lib.optional (older != [ ]) "require" ++ lib.optional takesOut "disabledModules");
            filed = lib.optionalAttrs (m ? _file) { inherit (m) _file; };
            taking = lib.optional takesOut (takingOut filed m.disabledModules);
          in
          if m ? _type then if at == null then m else { key = keyOf inReader at; config = m; }
          else if at == null then says // lib.optionalAttrs (brings != [ ] || takesOut) { imports = map (bindIn inReader null) brings ++ taking; }
          else if brings == [ ] && !takesOut then says // { key = keyOf inReader at; }
          else {
            key = madeKey "brings" source at;
            imports = lib.optional (builtins.attrNames (removeAttrs says [ "_file" "key" ]) != [ ]) (says // { key = keyOf inReader at; })
              ++ lib.imap1 (i: bindIn inReader "${at}:anon-${toString i}") brings
              ++ taking;
          } // filed;
        # Whoever takes a module out names an author's, by its key or by its file: out go what it says and what it brought at every
        # position. A name without a leading `/` is one below `modulesPath`, which the module system alone knows.
        takingOut = filed: listed: args: filed // {
          disabledModules = lib.concatMap (d:
            let
              named =
                if builtins.isString d && !(isFile d) then if args ? modulesPath then "${toString args.modulesPath}/${d}" else null
                else if builtins.isAttrs d && !(d ? key && (d ? outPath || d ? __toString)) then d.key or (if d ? outPath || d ? __toString then toString d else null)
                else if isFile d then d
                else null;
              name = authoredKey named;
            in
            if named == null then [ d ]
            else [ { key = name; } ] ++ lib.concatMap (n: map (kind: { key = madeKey kind n name; }) [ "reads" "brings" "file" ]) (keys ++ builtins.attrNames opened)
          ) listed;
        };
      in
      bindIn false (if key == null then null else madeKey "text" "" key.name + key.at);

    # ---- forwards: a class of an entity delivered as another class of the same entity, at a path of it
    forwardsAt = lib.genAttrs realizedKeys (
      key:
      lib.unique (
        map (
          f:
          let
            to = classesOf.${f.fromClass}.forwardTo or null;
            intoClass =
              f.intoClass or (
                if to != null then to.class else throw "den: forward: no intoClass for fromClass=${f.fromClass}"
              );
          in
          if !(classesOf ? ${f.fromClass}) then
            throw "den: forward: `${f.fromClass}` is not a declared class (den.classes)"
          else if intoClass != builds.${key}.class then
            throw "den: forward: ${key} is built as `${builds.${key}.class}`, so `${f.fromClass}` cannot be delivered to it as `${intoClass}`"
          else
            {
              inherit (f) fromClass;
              at = f.intoPath or (if to != null then to.path or [ ] else [ ]);
            }
        ) (lib.concatMap (id: facts.nodeData.${id}."den:forwards" or [ ]) (reachedBy key))
      )
    );
    # content set at a path is a module of its own there, evaluated with the receiver's arguments
    forwardAt = f: [
      "den"
      "forward"
      (builtins.toJSON [
        f.fromClass
        f.at
      ])
    ];
    forwardModule =
      f:
      { options, ... }@args:
      let
        name = lib.last (forwardAt f);
      in
      {
        _file = file;
        options.den.forward.${name} = lib.mkOption {
          type = lib.types.deferredModule;
          default = { };
        };
        options.den.forwarded.${name} = lib.mkOption {
          default = { };
          type = lib.types.submoduleWith {
            specialArgs = args;
            modules = [
              { config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; }
              options.den.forward.${name}.value
            ];
          };
        };
        # The freeform root still needs these keys to assemble config. Read the two declared options directly.
        config = lib.setAttrByPath f.at (
          removeAttrs options.den.forwarded.${name}.value [
            "_module"
            "warnings"
            "assertions"
          ]
        );
      };

    # ---- routes: content that reaches an entity other than the one it was written for
    route = into: name: order: from: importsAt: {
      ${builds.${into}.class}.${into} = [
        {
          inherit name order;
          producer = "den";
          site = name;
          from = from // {
            select = "declared";
          };
          recipe.importsAt = importsAt;
        }
      ];
    };
    hostOf = key: nodes.${key}.parent;
    userNodes = builtins.filter (k: nodes.${k}.kind == "user") keys;
    hasAccount = key: enabled key "user-to-host" && !(anyAdmission && deniesPolicy (hostOf key) "user-to-host");
    accounts = builtins.filter hasAccount userNodes;
    accountAt = key: [
      "den"
      "account"
      key
    ];
    policyRoutes = import ./policy-routes.nix {
      inherit lib gen resolve route effects builds deliveryClasses at mergeable nodes contained sourceId partsKey partsEnabled;
      inherit (discovery) systemFirings;
      inherit memberRoutes;
      projected = delivered;
    };
    memberRouteRows =
      # a user's Home Manager content becomes its home on the host
      lib.imap0 (
        i: k:
        route (hostOf k) "home-manager:${k}" [ 2 i ]
          {
            class = "homeManager";
            node = k;
          }
          [
            "home-manager"
            "users"
            nodes.${k}.record.userName
          ]
      ) receivers
      ++ environmentPlan.routes
      # and its `user` content becomes its account
      ++ lib.imap0 (
        i: k:
        route (hostOf k) "account:${k}" [ 3 i ] {
          class = "user";
          node = k;
        } (accountAt k)
      ) accounts;
    memberRoutes = lib.zipAttrsWith (_: lib.zipAttrsWith (_: lib.concatLists)) memberRouteRows;
    # what is routed to a realized entity: what its policies, and its users', have routed, and what every entity has
    routesOf = key: lib.concatMap (r: r.${builds.${key}.class}.${key}) (policyRoutes.directOf key ++ lib.concatLists (lib.imap0 spawnedAt (usersOf.${key} or [ ]))) ++ routes.${builds.${key}.class}.${key} or [ ];
    usersOf = builtins.groupBy hostOf userNodes;
    spawnedAt = i: key:
      let
        spawns = effects.spawnsAt key;
        paths = lib.mapAttrsToList (_: paths: builtins.head paths) (lib.groupBy (r: r.from.class)
          (builtins.filter (r: r.from.node == key) (memberRoutes.${builds.${hostOf key}.class}.${hostOf key} or [])));
        selected = lib.unique (lib.concatMap (a: let c=a.d.payload.spawn.classes; in if c == null then nodes.${key}.record.classes else c) spawns);
      in lib.optionals (spawns != [ ]) (map (r: route (hostOf key) "spawn:${key}:${r.from.class}" [8 i] {
        class = sink r.from.class;
        node = "parent-view:${key}";
      } r.recipe.importsAt) (builtins.filter (r: builtins.elem r.from.class selected) paths));
    routes = lib.zipAttrsWith (_: lib.zipAttrsWith (_: lib.concatLists)) (
      map (
        k:
        route k "os" [ 1 ] {
          class = "os";
          node = k;
        } [ ]
      ) (builtins.filter (k: classesOf.${builds.${k}.class}.receivesOs or false && enabled k "os-to-host") realizedKeys)
      ++ memberRouteRows
      # an entity's own forwards

      ++ lib.concatMap (
        k:
        lib.imap0 (
          i: f:
          route k "forward:${f.fromClass}:${toString i}"
            [
              1
              1
              i
            ]
            {
              class = f.fromClass;
              node = k;
            }
            (if f.at == [ ] then [ ] else forwardAt f)
        ) forwardsAt.${k}
      ) realizedKeys
      # and what its batteries set on the host
      ++ lib.imap0 (
        i: k:
        route (if nodes.${k}.kind == "host" then k else hostOf k) "${toHost}:${k}" [ 5 i ] {
          class = toHost;
          node = k;
        } [ ]
      ) (userNodes ++ builtins.filter (k: nodes.${k}.kind == "host") realizedKeys)
      # and what it provides to its host is the host's
      ++ lib.concatLists (
        lib.imap0 (
          i: n:
          lib.imap0 (
            j: class:
            route (hostOf gives.${n}) "${class}:${n}" [ 4 i j ] {
              inherit class;
              node = n;
            } [ ]
          ) (takenAt (hostOf gives.${n}))
        ) (builtins.attrNames gives)
      )
    );
    at = class: node: modules: { ${class}.${node} = modules; };
    modulesOf = key: effects.modulesAt key ++ lib.concatMap (r: r.${builds.${key}.class}.${key}) (policyRoutes.modulesOf key) ++ extraModules.${builds.${key}.class}.${key} or [ ];
    extraModules = lib.zipAttrsWith (_: lib.zipAttrsWith (_: lib.concatLists)) (
      environmentPlan.modules
      ++ map (k: at builds.${hostOf k}.class (hostOf k) [ (accountModule k) ]) accounts
      ++ map (
        k: at builds.${k}.class k (map forwardModule (builtins.filter (f: f.at != [ ]) forwardsAt.${k}))
      ) realizedKeys
      ++ map (h: at builds.${h}.class h [ (homeManagerModule h) ]) (
        builtins.filter (k: nodes.${k}.kind == "host") realizedKeys
      )
      ++ lib.optionals (attributeNames != [ ]) (
        map (k: at builds.${k}.class k [ (attributeModule k) ]) realizedKeys
        ++ map (
          k:
          at builds.${hostOf k}.class (hostOf k) [
            { home-manager.users.${nodes.${k}.record.userName}.imports = [ (attributeModule k) ]; }
          ]
        ) receivers
      )
    );
    homeManagerModule =
      host:
      let
        hm = nodes.${host}.record.home-manager;
      in
      {
        _file = file;
        imports = lib.optional ((hm.enable || builtins.any (k: nodes.${k} ? frame && hostOf k == host) receivers) && (noChannelCuts || channelOpen host "host-to-hm-users" || builtins.any (k: hostOf k == host) receivers)) hm.module;
      };
    # the account at users.users.<userName>: the user's `user` content, evaluated with the host's arguments and the host's
    # configuration as `osConfig`. The entry exists with no content too.
    accountModule =
      key:
      { config, ... }@args:
      let
        inherit (nodes.${key}.record) userName;
      in
      {
        _file = file;
        options.den.account.${key} = lib.mkOption {
          type = lib.types.deferredModule;
          default = { };
        };
        options.den.accountValue.${key} = lib.mkOption {
          default = { };
          type = lib.types.submoduleWith {
            specialArgs =
              let
                given = args // (config._module.args or { });
              in
              given // attributeArgs key given // { osConfig = config; };
            modules = [
              { config._module.freeformType = lib.types.lazyAttrsOf mergeable; }
              config.den.account.${key}
            ];
          };
        };
        config.users.users.${userName} = removeAttrs config.den.accountValue.${key} [ "_module" ];
      };
    # attribute sets merge, lists concatenate, equal values are one, and other values refuse
    mergeable = lib.mkOptionType {
      name = "mergeable";
      description = "auto-merged value (attrsets merge, lists concatenate, scalars must agree)";
      merge =
        loc: defs:
        let
          values = map (d: d.value) defs;
          first = builtins.head values;
        in
        if builtins.length defs == 1 then
          first
        else if builtins.all builtins.isList values then
          builtins.concatLists values
        else if builtins.all (v: builtins.isAttrs v && !(lib.isDerivation v)) values then
          (lib.types.lazyAttrsOf mergeable).merge loc defs
        else if builtins.all (v: v == first) values then
          first
        else
          throw "den: the option `${lib.showOption loc}' has conflicting definitions from multiple aspects";
    };

    # ---- realization
    terminalOf = import ./terminal.nix { inherit (gen) scope; };
    terminals =
      lib.genAttrs (lib.unique (map (k: builds.${k}.class) realizedKeys)) (
        class: args:
        terminalOf (gen.bind.crossing.mkHostedTerminal {
          evaluator =
            a:
            let
              b = builds.${args.name};
            in
            b.instantiate (
              if (b.pkgs or null) != null then
                {
                  inherit (b) pkgs;
                  inherit (a) modules;
                }
              else
                {
                  modules =
                    a.modules
                    ++ lib.optional (b ? hostPlatform) { nixpkgs.hostPlatform = lib.mkDefault b.hostPlatform; };
                }
            );
          locateConfig = a: a.config;
          inherit class;
        }) args
      )
      // lib.genAttrs (map sink classNames) (_: _: null);
    # One realized entity, from the nodes it holds itself: Gen looks at every node it is given, and who is not asked for stays unread.
    nodesOf = builtins.groupBy (n: let k = gives.${n} or (parentViews.${n} or n); in lib.findFirst (a: builds ? ${a}) k (ancestorsOf k)) (builtins.attrNames projected.nodes);
    forwarded = lib.genAttrs realizedKeys (key: gen.delivery.forward { routes.${builds.${key}.class}.${key} = routesOf key; } terminals (delivered // lib.genAttrs [ "nodes" "instanceIds" ] (f: lib.getAttrs nodesOf.${key} delivered.${f})));
    realizedBy = more: terminals: lib.genAttrs realizedKeys (key: (gen.delivery.realize { extraModules.${builds.${key}.class}.${key} = more key ++ modulesOf key; } terminals forwarded.${key}.projected).${builds.${key}.class}.${key});
    realized = realizedBy askedFrom terminals;
    checkPosition = key: value:
      if !scoped then value else
      let
        frame = selected.hosts.${key} or (nodes.${key}.frame or null);
      in if frame == null then value else
        builtins.seq (builtins.all (f: f.check or true) (frame.above ++ [frame])) value;
    configurationOf = key: checkPosition key realized.${key};
    configOf = key: (configurationOf key).config;

    # what an entity's evaluation is made of, as one module: the same realization with the builder left out
    # Under a declared parent kind a host is what stands in the scope of that kind, for only there is that scope known; one that
    # stands nowhere, or below another kind, is what it is by itself. Asking whether there is a module decides none of it
    underParent = f: (lib.last f.above).kind == kinds.host.parent;
    mainModuleOf = key: {
      imports =
        let
          at = if positionOf key != null then [ (positionOf key) ] else builtins.filter underParent (unplaced.${key} or [ ]);
        in
        if scoped || nodes.${key}.kind != "host" || (positionOf key == null && (!walked || kinds.host.parent == null)) || at == [ ] then
          askedFrom key ++ modulesAt key
        else if builtins.length at > 1 then
          throw "den: two scopes deliver ${nodes.${key}.name}: ${lib.concatMapStringsSep " and " (f: (lib.last f.above).label) at}; build it in one of them"
        else
          whole.askedFrom key ++ whole.modulesAt key;
    };
    # what stands at an entity, and not what those bring that ask for it from below
    modulesAt =
      let
        collected = realizedBy (_: [ ]) (
          terminals
          // lib.genAttrs (lib.unique (map (k: builds.${k}.class) realizedKeys)) (
            class:
            terminalOf (
              gen.bind.crossing.mkHostedTerminal {
                evaluator = a: { inherit (a) modules; };
                locateConfig = _: { };
                inherit class;
              }
            )
          )
        );
      in
      key: checkPosition key collected.${key}.modules;
    # a system's content of one class, for an output that is no entity's: what each entity there is built from where it is
    # of that class, and what any other entity or user holds of it, in entity order
    keysBySystem = builtins.groupBy (k: nodes.${k}.system) (builtins.filter (k: nodes.${k}.system != null) keys);
    routedKeys = builtins.mapAttrs (_: builtins.filter (k:
      builtins.all (a: !(kinds.${allNodes.${a}.kind}.isolated or false) && defaultOutput a) (ancestorsOf k)
    )) keysBySystem;
    contentOfSystem = system: contentOf { keys = keysBySystem.${system} or [ ]; };

    # what stands at an entity in one class
    standingAt = standingIn delivered;
    standingIn =
      of: key: class:
      let
        inherit (of.nodes.${key}) classes;
        at = deliveryClasses.${key}.${class} or class;
      in
      classes.${at} or [ ] ++ lib.optionals (at == class) (classes.${sink class} or [ ]);
    # the same for a place: { system; }, null for the whole flake, { scope; }, a created one, or { keys; }; by what stands there
    contentOf = place: class: lib.concatMap (s: s.modules) (contentBy place class);
    contentBy =
      place: class:
      map (
        key:
        if builds ? ${key} && builds.${key}.class == class then
          { place = key; modules = modulesAt key; covers = heldBelow key; }
        else
          { place = key; covers = builtins.filter effects.liftsOut (builtins.tail (effects.within key));
            modules = checkPosition key (standingAt key class
          ++ lib.optionals (isCreated key) (effects.contentAt key class)); }
      ) (
        if place ? scope then
          let
            root = place.scope;
            nested = k: k != root && nodes.${k}.record ? id_hash && isCreated k;
            inside = k: k == root || (!nested k && inside nodes.${k}.parent);
          in if nodes.${root}.record ? id_hash then builtins.filter inside contained.${root} else contained.${root}
        else place.keys or (
          builtins.filter (k: place.system == null || nodes.${k}.system == place.system) keys)
      );

    bySource = lib.mapAttrs' (key: _: lib.nameValuePair (sourceId key) key) nodes;
    resolveEntity = kind: supplied:
      let
        ctx = builtins.mapAttrs (_: registryRecords.internal) supplied;
        entity = ctx.${kind} or (throw "den: resolveEntity `${kind}` needs a `${kind}` binding");
        registered = bySource.${entity.id_hash or ""} or null;
        key = if registered != null then registered else throw "den: resolveEntity `${kind}` needs an entity from the registry";
        # an instance of a kind that has no registry is known by its record alone
        record = if builtins.elem kind createdKinds then entity else nodes.${key}.record;
        handlers = builtins.mapAttrs (_: value: {param,state}: {resume = value;inherit state;}) ctx;
      in
      if !(kinds ? ${kind}) then throw "den: resolveEntity unknown kind `${kind}`"
      else if kind == "default" || !(kinds.${kind}.isEntity or false) && !(ctx ? ${kind}) then {
        name = kind;
        includes = lib.optional (kind == "default") readBack."den:default" ++ kinds.${kind}.includes;
        excludes = kinds.${kind}.excludes;
        __scopeHandlers = handlers;
      }
      else if !(builtins.elem kind createdKinds) && nodes.${key}.kind != kind then throw "den: resolveEntity expected `${kind}` at ${key}"
      else {
        name = kind;
        __entityKind = kind;
        __scopeHandlers = handlers;
        includes = lib.optional (builtins.elem kind createdKinds && record.aspect or null != null) record.aspect ++ kinds.${kind}.includes ++ record.includes or [ ];
        excludes = kinds.${kind}.excludes ++ record.excludes or [ ];
      };
    # `hasAspect` of an instance a configuration built itself: what its `resolved` holds, for a class it has
    askResolved =
      { resolved, classes }:
      let
        main = if classes == [ ] then throw "den.schema.conf.hasAspect: entity has empty `classes` list" else builtins.head classes;
        inherit (resolveProjection main resolved) hasAspect;
        has = class: builtins.elem class classes;
      in
      {
        __functor = _: hasAspect;
        forClass = class: ref: has class && hasAspect ref;
        forAnyClass = ref: hasAspect ref;
        aspectsForClass = class: if has class then hasAspect.aspects else [ ];
        inherit (hasAspect) aspects allAspects;
      };
    resolve = class: aspect: { inherit (resolveProjection class aspect) imports; };
    resolveProjection = class: aspect:
      if aspect ? __entityKind && !(builtins.elem aspect.__entityKind createdKinds) then
        let
          kind = aspect.__entityKind;
          given = builtins.mapAttrs (_: h: registryRecords.internal (h { param = null; state = {}; }).resume) aspect.__scopeHandlers;
          value = given.${kind};
          key = bySource.${value.id_hash or ""} or (throw "den: resolve needs a registered ${kind} origin");
          chain = contextOf key;
          changed = builtins.any (n: n != kind && (!(chain ? ${n}) ||
            (given.${n}.id_hash or null) != sourceId chain.${n}.denKey)) (builtins.attrNames given);
        in if changed then
          projectRoot class (chain // given) (rootsOf key) excluded.tree facts
        else {
          imports = if builds ? ${key} && builds.${key}.intoAttr != [] && builds.${key}.class == class
            then (mainModuleOf key).imports
            else standingAt key class;
          inherit key projected identityOf formalsOf;
          hasAspect = membership.received key;
        }
      else
        let
          handlers = aspect.__scopeHandlers or { };
          context = builtins.mapAttrs (_: h: (h { param = null; state = { }; }).resume) handlers;
          required = if callable.isFunction aspect then lib.functionArgs aspect else { };
          missing = builtins.filter (n: !required.${n} && !(context ? ${n}) && builtins.elem n scopeKinds) (builtins.attrNames required);
          isolated = import ./kernel.nix (configuration // {
            bare = true;
            # What the scope holds is what its aspects may ask for: an entity, `system`, or a value a policy bound there.
            boundKinds = builtins.filter (n: n != "self" && !(cnf0.moduleArgs ? ${n})) (builtins.attrNames context);
            finishedKinds = kinds;
            registries = {};
            classes = classes ++ [{ inherit file; value.${class} = {}; }];
            aspects = aspects ++ [{
              inherit file;
              value."den:unbound".includes = [ (if builtins.isAttrs aspect then removeAttrs aspect [ "__scopeHandlers" "__scopeSources" "__scopeBeside" "__scopeReader" "__entityKind" ] else aspect) ];
            }];
          });
        in
        if missing != [] then throw "den: resolve `${class}` needs a `${builtins.head missing}` binding"
        else
          let held = wholeScope.given sourceId { inherit context; sources = aspect.__scopeSources or { }; beside = aspect.__scopeBeside or { }; };
          in isolated.resolveRun class held.context held.sources (aspect.__scopeReader or null);
    # Resolve an unbound root against only the coordinates it was given.
    resolveRun = class: ctx: known: reader: projectFrom { inherit known reader; } class ctx [ (gen.aspects.pathKey [ "den:unbound" ]) ] parts.aspects declaredFacts;
    projectRoot = projectFrom { };
    # `known`: where a value of the scope comes from, so that it is not read to find out. `reader`: { written; key; } -> module -> the
    # module as it reads its attributes where the scope stands
    projectFrom = { known ? { }, reader ? null }: class: ctx: names: tree: graphFacts:
      let
        sources = builtins.mapAttrs (k: v: known.${k} or (v.id_hash or (sourceId k))) ctx;
        suppliers = builtins.mapAttrs (_: fields: lib.getAttrs fields ctx)
          (builtins.groupBy (n: sources.${n}) (builtins.attrNames ctx));
        instances = gen.aspects.instancesFor cnf tree { inherit suppliers; containment = {}; cuts = {}; } {
          root = { inherit sources; members = map (name: graphFacts.nodeIdOf.${name}) names; };
        };
        rawRoot = gen.delivery.project {
          handledElements.policy = true;
          selectNodes = _: { root.aspects = names; };
          inherit instances;
          order = "preorder";
        } cnf (fleet // { aspects = tree; });
        rootCuts = import ./cuts.nix {
          inherit lib gen;
          coveredAt = _: [ ];
          excluders = lib.genAttrs (builtins.filter (id:
            let v = graphFacts.nodeData.${id};
            in !(gen.aspects.isGuardLeaf v) && v.excludes or [] != []
          ) graphFacts.nodes) (_: true);
          enterRoot = cut: item:
            let
              keyOf = gen.prelude.identifierOf graphFacts.references.options graphFacts.references.registry;
              target = v: if same.qualified v != null then builtins.toJSON (same.qualified v)
                else if gen.aspects.isGuardLeaf v then gen.aspects.aspectKey v else keyOf "den: root exclude" v;
              id = item.eid.id or item.eid;
              ids = if id == null then [] else instances.instantiates.${id} or [id];
              hidden = builtins.any (k: builtins.elem (graphFacts.nodeIdOf.${k} or null) ids ||
                (same.qualified item.entry != null && builtins.toJSON (same.qualified item.entry) == k)) cut;
            in lib.optional (!hidden) (lib.unique (cut ++ map target (item.entry.excludes or [])));
        };
        result = if bare then rootCuts.cut rawRoot else rawRoot;
        unbound = graphFacts.nodeIdOf.${gen.aspects.pathKey [ "den:unbound" ]} or null;
        paths = import ./authored.nix {
          inherit lib unbound places;
          facts = graphFacts;
          inherit (gen.aspects) isGuardLeaf;
          inherit (instances) instantiates;
        };
        namesBySource = lib.mapAttrs' (k: v: lib.nameValuePair sources.${k} (v.name or k)) ctx;
        query = import ./membership.nix {
          inherit lib attributeNames;
          inherit (gen) prelude aspects graph;
          inherit who;
          inherit (graphFacts) references;
          inherit unbound;
          facts = graphFacts // { nodeIdOf = (lib.genAttrs graphFacts.nodes lib.id) // graphFacts.nodeIdOf; };
          rowOf = _: instances;
          projected = result;
          label = _: "resolve root";
          authored = paths;
          contained.root = [ "root" ];
          classesOf.root = [ class ];
          landings = node: c: [ { inherit node; classes = [ c ]; data = true; } ];
          sourceName = id: namesBySource.${id} or id;
          isWithin = _: kind: ctx ? ${kind};
        };
        content = result.nodes.root.classes.${class} or [];
        declaredAt = element:
          let id = element.id or element; in
          if id == null then null else beforeIncludes (gen.aspects.parsePath (if instances.vertices ? ${id} then builtins.head instances.instantiates.${id} else id));
        placed = element: reader { written = let path = declaredAt element; in if path == null then null else { inherit path; }; key = null; };
      in rec {
        imports = if reader == null then content else lib.zipListsWith placed result.nodes.root.elementIds.${class} content;
        key = "root";
        projected = result;
        identityOf = paths.ofItems result.contentGraph.root.items;
        formalsOf = builtins.mapAttrs (id: _: builtins.mapAttrs (_: s: namesBySource.${s} or s)
          (instances.vertices.${id}.formals or {})) identityOf;
        hasAspect = query.received key;
      };

    targets = import ./targets.nix { inherit lib gen; };
    # A request to build, as a support of its target (core/targets.nix). `of`: who asks, where that stands and what stands above it. `graph`: who
    # knows what stands there, and `scopes`, those that policies opened or created there.
    # WHOSE: what the entity was registered with builds the entity, whoever asks; a builder or a `pkgs` of the request's own is that
    # request's: which policy, what it could read, and which of its effects it is. A request that names no entity is its own as well.
    supportOf = { graph, scopes, of, d, own ? again: graph.sheetsOf again of.place t.class, t ? d.target }:
      let
        named = t.id_hash or null;
        declared = if named == null then null else bySource.${named} or null;
        scope = if named == null then null else lib.findFirst (s: s.id == named && (s.parent == of.place || s.key == of.place || builtins.elem s.key of.above)) null scopes;
        entity = if scope != null && (declared == null || nodes.${declared}.parent != of.place) then scope.key else declared;
        about = if entity != null then entity else if named != null then named else of.application;
        registered = entity != null && builtins.all (o: o == entity) (builtins.attrValues t.origins);
      in {
        inherit entity own about;
        inherit (of) place above;
        inherit (t) class;
        path = t.intoAttr or [ ];
        system = t.system or null;
        # `root`: the highest place the same application asks from. Who takes the whole scope is applied in that one; and where the request says no
        # system, a firing on another one asks for another thing, unless it is the flake that asks of all.
        inherit (of) application;
        firedOn = of.system;
        id = root: buildId about t.class (t.system or null) (if registered then null else [ of.application (t.intoAttr or [ ]) (if d.whole then root.place else null) (if t ? system then null else root.firedOn) ]);
        isOwn = registered && builds ? ${entity} && t.class == builds.${entity}.class && t.system or null == nodes.${entity}.system;
        type = t.contributionType or null;
        label = "${lib.optionalString (named == null && t ? name) "`${t.name}` of "}${of.label}";
        # the way out for one that changes how a declared entity is built
        hint = lib.optional (entity != null && !registered) "What builds an entity everywhere is set at the entity (`instantiate`, `pkgs`)";
        # one that asks from below its entity brings what stands where it asks; the entity holds all there is below who asks from above
        brings = entity == null || builtins.elem entity of.above;
        whole = graph.sheetsOf false entity t.class;
        instead = lib.optional (t ? mainModule) t.mainModule;
        build = modules: if !(classesOf ? ${t.class}) then
          throw "den: ${of.label} builds ${pathOf t.intoAttr} from class `${t.class}`, which nobody declares; declare it in den.classes"
        else d.invoke (if t.pkgs or null != null then { inherit (t) pkgs; inherit modules; }
          else { modules = modules ++ lib.optional (t.system or null != null) { nixpkgs.hostPlatform = lib.mkDefault t.system; }; });
      };
    buildId = about: class: system: whose: builtins.toJSON [ about class (if builtins.isString system then system else builtins.typeOf system) whose ];
    # What a policy of an entity, or of a scope opened below one, has built.
    builtFor = of: map (a: supportOf {
      graph = { inherit sheetsOf; };
      inherit (effects) scopes;
      d = a.d // { invoke = args: builtins.seq a.row.served (a.d.invoke args); };
      of = effects.requestOf a // { inherit (nodes.${a.key}) system; };
    }) (builtins.filter (a: of a.row.host) effects.outputRequests);
    entitySpecs = if bare then [ ] else whole.builtFor (_: true);
    # What those bring to an entity that ask for it, as it is registered, from below it: it is one build, and theirs is in it.
    askedFrom = key: let asks = builtins.filter (s: s.entity == key && s.brings && s.isOwn) (builtFor (k: k == key)); in
      if asks == [ ] then [ ] else targets.joined {
        inherit (builds.${key}) class;
        supports = map (s: { inherit (s) label; sources = s.own true; }) asks ++ [ { label = key; sources = [ { place = key; modules = [ ]; covers = heldBelow key; } ]; } ];
        terminal = modules: modules;
      };
    # The places whose content what is built at an entity holds: those opened below it, and the same of each user it takes from.
    heldBelow = key: builtins.tail (effects.within key) ++ lib.concatMap (n: effects.within gives.${n}) (takenOf key);
    takenOf = place: lib.optionals (builds ? ${place}) (builtins.filter (n: acceptsUserIn acceptedStill place nodes.${gives.${n}}.record.name) (givesTo.${place} or [ ]));
    givesTo = builtins.groupBy (n: hostOf gives.${n}) (builtins.attrNames gives);
    # What stands at a place, an entity or a scope opened below one, in a class: its own, what policies gave it, and the same of
    # every scope below it as far as the next entity. In the class an entity is built in that is what it is built from.
    # `again`: without what a policy listed above gave there already.
    sheetsOf = again: place: class:
      let standingAt = if again then effects.ownAt else effects.standingAt; in
      if isCreated place then contentBy { scope = place; } class
      else if builds ? ${place} && builds.${place}.class == class then [ { inherit place; modules = modulesAt place; covers = heldBelow place; } ]
      else
        let
          own = p: class: lib.optionals (projected.nodes ? ${p}) (standingIn projected p class) ++ standingAt p class;
          here = p: own p class ++ lib.concatMap (routed p) (effects.routedAt p);
          routed = p: a:
            let r = a.d.payload.route; in
            if r.intoClass != class then [ ]
            else if r ? guard || r ? adaptArgs || r ? instantiate || r.reinstantiate or false || r.forwardItem or false || lib.isFunction r.path then
              throw "den: policy `${a.site.display}` routes ${r.fromClass} into ${class} at ${scopeName p}, which another policy builds from: only a plain route is supported there yet"
            else map (m: if r.path == [ ] then m else lib.setAttrByPath r.path { imports = [ m ]; }) (
              if r.collectSubtree or false then lib.concatMap (s: s.modules) (sheetsOf again p r.fromClass) else own p r.fromClass
            );
          at = place': modules: { place = place'; modules = checkPosition (nodeOver place) modules; };
        in
        lib.optional (attributeNames != [ ] && nodes ? ${place}) { place = "attributes/${place}"; modules = [ (attributeModule place) ]; beside = true; }
        ++ map (p: at p (here p)) (effects.within place)
        # what a host takes of its users: what stands beside each of them, and what policies gave them
        ++ map (n: at n (own n class ++ lib.concatMap (p: standingAt p class ++ lib.concatMap (routed p) (effects.routedAt p)) (effects.within gives.${n})) // { covers = effects.within gives.${n}; }) (takenOf place);
    # the configuration of a created scope a policy has built, or null
    builtOf = key: if scoped then selected.builtOf key else
      let s = lib.findFirst (s: s.entity == key) null requests; in if s == null then null else built.${s.about}.${s.id}.config or null;
    placeOf = f: if f.kind == "flake" then "flake" else if f.kind == "flake-system" then "system/${f.name}" else scopeKey f;
    # What a policy of the flake, of a system or of a scope it created has built.
    scopeSpecs = if !walked then [ ] else let graph = whole; in lib.concatMap (f:
      map (d: supportOf ({
        inherit graph d;
        scopes = map (c: { key = scopeKey c; parent = placeOf (lib.last c.above); id = c.context.${c.kind}.id_hash or null; }) createdFrames;
        of = {
          application = effects.applicationOf d.support.policy d;
          place = placeOf f;
          above = map placeOf (lib.reverseList f.above) ++ lib.optional (f.kind != "flake") "flake";
          label = "policy `${d.support.policy}` at ${f.label}";
          system = f.context.system or null;
        };
      } // lib.optionalAttrs (!isScope f) {
        # a system, and the flake, holds what is written at itself beside all that stands below it
        own = _: map (s: { place = "system/${s.name}"; modules = systemOutputs.contentIn s d.target.class; }) ([ f ] ++ lib.optionals (f.kind == "flake") (builtins.attrValues discovery.systemScopes))
          ++ graph.contentBy { system = f.context.system or null; } d.target.class;
      })) (builtins.filter (d: d.ctor == "realize" && !(!(d.target ? id_hash) && builtins.any (s: s.path == d.target.intoAttr or [ ] && s.system == d.target.system or null) inlineSpecs)) f.fired)
    ) (builtins.filter (f: f.kind == "flake" || f.kind == "flake-system" || isScope f) (discovery.through (f: f.kind == "host")));
    systemOutputs = import ./system-outputs.nix {
      inherit gen lib resolve mergeable specialArgs classNames;
      isScope = f: isScope f && !(kinds.${f.kind}.isolated or false);
      readerAt = f: if attributeNames == [ ] then null else at: readingAt ({ source = scopeKey f; node = null; } // at);
      contentOfSystem = system: contentOf { keys = routedKeys.${system} or [ ]; };
      inherit (discovery) systemScopes;
    };
    requests =
      let
        all = scopeSpecs ++ entitySpecs;
        asks = builtins.mapAttrs (_: builtins.groupBy (s: s.place)) (builtins.groupBy (s: s.application) all);
        rootOf = s: lib.foldl' (r: p: if asks.${s.application} ? ${p} then builtins.head asks.${s.application}.${p} else r) s s.above;
      in map (s: s // { id = s.id (rootOf s); }) all;
    # Told apart by the entity they name or by who asks; what they ask for in full is read where one of them is built.
    supportsBy = builtins.mapAttrs (_: builtins.groupBy (s: s.id)) (builtins.groupBy (s: s.about) requests);
    # A target that is no entity's own build: of the entity it names, what stands there, and what its supports bring; once, by who stands highest.
    built = builtins.mapAttrs (_: builtins.mapAttrs (_: asks:
      let
        # the builder is applied in the scope of who stands highest
        asked = builtins.sort (a: b: builtins.length a.above < builtins.length b.above) asks;
        s = builtins.head asked;
        first = builtins.filter (a: a.brings) asked;
        again = a: a.entity != null || builtins.any (b: builtins.elem b.place a.above) first;
        supports = lib.optional (s.entity != null) { inherit (s) label; sources = s.whole; } ++ map (a: { inherit (a) label; sources = a.own (again a); }) first;
        empty = builtins.all (p: p.modules == [ ]) (builtins.filter (p: !(p.beside or false)) (lib.concatMap (x: x.sources) supports));
      in targets.joined {
        inherit (s) class;
        # a record with nothing standing anywhere brings what it is by itself
        supports = if empty && s.instead != [ ] then [ { inherit (s) label; sources = [ { place = "itself"; modules = s.instead; } ]; } ] else supports;
        terminal = s.build;
      })) supportsBy;
    # ---- outputs (Den #921)
    pathOf = p: "flake.${builtins.concatStringsSep "." p}";
    outputs =
      let
        routed = if bare || askedSystems == [ ] then { } else systemOutputs.outputs;
        # an entity has one build, whoever asks for it and wherever it is published
        builtAt = whole.configurationOf;
        entityClaim = key: path: {
          inherit path; inherit (nodes.${key}) system;
          id = buildId key builds.${key}.class nodes.${key}.system null;
          label = "${nodes.${key}.kind} `${nodes.${key}.name}`";
          type = null; hint = [ ];
          value = builtAt key;
        };
        claims = map (key: entityClaim key builds.${key}.intoAttr) (builtins.filter (k: defaultOutput k && builds.${k}.intoAttr != [ ]) realizedKeys)
          ++ map (s: entityClaim s.key s.path) inlineSpecs
          ++ map (s: { inherit (s) path system id label type hint; value = if s.isOwn then builtAt s.entity else built.${s.about}.${s.id}; }) (builtins.filter (s: s.path != [ ]) requests);
      in
      lib.foldl' lib.recursiveUpdate routed (targets.publish claims);
  in
  {
    # flake outputs: nixosConfigurations, darwinConfigurations, homeConfigurations, or an entity's own `intoAttr`
    inherit outputs policy configurationOf modulesAt contentOf contentBy positionsHere builtFor sheetsOf askedFrom;
    kindById = lib.mapAttrs' (k: n: lib.nameValuePair (sourceId k) n.kind) allNodes;
    inherit (policyRoutes) partsFor;
    # what a configuration reads back: `den.hosts`, `den.homes`, `den.users`, `den.<registry>`; `den.schema`; `den.aspects`
    inherit registry registryRecords;
    schema = kinds;
    # Private constraints for the kernel.
    constraints = import ./constraints.nix;
    aspects = readBack;
    inherit isStructuralKey;
    inherit (conditions) cond;
    inherit resolve resolveProjection resolveEntity resolveRun mainModuleOf;
    classes = removeAttrs classesOf [ toHost ];
    inherit statedClasses;
    # a declaration reads back as its own fields and its name
    attributes = builtins.mapAttrs (
      name: a:
      {
        inherit name;
        inherit (a) description type;
      }
      // lib.optionalAttrs (a.from != { }) { inherit (a) from; }
    ) attributesDeclared;
    # `den.batteries`, also spelt `den.provides` and `den._`
    batteries = catalog.entries;
    # true, or a refusal naming every route that cannot be placed
    check = builtins.all (f: f.check) (builtins.attrValues forwarded);
    # class content that reached an entity nothing builds it at, such as `nixos` written in a user's aspect: kept and named
    # here, never delivered
    undelivered = lib.concatMap (
      node:
      lib.concatMap (
        class:
        let
          own = projected.nodes.${node};
          modules = own.classes.${sink class} or [ ];
          # beside a user, its own content is counted at the user
          user = projected.nodes.${gives.${node}};
          atUser = user.elementIds.${class} or [ ] ++ user.elementIds.${sink class} or [ ];
          lost =
            if gives ? ${node} then
              builtins.concatLists (
                lib.zipListsWith (
                  e: m: lib.optional (!(builtins.elem e atUser)) m
                ) own.elementIds.${sink class} modules
              )
            else
              # what of it lands on the host stands in the node beside the user
              builtins.concatLists (
                lib.zipListsWith (
                  e: m: lib.optional (!(builtins.elem e landed)) m
                ) own.elementIds.${sink class} modules
              );
          landed = projected.nodes."provided-${node}".elementIds.${class} or [ ];
        in
        lib.optional
          (
            deliveryClasses.${node} ? ${class}
            && class != toHost
            && modules != [ ]
            && !(takenByHost node class)
            && lost != [ ]
          )
          {
            inherit node class;
            from = map (m: (builtins.head m.imports)._file or null) lost;
          }
      ) classNames
    ) (builtins.attrNames projected.nodes);
    # the graph's own records, for inspection and for the kernel's cells
    graph = {
      inherit effects discovery;
      inherit (membership) registered;
      scopeSourcePolicy =
        let
          nameOf = frame:
            let
              system = frame.context.host.system or (frame.context.home.system or null);
              parts = builtins.mapAttrs (_: v: v.name or (toString v)) frame.context
                // lib.optionalAttrs (system != null) { inherit system; };
            in builtins.concatStringsSep "," (lib.mapAttrsToList (k: v: "${k}=${v}") parts);
          discovered = map (f: lib.nameValuePair (nameOf f) (builtins.head f.supports).policy)
            (builtins.filter (f: f.supports != []) discovery.all);
          declared = map (n: lib.nameValuePair (scopeName n.key) (
            if n.kind == "host" then "system-to-os-outputs"
            else if n.kind == "user" then
              if builtins.elem n.key receivers then "host-to-hm-users" else "host-to-users"
            else "system-to-hm-outputs"
          )) (builtins.filter (n: builtins.elem n.kind ["host" "home" "user"] && defaultOutput n.key) activeNodes);
        in lib.listToAttrs (discovered ++ declared ++ map (s: lib.nameValuePair "system=${s}" "flake-to-systems") declaredSystems);
      nodes = allNodes;
      inherit
        facts
        relation
        projected
        identityOf
        formalsOf
        deliveryClasses
        hasAspect
        suppliedOf
        contentOfSystem
        ;
    };
  };
in view null
