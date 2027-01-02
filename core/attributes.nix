# Den's attributes (channels): a value an aspect emits under a declared name, read by class modules as an argument.
#
# What a node reads, from whom and in which order is gen-graph's `orderedContributions`, over the settled fleet graph.
# This file states Den's vocabulary in it: which values a node emits (`raw`), what `from` declares (`decls`, `emits`),
# the order of nodes, and how a value that is a function is applied.
#
# attributes.<name> = { description; type; from.<kind> = [ entry ]; }, an entry being
#   "<contained kinds>"  "members": what this node's contained entities emit
#   "<parent kind>"      the container's value, where nothing else gives this node one
#   { peers = p; }       every accepted sibling's own and members' values; { all = p; } the same over every node
#   { pushed = b; }      b source = null | reader -> bool: the values of each source that sends them here
#   { transform = t; }   t node = null | value -> value: a map over this node's own values, or over a `pushed` entry's
#   a function           of the reading node, giving one of these or null
{
  lib,
  gen,
  entityKinds,
  pipes ? { },
  bindings ? { },
  # the settled graph: nodes.<key>, keys, contextOf key, itemsAt key (the delivered items, in order), nameOfItem,
  # unnamed key item (whether nobody named what emits there)
  graph,
  # { <name> = { type; from; ... }; }
  attributes,
  # an entity's evaluated configuration, or null for one that has none of its own
  configOf,
  producerArgs ? (k: lib.optionalAttrs (configOf k != null) { config = configOf k; }),
  # whether nothing is built at a node or above it: a scope a policy created
  configless ? (_: false),
  # the arguments by which a class module reads a configuration
  configArgs ? [ "config" ],
}:
let
  inherit (graph) nodes keys contextOf;
  names = builtins.attrNames attributes;
  # a scope's name is made of all that stands above it, so it is made once
  scopeNames = lib.genAttrs keys graph.scopeName;

  # ---- what a node emits: one contribution per definition, unforced
  carried = "__denAttribute";
  # an attribute's key on an aspect keeps every definition, unforced and in declaration order
  carrier = {
    default = {
      ${carried} = [ ];
    };
    type = gen.merge.mkOptionType {
      name = "den-attribute";
      description = "Den attribute contributions";
      merge = _: defs: {
        ${carried} = lib.concatMap (
          d:
          if builtins.isAttrs d.value && d.value ? ${carried} then
            d.value.${carried}
          else
            [ { inherit (d) file value; } ]
        ) (lib.reverseList defs);
      };
    };
  };
  # What an aspect function gives is a value no option has read. Where several definitions of one aspect meet, functions among
  # them, Gen hands them on as one `mkMerge`: it is read by the attribute's own option, as what is written outside a function is.
  definitionsIn =
    v:
    (gen.merge.evalModuleTree { } [
      { options.value = gen.merge.mkOption carrier; }
      { config.value = v; }
    ]).config.value;
  inherited = key: name: graph.spawned key && readPipe.named nodes.${key}.parent name;
  contributions = lib.genAttrs keys (
    key:
    lib.genAttrs names (
      name:
      lib.concatMap
        (
          item:
          let
            v = if item.entry.${name}._type or null == "merge" then definitionsIn item.entry.${name} else item.entry.${name};
            where = "${graph.nameOfItem item} at ${graph.scopeName key}";
            # what nobody named has no origin: each expose of it is another delivery
            anonymous = graph.unnamed key item;
          in
          lib.optionals (builtins.isAttrs item.entry && item.entry ? ${name}) (
            if builtins.isAttrs v && v ? ${carried} then
              map (d: {
                inherit where anonymous;
                at = item.from or key;
                inherit (d) value;
              }) v.${carried}
            else
              [
                {
                  inherit where anonymous;
                  at = item.from or key;
                  value = v;
                }
              ]
          )
        )
        (
          graph.itemsAt key
          ++ lib.optionals (graph.spawned key && !(inherited key name)) (graph.spawnItems key)
        )
    )
  );

  # ---- a value that is a function: applied to its emitting node's entities, the attributes it names there, and the
  # reading module system's arguments. `from` = null: read by the emitting node; else read by another, which supplies
  # nothing but the source's own configuration.
  # read by another node: null, or { __reader; }, the reading module's arguments, where the source is configless
  lateral = args: args == null || args ? __reader;
  formalsOf = v: if lib.isFunction v then lib.functionArgs v else { };
  readsOf = v: builtins.filter (a: attributes ? ${a}) (builtins.attrNames (formalsOf v));
  apply =
    key: name: args: c:
    let
      formals = formalsOf c.value;
      required = builtins.filter (a: !formals.${a}) (builtins.attrNames formals);
      reads = readsOf c.value;
      # evaluated as the entity it was emitted for: the node's, or a user's that provides it to this host
      context = contextOf c.at;
      elsewhere = lateral args;
      # A scope with no configuration has none to give, and says so where the value reads it, whoever asks. What else a class
      # module is given comes from the reader, but for the entities: those are the scope's own
      reader =
        removeAttrs (if elsewhere then args.__reader or { } else args) entityKinds
        // lib.genAttrs configArgs (
          a: throw "${emitted} reads `${a}`, but a ${nodes.${key}.kind} scope has no config of its own"
        );
      supplied =
        if configless key then { inherit lib; } // reader else if elsewhere then { inherit lib; } // producerArgs key else args;
      emitted = "den: den.attributes.${name} (emitted by ${c.where})";
      unbound = builtins.filter (a: builtins.elem a entityKinds && !(context ? ${a})) required;
      missing = builtins.filter (
        a: !(builtins.elem a entityKinds) && !(builtins.elem a reads) && !(supplied ? ${a})
      ) required;
      result =
        if !(lib.isFunction c.value) then
          c.value
        else if elsewhere && reads != [ ] then
          throw "${emitted} takes den.attributes.${builtins.head reads} as an argument. A Den attribute value can't read another Den attribute. Read both where they're consumed."
        else if unbound != [ ] then
          throw "${emitted} needs '${builtins.head unbound}', which isn't bound there"
        else if missing != [ ] then
          throw "${emitted} reads '${builtins.head missing}', ${
            if elsewhere then
              "and it is read from another scope, where no module system supplies it"
            else
              "which nothing supplies there"
          }"
        else
          c.value (
            builtins.intersectAttrs formals (
              supplied // context // lib.genAttrs reads (a: readPipe.read a key args)
            )
          );
    in
    let
      checkedValues = map (checked name c.where) (lib.toList result);
    in
    if elsewhere && attributes.${name}.type != null && !(formals ? config) then
      builtins.seq (builtins.all (v: builtins.seq v true) checkedValues) checkedValues
    else
      checkedValues;
  # a typed attribute's value is merged by its type, at an option path that names where it came from
  checked =
    name: where: value:
    let
      inherit (attributes.${name}) type;
      merged =
        (lib.mergeDefinitions [ "den" "attributes" name where ] type [
          {
            file = where;
            inherit value;
          }
        ]).mergedValue;
    in
    if type == null then
      value
    else
      builtins.addErrorContext "while checking den.attributes.${name} value from ${where}" (
        if builtins.isAttrs merged then
          lib.foldl' (acc: k: builtins.seq merged.${k} acc) merged (builtins.attrNames merged)
        else
          merged
      );
  # values at one node may read each other's attributes there, but not in a circle; a pipe that delivers one under the name of
  # another is such a reading too
  derivedFrom =
    key: name:
    map (a: a.d.payload.pipe.pipeName) (
      builtins.filter (
        a:
        builtins.any (s: s.__pipeStage == "as" && s.targetPipeName == name) a.d.payload.pipe.stages
        && !(builtins.any (s: s.__pipeStage == "to") a.d.payload.pipe.stages)
        && a.d.payload.pipe.pipeName != name
      ) (pipes.${key} or [ ])
    );
  cycleAt =
    key:
    gen.graph.cycleThrough {
      edges = name: lib.unique (lib.concatMap (c: readsOf c.value) contributions.${key}.${name} ++ derivedFrom key name);
    };
  raw =
    key: name: args:
    let
      cycle = if lateral args then null else cycleAt key name;
      edge =
        a: b:
        let
          by = builtins.filter (c: builtins.elem b (readsOf c.value)) contributions.${key}.${a};
        in
        "den.attributes.${a} (${
          if by == [ ] then "delivered by a pipe" else "emitted by ${builtins.concatStringsSep ", " (map (c: c.where) by)}"
        }) takes den.attributes.${b}";
    in
    if cycle != null then
      throw "den: Den attribute values at ${graph.scopeName key} read each other in a cycle: ${builtins.concatStringsSep " → " cycle}; ${
        builtins.concatStringsSep "; " (lib.zipListsWith edge cycle (builtins.tail cycle))
      }"
    else
      lib.concatMap (apply key name args) contributions.${key}.${name};

  # ---- `from`, as gen-graph's declarations
  # a predicate names the entities it reads; it can hold for a node that binds all it requires, the node's own among them
  fits =
    predicate: key:
    let
      formals = lib.functionArgs predicate;
      required = builtins.filter (a: !formals.${a}) (builtins.attrNames formals);
    in
    builtins.all (a: contextOf key ? ${a}) required && builtins.elem nodes.${key}.kind required;
  holds = predicate: key: fits predicate key && predicate (contextOf key);
  firing =
    entry: source:
    let
      accepts = if fits entry.pushed source then entry.pushed (contextOf source) else null;
    in
    if accepts == null then null else holds accepts;
  mapping = transform: key: transform (contextOf key);
  entriesFor =
    name: key:
    builtins.filter (e: e != null) (
      map (e: if lib.isFunction e then e (contextOf key) else e) (
        attributes.${name}.from.${nodes.${key}.kind} or [ ]
      )
    );
  declaration =
    name: key: entry:
    let
      parentKind = if nodes.${key}.parent == null then null else nodes.${nodes.${key}.parent}.kind;
    in
    if entry == "members" then
      { expose = true; }
    else if entry != null && entry == parentKind then
      { "inherit" = true; }
    else if builtins.isAttrs entry && entry ? pushed then
      {
        push = {
          fire = firing entry;
          transform = if entry ? transform then mapping entry.transform else null;
        };
      }
    else if builtins.isAttrs entry && entry ? peers then
      {
        pull = {
          group = "peers";
          accepts = holds entry.peers;
        };
      }
    else if builtins.isAttrs entry && entry ? all then
      {
        pull = {
          group = "all";
          accepts = holds entry.all;
        };
      }
    else if builtins.isAttrs entry && entry ? transform then
      { transform = mapping entry.transform; }
    else
      throw "den: den.attributes.${name}.from.${nodes.${key}.kind}: ${
        lib.generators.toPretty { multiline = false; } entry
      } is no entry; use \"members\", ${
        if parentKind == null then "" else "\"${parentKind}\", "
      }{ peers }, { all }, { pushed } or { transform }";
  accessor = {
    nodes = keys;
    nameOf = key: scopeNames.${key};
    lessThan = a: b: scopeNames.${a} < scopeNames.${b};
    parent = key: nodes.${key}.parent;
    group =
      key:
      if graph ? peerGroup && graph.peerGroup key != null then
        graph.peerGroup key
      else if nodes.${key}.parent == null then
        "system/${toString nodes.${key}.system}"
      else
        nodes.${key}.parent;
    decls = name: key: map (declaration name key) (entriesFor name key);
    # every push any reader declares, read at its source
    emits =
      name:
      lib.concatMap (
        key:
        map (e: { fire = firing e; }) (
          builtins.filter (e: builtins.isAttrs e && e ? pushed) (entriesFor name key)
        )
      ) keys;
    present = key: name: contributions.${key}.${name} != [ ];
    inherit raw;
    inheritArgs =
      key: args: args // lib.optionalAttrs (configOf key != null) { config = configOf key; };
  };
  relation = lib.genAttrs names (gen.graph.orderedContributions accessor);
  # The receiver checks concrete emits. A value asking for module arguments waits for a reader.
  typed = builtins.filter (n: attributes.${n}.type != null) names;
  validateAt =
    key:
    if typed == [ ] then true else
    let
      inspect =
        name: c:
        let
          scope = contextOf c.at // {
            inherit lib;
          };
        in
        if !(builtins.all (n: scope ? ${n}) (builtins.attrNames (formalsOf c.value))) then
          true
        else
          builtins.all (v: builtins.seq v true) (apply key name { inherit lib; } c);
    in
    builtins.all (n: builtins.all (inspect n) contributions.${key}.${n}) typed;
  readPipe = import ./policy-pipes.nix {
    inherit checked configOf configless;
    emits = key: name: contributions.${key}.${name} != [ ];
    exposedValues =
      key: name:
      lib.concatLists (
        lib.imap0 (
          i: c:
          let
            values =
              if builtins.isList c.value then
                lib.concatMap (v: apply key name null (c // { value = v; })) c.value
              else
                apply key name null c;
          in
          lib.imap0 (
            j: value:
            {
              inherit key value;
            }
            // lib.optionalAttrs (!c.anonymous) {
              origin = builtins.toJSON [
                key
                name
                i
                j
              ];
            }
          ) values
        ) contributions.${key}.${name}
      );
    inherit
      lib
      gen
      accessor
      holds
      graph
      pipes
      bindings
      relation
      ;
  };
in
{
  inherit relation validateAt typed;
  # the arguments a class module at `key` receives, one per declared attribute
  argsAt = key: args: lib.genAttrs names (name: readPipe.read name key args);
  inherit (readPipe) atAspect;
  inherit carrier;
}
