# excludes.nix: an exclude that stands on a host, a kind or the root.
#
# WHAT IT DOES. The excluded aspect is gone from the entity it stands on and from everything contained there, whichever
# route brings it, and hasAspect says false there. What only it led to goes with it; what another route also reaches
# stays. The order of any list changes nothing.
#
# HOW. The place is the top of what it covers, so no route has to be followed: the excluded aspect itself is made
# conditional, once, on not being below the place. Gen decides that condition wherever the aspect is reached, lists it as
# declined there, and builds nothing that stands behind it. Delivery, order and hasAspect read that one decision.
#   a function      its own condition, and the place's
#   a plain aspect  keeps its place, its key and its nested aspects, and includes only `x#gate`, a guard over its
#                   content. What a guard cannot hold (attribute data, an include written in place) stands in nodes
#                   of its own behind it, `x#body` and `x#<position>`
# A battery CALL has no declared aspect to make conditional: cuts.nix cuts it from what an entity reaches, at every place.
#
# Cuts within a role travel on the reached paths in cuts.nix. Function-result exclusions still need a known position.
#
# COST. The kernel reads this file only where something says `excludes`.
{
  lib,
  gen,
  cnf,
  # the evaluated aspects, which the configuration also reads, and gen-aspects' `projectionFacts` of them
  tree,
  facts,
  # a tree made from it -> its facts, and every aspect as it is written, by key
  factsOf ? gen.aspects.projectionFacts cnf,
  entries ? facts.references.registry.entries,
  # what an aspect's own content is made of: the names of classes, and of attributes
  classNames,
  attributeNames,
  # what entities and kinds say, and only where they say something: { name; excludes; } with
  #   { key; kind; }   on one host or home
  #   { kinds; }       on every entity of these kinds: a kind, or all of them for the root
  #   and { below = true; } beside it on what another entity contains: refused, but for a battery call
  stated,
  # the entities nothing contains, as { key; kind; }
  tops,
  # kind -> its entities, by key
  entitiesOf,
  # node of the projection -> the entity whose content it holds
  entityAt,
  # aspect key -> what a function that configures a top gives there
  ownResults,
  # aspect key -> the entities configured by it, as { key; kind; top; }
  owners,
  # entity -> itself and what it contains (contained.nix)
  contained,
  label,
  # cuts.nix
  cutsWith,
}:
let
  inherit (gen) aspects;
  resolve = gen.prelude.identifierOf facts.references.options facts.references.registry;
  cuts = cutsWith {
    inherit lib gen;
    coveredAt = node: coveredCalls.${entityAt node} or [ ];
    excluders = lib.genAttrs (builtins.filter (id:
      let v = after.nodeData.${id}; in !(aspects.isGuardLeaf v) && v.excludes or [] != []
    ) after.nodes) (_: true);
  };
  who = import ./occurrence.nix { inherit lib gen; };
  # What an exclude names, as it is looked for where it stands: a changed copy of an aspect and what a call of it gives have no name in the tree,
  # and a function or a policy may bring one
  callsIn = refs: builtins.filter (c: c != null) (map who.named refs);
  callsOf = v: if aspects.isGuardLeaf v then [ ] else callsIn (v.excludes or [ ]);
  # what an `excludes` names besides battery calls
  named = builtins.filter (ref: let o = who.named ref; k = who.declared o; in o == null || k != null && k == keyIn ref);
  # entity -> the calls excluded on it as a whole: by its own aspect, by its declaration, or by its kind
  coveredCalls = builtins.mapAttrs (_: rs: lib.unique (builtins.concatMap (r: r.calls) rs)) (
    builtins.groupBy (r: r.at) (
      builtins.concatMap (r: map (at: { inherit at; inherit (r) calls; }) contained.${r.key}) (
        builtins.filter (r: r.calls != [ ]) (
          builtins.concatMap (k: map (o: { inherit (o) key; calls = callsOf entries.${k}; }) owners.${k}) (
            builtins.filter (k: entries ? ${k}) (builtins.attrNames owners)
          )
          ++ builtins.concatMap (map (o: { inherit (o.owner) key; calls = callsIn (o.result.excludes or [ ]); })) (
            builtins.attrValues ownResults
          )
          ++ builtins.concatMap (
            w: map (key: { inherit key; calls = callsIn w.excludes; }) (if w ? kinds then builtins.concatMap entitiesOf w.kinds else [ w.key ])
          ) stated
        )
      )
    )
  );
  inherit (import ./call-cut.nix { inherit lib gen; }) unfound;
  # the aspect a reference names, by key, or null where it names no declared one: an aspect written in place, whatever its
  # name. Den excludes nothing then; here it is told
  keyOf =
    where: ref:
    if (import ./policy-origin.nix).isChannel ref then null
    else if builtins.isAttrs ref && ref.__isPolicy or false then
      throw "den: ${where}: it names the policy `${ref.name or "?"}`; an exclude of a policy is not supported yet"
    else if aspects.isGuardLeaf ref then
      if entries ? ${aspects.aspectKey ref} then aspects.aspectKey ref else null
    else if builtins.isAttrs ref && ref ? key then
      resolve "den: ${where}" ref
    else if builtins.isAttrs ref && ref ? __functor then
      throw "den: ${where}: it names a battery that is a function (such as `den.batteries.unfree`); an exclude of what such a battery gives is not supported yet"
    else
      let why = unfound where ref; in if why == [ ] then null else throw (builtins.head why);

  # ---- what says an exclude in a place that is not a top. Each is refused where it is reached and nowhere else, so an entity
  # that does not reach it builds: node id -> why
  unplaced =
    let
      later = "is not supported yet; put it on the host, a kind or the root";
      written = key: "den.${if key == "den:default" then "default" else "aspects.${key}"}";
      isTopOnly = key: owners ? ${key} && builtins.all (o: o.top) owners.${key};
      position = key: if owners ? ${key} then "a user" else "a role";
      subtree = key: lib.findFirst (c: (c.scope or null) != "global") null (handlersOf key);
    in
    lib.listToAttrs (
      map (key: lib.nameValuePair facts.nodeIdOf.${key} "${written key}.excludes: an exclude on ${position key} ${later}") (
        builtins.filter (k: !(isTopOnly k) && !(builtins.all (r: r ? key && r ? id_hash) (named entries.${k}.excludes))) excluding
      )
      ++ map (key: lib.nameValuePair facts.nodeIdOf.${key} "${written key}.meta.handleWith is no longer supported") (
        builtins.filter (k: !(aspects.isGuardLeaf entries.${k}) && entries.${k} ? meta.handleWith) (builtins.attrNames entries)
      )
      ++ lib.concatMap (
        key:
        let
          c = subtree key;
          type = c.type or "a handler";
          at = lib.nameValuePair facts.nodeIdOf.${key};
        in
        if c != null then
          [ (at "${written key}.meta.denConstraints: `${type}` covers what the aspect includes, a position inside the graph, and that is not supported yet. On a host's or a home's own aspect, `${type}.global` covers the whole entity") ]
        else if !(isTopOnly key) then
          [ (at "${written key}.meta.denConstraints: `${(builtins.head (handlersOf key)).type}.global` on ${position key} depends on where that aspect is reached, and that ${later}") ]
        else
          [ ]
      ) handling
      ++ map (id: lib.nameValuePair id (if facts.nodeData.${id} ? meta.handleWith then "inline aspect `${id}`.meta.handleWith is no longer supported" else "`${id}`, an aspect written in an includes list, has `excludes` or `meta.handleWith`: a position inside the graph, and that ${later}")) stray
    );
  placeable = key: !(unplaced ? ${facts.nodeIdOf.${key}});

  # ---- a host's or a home's own aspect that is a function, applied to that entity before the graph is built
  # (`ownResults`: aspect key -> [ { owner; result; } ])
  ownFunctions = builtins.filter (k: builtins.any (o: named (o.result.excludes or [ ]) != [ ]) ownResults.${k}) (builtins.attrNames ownResults);
  ofFunction =
    key:
    builtins.concatMap (
      o:
      map (ref: {
        key = keyOf "den.aspects.${key}.excludes" ref;
        at = [ o.owner ];
      }) (named (o.result.excludes or [ ]))
    ) ownResults.${key};

  # ---- the excludes written on aspects: only a host's or a home's own aspect is a top
  excluding = builtins.filter (k: !(aspects.isGuardLeaf entries.${k}) && named (entries.${k}.excludes or [ ]) != [ ]) (
    builtins.attrNames entries
  );
  onAspect =
    key:
    map (ref: {
      key = keyOf "den.${if key == "den:default" then "default" else "aspects.${key}"}.excludes" ref;
      at = owners.${key};
    }) (named entries.${key}.excludes);
  # ---- `meta.denConstraints`: a constraint's `.global` form reaches all of the entity that registers it, which on a host's or
  # a home's own aspect is a top; every other form covers what the aspect includes
  handling = builtins.filter (k: !(aspects.isGuardLeaf entries.${k}) && handlersOf k != [ ]) (builtins.attrNames entries);
  # Den's constraint record names its aspect by the path it renders; this kernel's own keeps the value
  refOf =
    where: c:
    if c ? ref then keyOf where c.ref else if entries ? ${c.identity} then c.identity else null;
  replacementOf = r: r.replacement or (r.getReplacement null);
  handlersOf = k: let h = entries.${k}.meta.denConstraints or null; in if h == null then [ ] else lib.toList h;
  handled =
    key:
    let
      own = owners.${key};
      where = "den.aspects.${key}.meta.denConstraints";
    in
    lib.concatMap (
      c:
      if c.type == "filter" then
        map (k: { key = k; at = own; }) (
          builtins.filter (k: k != key && !(lib.hasPrefix "den:" k) && !(lib.hasInfix "#" k) && !(c.predicate entries.${k})) (builtins.attrNames entries)
        )
      else
        [
          (
            { key = refOf where c; at = own; } // lib.optionalAttrs (c.type == "substitute") { replacement = replacementOf c; }
          )
        ]
    ) (handlersOf key);
  # an aspect written in an includes list has no key of its own and stands where it is written
  stray = builtins.filter (
    id:
    let v = facts.nodeData.${id}; in
    !(entries ? ${id}) && !(aspects.isGuardLeaf v) && (builtins.any (r: !(r ? key && r ? id_hash)) (named (v.excludes or [])) || v ? meta.handleWith || v.meta.denConstraints or null != null)
  ) facts.nodes;
  rows = lib.concatMap covered (
    builtins.concatMap onAspect (builtins.filter (k: owners ? ${k} && placeable k) excluding)
    ++ builtins.concatMap ofFunction ownFunctions
    ++ builtins.concatMap handled (builtins.filter placeable handling)
    ++ builtins.concatMap (
      w:
      if w.below or false && named w.excludes != [ ] then
        throw "den: ${w.name}: an exclude on what a host contains is not supported yet; put it on the host, its kind or the root"
      else
        map (ref: {
          key = keyOf w.name ref;
          at = if w ? kinds then map (kind: { inherit kind; }) w.kinds else [ w ];
        }) (named w.excludes)
    ) stated
  );
  # an exclude covers the aspects nested in the one it names, as Den's does
  covered = r: lib.optionals (r.key != null) (map (key: r // { inherit key; }) (
    builtins.filter (k: k == r.key || lib.hasPrefix "${r.key}/" k) (builtins.attrNames entries)
  ));
  byKey = builtins.mapAttrs (_: rs: lib.unique (builtins.concatMap (r: map (t: { inherit (t) kind; key = t.key or null; }) r.at) rs)) (
    builtins.groupBy (r: r.key) rows
  );
  excluded = builtins.attrNames byKey;
  placed = t: if (t.key or null) == null then aspects.pred.has t.kind else aspects.pred.eq [ t.kind "denKey" ] t.key;
  # what a `substitute` puts there instead, by the aspect it replaces
  substitutes = builtins.mapAttrs (_: rs: lib.concatMap (r: lib.optional (r ? replacement) r) rs) (builtins.groupBy (r: r.key) rows);
  # not below any place that excludes it. A record carries its entity's key (`denKey`), whatever its fields say.
  allowed =
    key:
    aspects.pred.not (
      aspects.pred.any (
        map placed byKey.${key}
      )
    );

  # ---- a plain aspect behind its gate
  # (a function defined at several places is a guard of several parts, and is gated whole)
  isCarrier = k: entries.${k} ? fragments || (aspects.isGuardLeaf entries.${k} && substitutes.${k} != [ ]);
  isFunction = k: aspects.isGuardLeaf entries.${k} && !(isCarrier k);
  plain = builtins.filter (k: !(isFunction k) || substitutes.${k} != [ ]) excluded;
  gateOf = key: "${key}#gate";
  bodyOf = key: "${key}#body";
  # an added aspect's name is one segment of its path
  local = name: aspects.pathKey [ name ];
  gates =
    (gen.merge.evalModuleTree { } [
      { options.aspects = (aspects.mkAspectSchema cnf).mkAspectOption { }; }
      {
        aspects =
          lib.genAttrs' plain (
            k: lib.nameValuePair (gateOf k) (aspects.guard (allowed k) (inline.${k} or { includes = [ (local (bodyOf k)) ]; }))
          )
          // lib.listToAttrs (lib.concatMap (k: lib.imap0 (i: r: lib.nameValuePair "${k}#sub${toString i}" (
            aspects.guard (aspects.pred.any (map placed r.at)) { includes = [ (replacing k r.replacement) ]; }
          )) substitutes.${k}) plain)
          // {
            "den:shell" = { };
          };
      }
    ]).config.aspects;
  keyIn = v: if aspects.isGuardLeaf v then aspects.aspectKey v else v.key or null;
  inPlace = v: builtins.isAttrs v && keyIn v != null && !(entries ? ${keyIn v});
  # content a guard can hold as it is, which saves a node: classes, and includes that name aspects (a policy is code)
  inline = lib.genAttrs (builtins.filter (
    k:
    !(isCarrier k)
    && !(builtins.any (v: inPlace v || v.__includeElement or false) entries.${k}.includes)
    && !(builtins.any (n: entries.${k}.${n} != gates."den:shell".${n}) attributeNames)
  ) plain) (
    k:
    lib.filterAttrs (_: v: v != null) (lib.getAttrs classNames entries.${k})
    // {
      includes = map (v: if builtins.isAttrs v && keyIn v != null then keyIn v else v) entries.${k}.includes;
    }
  );
  isNested = v: builtins.isAttrs v && v ? key && v ? id_hash;
  # what x held, as nodes: `x#body`, and one for each include written in place, which belongs to the list it stands in
  contentOf =
    k:
    if inline ? ${k} then { } else if isCarrier k then { ${bodyOf k} = entries.${k}; } else
    let
      x = entries.${k};
      placed = lib.imap0 (i: v: { name = "${k}#${toString i}"; value = v; }) x.includes;
    in
    lib.listToAttrs (builtins.filter (p: inPlace p.value) placed)
    // {
      ${bodyOf k} = lib.filterAttrs (_: v: !(isNested v)) x // {
        includes = map (p: if inPlace p.value then local p.name else p.value) placed;
      };
    };
  # where only battery calls are excluded no aspect is gated, and the declared tree and its facts stand
  gated =
    if excluded == [ ] then tree else
    lib.updateManyAttrsByPath (map (k: {
      path = aspects.parsePath k;
      update =
        x:
        (if isCarrier k then gates."den:shell" // { inherit (x) meta; key = k; } else x)
        // lib.genAttrs (classNames ++ attributeNames) (n: gates."den:shell".${n})
        // {
          includes = [ (local (gateOf k)) ] ++ lib.imap0 (i: _: local "${k}#sub${toString i}") substitutes.${k};
        };
    }) plain ++ map (k: {
      path = aspects.parsePath k;
      update = x: x // { condition = aspects.pred.all [ x.condition (allowed k) ]; };
    }) (builtins.filter isFunction excluded)) tree
    // removeAttrs gates [ "den:shell" ]
    // lib.foldl' (acc: k: acc // contentOf k) { } plain;
  names = lib.listToAttrs (lib.concatMap (k: map (n: lib.nameValuePair (local n) k) ([ (gateOf k) ] ++ builtins.attrNames (contentOf k))) plain);
  # the node that carries an excluded aspect's content
  replacing =
    key: ref:
    let
      by = keyOf "a replacement" ref;
    in
    if by != null then
      by
    else
      throw "den: `${key}` is substituted by an aspect written in place; that is not supported yet; declare it under den.aspects";
  nodeOf = key: if isFunction key && !(isCarrier key) then key else local (gateOf key);
  after = if excluded == [ ] then facts else factsOf gated;
  # entity -> the aspects excluded at it
  goneAt = builtins.mapAttrs (_: rs: lib.genAttrs (map (r: facts.nodeIdOf.${r.key}) rs) (_: true)) (
    builtins.groupBy (r: r.at) (
      builtins.concatMap (
        key:
        builtins.concatMap (
          t: map (at: { inherit at key; }) contained.${t.key}
        ) (builtins.concatMap (t: if t.key == null then builtins.filter (o: o.kind == t.kind) tops else [ t ]) byKey.${key})
      ) excluded
    )
  );
  # an aspect whose exclude covers the entity it configures, reached somewhere else: its exclude would stand on a role there.
  # Asked of what the entity reaches in the end, so an include in a function's result is seen as any other
  placed' = lib.genAttrs (builtins.filter (k: owners ? ${k} && placeable k) (excluding ++ handling ++ ownFunctions)) (
    k: lib.genAttrs (builtins.concatMap (o: contained.${o.key}) owners.${k}) (_: true)
  );
  refusalAt =
    # `rowOf node`: Gen's relation as it is read for that entity
    rowOf: node: items:
    let
      at = lib.removePrefix "provided-" node;
      ids = lib.genAttrs (builtins.concatMap (
        i:
        let
          id = i.eid.id or i.eid;
        in
        lib.optionals (id != null) ((rowOf node).instantiates.${id} or [ id ])
      ) (builtins.attrValues items)) (_: true);
      unplacedHere = lib.findFirst (id: ids ? ${id}) null (builtins.attrNames unplaced);
      elsewhere = lib.findFirst (k: !(placed'.${k} ? ${at}) && ids ? ${facts.nodeIdOf.${k}}) null (builtins.attrNames placed');
    in
    if unplaced == { } && placed' == { } then
      null
    else if unplacedHere != null then
      "den: ${unplaced.${unplacedHere}} (${label at} reaches it)"
    else if elsewhere != null then
      "den: den.aspects.${elsewhere} says what is excluded, and ${label at} includes it: there its exclude would stand on a role, which is not supported yet; put it on the host's declaration, a kind or the root"
    else
      null;
in
{
  inherit refusalAt;
  # the battery calls excluded on an entity as a whole
  callsAt = key: coveredCalls.${key} or [ ];
  inherit (cuts) cut;
  # the projection, refusing at each entity that reaches an aspect whose exclude it cannot place
  guarded =
    rowOf: p:
    if placed' == { } && unplaced == { } then
      p
    else
      let
        refusal =
          node:
          let
            message = refusalAt rowOf node p.contentGraph.${node}.items;
          in
          v: if message == null then v else throw message;
      in
      p
      // {
        # on each module, so that only the entity's own evaluation refuses, and another's does not
        nodes = builtins.mapAttrs (
          node: entry: entry // { classes = builtins.mapAttrs (_: map (refusal node)) entry.classes; }
        ) p.nodes;
        contentGraph = builtins.mapAttrs refusal p.contentGraph;
      };
  # whether an aspect, by key, is excluded at a node
  # entity -> the nodes of the aspects excluded at it
  goneFrom = key: builtins.attrNames (goneAt.${key} or { });
  # aspect key -> the places it must not be below, for each that something excludes
  conditions = { aspects = byKey; calls = coveredCalls; };
  isGone = node: key: goneAt.${lib.removePrefix "provided-" node} or { } ? ${facts.nodeIdOf.${key} or ""};
  tree = gated;
  facts = after;
  # aspect key -> the key of the node that holds its content
  contentKey = key: if byKey ? ${key} then nodeOf key else key;
  # aspect key -> where the graph holds the content of a plain aspect that something excludes: behind a condition (`gate`), or
  # in a node of its own behind one
  heldAt = key: if !(byKey ? ${key}) || isFunction key then null else { gate = inline ? ${key}; key = local ((if inline ? ${key} then gateOf else bodyOf) key); };
  # what an aspect includes as an entity reads it, before any condition is decided: nothing that is excluded there
  includesAt =
    at:
    let
      gone = goneAt.${at} or { };
      calls = who.telling (coveredCalls.${at} or [ ]);
    in
    if gone == { } && calls == [ ] then
      id: after.includesOf.${id} or [ ]
    else
      id: builtins.filter (a: !(gone ? ${a}) && !(who.takes calls (after.nodeData.${a} or null))) (after.includesOf.${id} or [ ]);
  # a node added here for a part written in place -> that part's own node
  declaredOf =
    let
      byPlace = lib.listToAttrs (map (id: lib.nameValuePair (builtins.toJSON (facts.nodeData.${id}.meta.loc or [ ])) id) facts.nodes);
      parts = lib.listToAttrs (
        lib.concatMap (
          k:
          lib.concatLists (
            lib.imap0 (i: v: lib.optional (inPlace v) (lib.nameValuePair (local "${k}#${toString i}") byPlace.${builtins.toJSON (v.meta.loc or [ ])})) entries.${k}.includes
          )
        ) (builtins.filter (k: !(inline ? ${k}) && !(isCarrier k)) plain)
      );
    in
    id: parts.${id} or id;
  # the aspect a node stands for, for a label
  aspectOf = id: if builtins.isString id then names.${id} or id else names.${builtins.head id} or id;
}
