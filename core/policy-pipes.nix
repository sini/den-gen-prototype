{
  lib,
  gen,
  accessor,
  holds,
  graph,
  pipes,
  bindings,
  relation,
  checked,
  # whether anything at a node emits the attribute
  emits,
  exposedValues,
  configOf,
  configless,
}:
let
  inherit (graph) nodes keys contextOf;
  inherit (gen) scope;
  names = builtins.attrNames relation;
  # by name, each name read once
  ordered = lib.concatLists (builtins.attrValues (builtins.groupBy accessor.nameOf keys));
  below = builtins.groupBy (k: nodes.${k}.parent) (builtins.filter (k: nodes.${k}.parent != null) ordered);
  childrenOf = key: below.${key} or [ ];
  has = stage: builtins.any (s: s.__pipeStage == stage);
  calls = key: map (a: a.d.payload.pipe // { inherit (a.row) served; }) (pipes.${key} or [ ]);
  byName = builtins.mapAttrs (key: _: builtins.groupBy (p: p.pipeName) (calls key)) pipes;
  callsOn = name: key: byName.${key}.${name} or [ ];
  requests = name: key: map (p: p.stages) (callsOn name key);
  served =
    name: key: value:
    builtins.seq (builtins.all (p: p.served) (callsOn name key)) value;
  tag = key: value: { inherit key value; };
  raw =
    name: key: args:
    map (tag key) (accessor.raw key name args);
  # The positions as a scope graph, containment its one edge, in name order. What a node says, and what it sends up, is one
  # attribute of that node each: read once, and only where somebody asks it.
  walk =
    scope.eval { }
      (
        builtins.listToAttrs (
          lib.concatMap (name: [
            (lib.nameValuePair "up:${name}" (exposed name))
            (lib.nameValuePair "said:${name}" (self: key: raw name key null ++ heard name self key))
          ]) names
        )
        // { children = _: _: { }; marks = _: _: [ ]; }
      )
      (scope.mkRoots {
        parentGraph = scope.graph.overlays (
          map scope.graph.node ordered
          ++ map (k: scope.graph.edge { from = k; to = nodes.${k}.parent; }) (builtins.filter (k: nodes ? ${toString nodes.${k}.parent}) ordered)
        );
      });
  # what the children of a node sent up, in order
  heard = name: scope.collectionAttr { } (_: childrenOf) (self: k: self.get k "up:${name}");
  said = name: self: k: self.get k "said:${name}";
  # a reader's own values, made with what its module system gives it, and what came up to it
  base = name: key: args: raw name key args ++ heard name walk key;
  allowed =
    name: key:
    let
      node = nodes.${key};
      local = bindings.${node.parent} or { };
      grants =
        n:
        let
          claim = local.${n};
        in
        lib.hasPrefix "den:expose:" n
        && (!(claim ? users) || builtins.elem node.name claim.users)
        && (!(claim ? attributes) || builtins.elem name claim.attributes);
    in
    node.kind == "user" && node.parent != null && builtins.any grants (builtins.attrNames local);
  # who sends an attribute to others, found once
  casting = lib.genAttrs names (
    name: builtins.seq (graph.unheard.sent or null) (scope.collect { } (_: k: lib.optional (builtins.any (has "broadcast") (requests name k)) k) walk)
  );
  exposed =
    name: self: key:
    let
      sends = builtins.filter (has "expose") (requests name key);
      # what its own children handed it goes on with what it says itself
      values = exposedValues key name ++ heard name self key;
      # An origin arrives once. The positions belong to this settled producer list: filters keep them, new values do not.
      once =
        xs:
        map (e: e.x)
          (gen.graph.expandPreorder { } { roots = lib.imap0 (i: x: { inherit x; key = x.origin or (toString i); }) xs; key = e: e.key; edges = _: [ ]; }).nodes;
      send =
        stages:
        if has "collect" stages || has "collectAll" stages then
          throw "den: `${
            if has "collect" stages then "pipe.collect" else "pipe.collectAll"
          }` in a pipe that exposes ${name}"
        else
          let
            sent = apply name key values (builtins.filter (s: s.__pipeStage != "withProvenance") stages);
          in
          # Beside a stage that makes a value, none keeps its origin.
          if builtins.all (s: builtins.elem s.__pipeStage [ "filter" "expose" "withProvenance" ]) stages then sent
          else map (x: removeAttrs x [ "origin" ]) sent;
    in
    once (
      lib.optionals (allowed name key && !(builtins.any (s: builtins.length s == 1) sends)) values
      ++ lib.concatMap (s: served name key (send s)) sends
    );
  apply =
    name: key: initial: stages:
    let
      seed = tag key;
      step =
        xs: s:
        let
          kind = s.__pipeStage;
          accepts =
            k: k != key && (kind == "collectAll" || accessor.group k == accessor.group key) && holds s.fn k;
        in
        if kind == "collect" || kind == "collectAll" then
          # a lateral read stops at raw source values and their exposed children
          xs ++ builtins.seq (graph.unheard.collected or null) (scope.collect { filter = n: accepts n.id; } (said name) walk)
        else if kind == "withProvenance" then
          map (
            x:
            seed {
              inherit (x) value;
              source = contextOf x.key;
            }
          ) xs
        else if kind == "filter" then
          builtins.filter (x: s.fn x.value) xs
        else if kind == "transform" then
          map (x: {
            inherit (x) key;
            value = s.fn x.value;
          }) xs
        else if kind == "append" then
          xs ++ [ (seed s.value) ]
        else if kind == "fold" then
          [ (seed (builtins.foldl' (a: x: s.fn a x.value) s.init xs)) ]
        else if kind == "for" then
          map seed (s.fn (map (x: x.value) xs))
        else if
          builtins.elem kind [
            "expose"
            "as"
            "broadcast"
            "to"
          ]
        then
          xs
        else
          throw "den: pipe.${kind} on ${name} needs a receiving scope";
    in
    builtins.foldl' step initial stages;
  derive =
    name: key: args: p:
    let
      result = builtins.seq p.served (
        apply p.pipeName key (base p.pipeName key args) p.stages
      );
      where = "pipe.as from ${p.pipeName} at ${graph.scopeName key}";
    in
    if name == p.pipeName then result else map (x: x // { value = checked name where x.value; }) result;
  named = key: name: callsOn name key != [ ];
  # the nearest scope above that has a pipe on the attribute
  speaker =
    name: key:
    let
      above = nodes.${key}.parent;
    in
    if above == null then null else scope.inherit' { } (n: if named n.id name then n.id else null) walk above;
  read =
    name: key: args:
    let
      own = requests name key;
      inputs = builtins.filter (s: !(has "expose" s || has "as" s || has "to" s)) own;
      singular = builtins.filter (has "for") inputs;
      runs =
        if builtins.length singular > 1 then
          throw "den: multiple pipe.for on '${name}' in scope '${graph.scopeName key}'"
        else if singular == [ ] then
          inputs
        else
          singular;
      initial = base name key args;
      incoming = lib.concatMap (
        k:
        if k == key then
          [ ]
        else
          lib.concatMap (
            s:
            lib.optionals (builtins.any (x: x.__pipeStage == "broadcast" && holds x.fn key) s) (
              served name k (apply name k (raw name k (if configless k then { __reader = args; } else null)) s)
            )
          ) (requests name k)
      ) casting.${name};
      renames = lib.concatMap (
        p:
        lib.optionals
          (
            !(has "to" p.stages) && builtins.any (s: s.__pipeStage == "as" && s.targetPipeName == name) p.stages
          )
          (
            if p.pipeName == name then
              throw "den: pipe.as targets its own pipe '${name}'"
            else
              derive name key args p
          )
      ) (calls key);
      plain =
        if runs == [ ] then
          map (tag key) (relation.${name}.${key}.read args)
          ++ heard name walk key
        else
          lib.concatMap (apply name key initial) runs;
    in
    # Where nothing says anything of an attribute, the nearest scope above that has a pipe on it is heard.
    if !(emits key name) && !(named key name) && plain == [ ] && renames == [ ] && incoming == [ ] && speaker name key != null then
      let
        above = speaker name key;
        config = configOf above;
      in
      read name above (if config == null || graph.opened key && nodes.${key}.row == above then args else args // { inherit config; })
    else
      served name key (map (x: x.value) (plain ++ renames ++ incoming));
  atAspect =
    key: position: args: name: fallback:
    let
      targets =
        p:
        let
          rename = lib.findFirst (s: s.__pipeStage == "as") null p.stages;
          into = if rename == null then p.pipeName else rename.targetPipeName;
          match = a: (a.key or (gen.aspects.aspectKey a)) == position;
        in
        into == name && builtins.any (s: s.__pipeStage == "to" && builtins.any match s.aspects) p.stages;
      chosen = builtins.filter targets (calls key);
      feed = p: derive name key args p;
    in
    if chosen == [ ] then fallback else map (x: x.value) (lib.concatMap feed chosen);
in
{
  inherit read atAspect named;
}
