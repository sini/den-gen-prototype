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
  casting = lib.genAttrs (builtins.attrNames relation) (
    name: builtins.filter (k: builtins.any (has "broadcast") (requests name k)) ordered
  );
  exposed =
    name: key:
    let
      sends = builtins.filter (has "expose") (requests name key);
      # what its own children handed it goes on with what it says itself
      values = exposedValues key name ++ lib.concatMap (exposed name) (childrenOf key);
      # The positions belong to this settled producer list. Filters keep them, new values do not.
      once =
        xs:
        let
          indexed = lib.imap0 (i: x: { inherit i x; }) xs;
          first = builtins.listToAttrs (
            lib.concatMap (
              { i, x }:
              lib.optional (x ? origin) (lib.nameValuePair x.origin i)
            ) indexed
          );
        in
        map (v: v.x) (builtins.filter ({ i, x }: !(x ? origin) || first.${x.origin} == i) indexed);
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
  # A lateral read stops at raw source values and their exposed children.
  base =
    name: key: args:
    raw name key args ++ lib.concatMap (exposed name) (childrenOf key);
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
          xs ++ lib.concatMap (k: base name k null) (builtins.filter accepts ordered)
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
  speaker =
    name: key:
    let
      above = nodes.${key}.parent;
    in
    if above == null then null else if named above name then above else speaker name above;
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
          ++ lib.concatMap (exposed name) (childrenOf key)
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
