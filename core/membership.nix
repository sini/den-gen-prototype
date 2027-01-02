# membership.nix: `<entity>.hasAspect <aspect>`, Den's membership reading of the finished graph.
#
# WHAT IT ANSWERS. True when the aspect is in the entity's evaluated subgraph: the nodes the entity contains
# (itself, and for a host its users), each with every aspect its delivery relation reaches. Class content is never
# consulted, so a role that only includes others is present, and an aspect settled on a contained user counts for the
# host. A user is asked about its own node, so it does not see its host's or its sibling's.
#
# THE DELIVERY QUERY is another one, as Den ships it: `hasAspect.forClass <class> <aspect>` and `hasAspect.forAnyClass
# <aspect>` say whether content of the aspect, or of one it includes, lands in the entity's own evaluation in that class.
# A class the entity does not have answers false; attribute data counts under each of the entity's classes. A user's
# content does not count for its host there.
#
# THE TREE: `aspects`, `aspectsForClass` and `allAspects` list what the entity's subgraph holds, each with Den's
# `identity`, `identityKey` and `isNamed`. The list has no promised order.
#
# WHICH GEN FUNCTIONS CARRY IT. No walk is written here:
#   gen-delivery `project`.contentGraph.<node>.items      every item the node reaches, contentless ones included
#   gen-delivery `project`.contentGraph.<node>.undecided  the reaches nothing decided (gen-delivery's `undecidedAt`)
#   gen-aspects  `instancesFor`                              an instance's declaration, and what it applies to
#   A question to the registry reads both for its entity alone, `membershipGraph` and `byNode` (kernel.nix `asGraph`, `rowOf`).
#   gen-aspects  `projectionFacts`.references                an aspect argument, resolved as an `includes` entry is
#   gen-graph    `reachableFrom`                             the entities contained below one, and, for the
#                                                            delivery query, what an item includes
#   gen-aspects  `hasClassContent`                           whether an item has content of a class
#
# A PENDING ANSWER IS NOT FALSE. Where the aspect may stand behind a condition nothing decided, the query refuses by
# name. A refusal inside the graph passes through as it is.
#
# WHERE IT MAY BE ASKED. From module content: the graph is finished before any module is evaluated. Asked while the
# graph is being built (an `includes` list, an aspect function's shape, a condition), the answer depends on itself;
# Nix stops with `infinite recursion`, and the line added here names the question and the reason.
#
# COST. Everything is a thunk of `rowOf` and `projected`, which the kernel holds already. An entity's record holds
# one unevaluated attribute until a module asks.
{
  lib,
  prelude,
  who,
  aspects,
  # the aspects an argument may name; the graph's own facts and projection, and entity -> Gen's relation as it is read for it
  references,
  facts,
  rowOf,
  projected,
  label,
  graph,
  # entity -> its classes, its main one first
  classesOf,
  # entity -> class -> where the content of its evaluation in that class is written: [ { node; classes; data; } ], `data`
  # where that node's attribute data is the entity's too
  landings,
  attributeNames,
  # what each node is called (authored.nix), and a node the excludes added -> the declared one it stands for
  authored ? null,
  declaredOf ? (id: id),
  # whether an entity of a kind is, or contains, the one a node stands for
  isWithin ? (_: _: false),
  # what Den has at every entity: entity -> { kind; name; }, `name` where nobody declared the aspect of its name
  alwaysAt ? { },
  # the entities a function requires, by its registration, where an aspect is defined at several places
  requiredBy ? (_: [ ]),
  # source id -> the name of the entity it stands for, for an applied aspect's `identityKey`
  sourceName,
  # entity -> itself and what it contains, with the nodes that hold what those provide to it (contained.nix)
  contained,
  # whether an aspect, by key, is excluded at a node (excludes.nix)
  isGone ? (_: _: false),
  # an aspect's key -> the key of the node that holds its content (excludes.nix)
  contentKey ? (key: key),
  # class (null: none) -> aspects that meet -> each written in an includes list -> the first of them of the same value
  # (claims.nix)
  unbound ? null,
  sameAmong ? (_: _: { }),
  occurrencesAt ? (_: [ ]),
  checkSettlement ? (_: true),
}:
let
  # An aspect argument, by name or by value. A parametric aspect's value carries its declared path and no key, so it is
  # named by gen-aspects' own rendering of that path (`aspectKey`); any other value by its stamp.
  byIdentity = prelude.identifierOf references.options references.registry;
  # Den also takes a hand-written `{ name; meta.aspect-chain; }`; one that names no aspect is on no entity. The graph is asked
  # by what its nodes are called, and so also finds what a function returned, which has no declaration. An entry of `aspects`
  # is asked for by the identity it was listed with.
  isWritten =
    ref: builtins.isAttrs ref && (ref ? identityKey || builtins.isList (ref.meta.denChain or null)) || builtins.isAttrs ref && !(aspects.isGuardLeaf ref) && !(ref ? key) && ref ? name && (ref ? meta || unbound != null);
  pathOf = ref: if builtins.isList (ref.meta.denChain or null) then ref.meta.denChain else if ref ? identityKey then [ ref.identity ] else (if ref.meta.aspect-chain or null == null then [ ] else ref.meta.aspect-chain) ++ [ ref.name ];
  # What a call gives has no declaration of its own; it is known by the call (call-cut.nix).
  isCall = ref: let o = who.named ref; k = who.declared o; in who.isCall o || k != null && !(ref ? key || ref ? name || facts.nodeIdOf ? ${k});
  resolve =
    door: ref:
    if isCall ref then throw "${door}: what a call gives is asked for with `hasAspect` alone"
    else if !(builtins.isAttrs ref) then
      # an aspect is named by its value, as in Den
      throw "hasAspect: ref must have `name`+`meta` or `__aspectChain` (got ${builtins.typeOf ref})."
    else if isWritten ref then
      authored.byPath.${builtins.toJSON (pathOf ref)} or (aspects.pathKey (pathOf ref))
    else
      byIdentity door (if aspects.isGuardLeaf ref then aspects.aspectKey ref else ref);

  # what an entity's own row says an id applies, or the id
  standsFor = n: id: (rowOf n).instantiates.${id} or [ id ];
  eidOf = i: i.eid.id or i.eid;
  # The declarations an item is, by where it stands. An aspect as it is declared says its key; what a function returned
  # stands under its application. A part written in place is none, and is not asked for its id: which of several equal
  # copies it is depends on who else holds one.
  declaredBy = n: i:
    let e = i.entry; key = e.key or null; in
    (
      if builtins.isAttrs e && builtins.isString key && e ? id_hash then lib.optional (facts.nodeIdOf ? ${key}) facts.nodeIdOf.${key}
      else (rowOf n).instantiates.${i.oid} or [ ]
    )
    ++ lib.optionals (e ? meta.denOf) (let key = who.makerOf (who.of e); in lib.optional (key != null && facts.nodeIdOf ? ${key}) facts.nodeIdOf.${key});

  # One node's reading, shared by every question asked of it.
  at = builtins.mapAttrs (
    n: g:
    let
      behind = builtins.attrValues g.undecided.behind;
    in
    {
      present = lib.genAttrs (lib.concatMap (declaredBy n) (builtins.attrValues g.items)) (_: true);
      # an undecided reach that may lead to `id`: named in what stands behind it, or behind an include nothing can name
      mayHold =
        id:
        id != null && g.undecided.behind ? ${id}
        || builtins.any (b: b.opaque) (behind ++ builtins.attrValues g.undecided.items);
    }
  ) projected.contentGraph;
  # A declared position outside the active containment graph has an empty subtree.
  nodesOf = builtins.mapAttrs (node: _: builtins.filter (k: at ? ${k}) (contained.${node} or [ ])) classesOf;

  listed = n: builtins.seq (checkSettlement n) (occurrencesAt n);
  policyPath = x:
    if x.origin == null then null
    else if x.origin ? path then builtins.concatStringsSep "/" x.origin.path
    else if authored.declared ? ${x.origin.key} then authored.render authored.declared.${x.origin.key}
    else x.origin.key;
  matches = ref: key: x:
    if isCall ref then who.takes [ (who.named ref) ] x.value
    else if isWritten ref then policyPath x == builtins.concatStringsSep "/" (pathOf ref)
    else x.origin.key or null == key || x.value ? meta.denOf && who.makerOf (who.of x.value) == key;
  holds =
    settled: node: ref:
    if isCall ref then
      builtins.any (n: builtins.any (i: who.takes [ (who.named ref) ] i.entry) (builtins.attrValues projected.contentGraph.${n}.items)
        || settled && (builtins.any (matches ref null) (occurrencesAt n) || !(checkSettlement n))) nodesOf.${node}
    else
    let
      key = resolve "den: ${label node}.hasAspect" ref;
      id = facts.nodeIdOf.${contentKey key} or null;
      # where an aspect is excluded it is not there, whatever stands undecided
      nodes = builtins.filter (n: !(isGone n key)) nodesOf.${node};
      open = builtins.filter (n: at.${n}.mayHold id) nodes;
      written = isWritten ref;
    in
    (id != null || written)
    && ((if written then called.${node} ? ${builtins.concatStringsSep "/" (pathOf ref)} else builtins.any (n: at.${n}.present ? ${id}) nodes)
    || (settled && builtins.any (n: builtins.any (matches ref key) (occurrencesAt n)) nodes)
    || (settled && !(builtins.all checkSettlement nodes))
    || (
      open != [ ]
      && throw "den: ${label node}.hasAspect `${key}`: not decided. ${lib.concatMapStringsSep ", " label open} reaches it only behind a condition that nothing decided, and a pending answer is not false."
    ));

  # ---- the delivery query
  # attribute data as the kernel carries it, a declared attribute nobody set included; an applied body's is as written, or the
  # `mkMerge` of an aspect of several definitions
  hasData = v: if builtins.isAttrs v && v ? __denAttribute then v.__denAttribute != [ ] else if builtins.isAttrs v && v._type or null == "merge" then v.contents != [ ] else v != null;
  landsAt = builtins.mapAttrs (
    node: _:
    lib.genAttrs classesOf.${node} (
      class:
      map (
        l:
        let
          inherit (projected.contentGraph.${l.node}) items;
        in
        {
          inherit items;
          inherit (l) node classes;
          lands = builtins.mapAttrs (
            _: i:
            builtins.isAttrs i.entry
            && (
              builtins.any (c: i.entry ? ${c} && aspects.hasClassContent i.entry.${c}) l.classes
              || l.data && builtins.any (n: hasData i.entry.${n} or null) attributeNames
            )
          ) items;
          reach = graph.reachableFrom { edges = k: items.${k}.successors; };
        }
      ) (landings node class)
    )
  ) contained;
  delivered =
    node: class: ref:
    let
      key = resolve "den: ${label node}.hasAspect.forClass" ref;
      id = facts.nodeIdOf.${contentKey key} or null;
      written = isWritten ref;
      wanted = builtins.concatStringsSep "/" (pathOf ref);
      from =
        l:
        let
          paths = authored.ofItems l.items;
        in
        builtins.filter (
          k:
          id != null && builtins.elem id (declaredBy l.node l.items.${k})
          || written && (let e = eidOf l.items.${k}; in e != null && authored.render paths.${e} == wanted)
        ) (builtins.attrNames l.items);
    in
    builtins.elem class classesOf.${node}
    && (id != null || written)
    && builtins.any (l:
      builtins.any (k: l.lands.${k} || builtins.any (x: l.lands.${x}) (l.reach k)) (from l)
      || builtins.any (x: matches ref key x && builtins.any (child:
        builtins.any (c: child.value ? ${c} && aspects.hasClassContent child.value.${c}) l.classes
      ) x.subtree) (listed l.node)
    ) (landsAt.${node}.${class} or [ ]);

  # ---- the tree
  # what an entity's nodes are called, the entities themselves by their kinds
  called = builtins.mapAttrs (
    node: entries: lib.genAttrs (map (n: alwaysAt.${n}.kind) (builtins.filter (n: alwaysAt ? ${n}) nodesOf.${node}) ++ map (e: e.identity) entries) (_: true)
  ) treeOf;
  # Den lists a node once, however many of the entities below bring it
  treeOf = builtins.mapAttrs (
    _: nodes:
    builtins.attrValues (lib.listToAttrs (map (e: lib.nameValuePair e.identityKey e) (lib.concatMap (
      n:
      let
        g = projected.contentGraph.${n};
        eids = builtins.mapAttrs (_: i: i.eid) g.items;
        paths = authored.ofItems g.items;
        # an excluded aspect is listed nowhere, so nothing is compared with it
        same = sameAmong null (
          builtins.filter (e: builtins.isString e && !(isGone n e)) (builtins.attrValues eids)
        );
        node =
          i:
          let
            id = eidOf i;
            declared = if id == null then null else declaredOf (builtins.head (standsFor n id));
            path = if id == null then null else paths.${id};
            named = path != null && authored.isNamed path;
            identity = if path == null then "<anon>" else authored.render path;
            # an excluded aspect's content, where it is not excluded, is listed under its own name (excludes.nix)
            held = if named then contentKey declared else declared;
            formals = if id == null then { } else (rowOf n).vertices.${id}.formals or { };
            applied = id != null && (rowOf n).instantiates ? ${id};
            shell = if applied then authored.shells.${declared} or null else null;
            several = shell != null && builtins.isAttrs shell.functions;
            bound =
              lib.optionalString (foreign != { })
                "/{${builtins.concatStringsSep "," (lib.mapAttrsToList (k: s: "${k}=${sourceName s}") foreign)}}";
            # what it is bound to beside the entity it stands at: a host's function that takes a user stands once for each
            foreign = lib.filterAttrs (k: _: !(isWithin n k)) formals;
            shown = path: rest: rest // {
              name = authored.render [ (lib.last path) ];
              identity = authored.render path;
              identityKey = authored.render path;
              isNamed = authored.isNamed path;
            };
          in
          # a function's own aspect, beside what it returned (authored.nix)
          lib.optional (shell != null) (shown (if several then path else shell.path) references.registry.entries.${declared})
          ++ lib.optionals several (
            lib.mapAttrsToList (_: path: shown path { } // { identityKey = authored.render path + bound; }) (
              lib.filterAttrs (f: at: at != shell.path && builtins.all (n: formals ? ${n}) (requiredBy f)) shell.functions
            )
          )
          ++ lib.optional (!several && (declared == null || !(isOwn declared) && (held == declared || at.${n}.present ? ${held}))) (
            (if held != declared then references.registry.entries.${declared} else if builtins.isAttrs i.entry then i.entry else { })
            // {
              inherit identity;
              identityKey = identity + bound;
              isNamed = named;
            }
          );
      in
      lib.optional (alwaysAt.${n}.name or null != null) rec {
        inherit (alwaysAt.${n}) name;
        identity = name;
        identityKey = name;
        isNamed = true;
        includes = [ ];
        meta.aspect-chain = [ ];
      }
      ++ lib.concatMap node (
        lib.mapAttrsToList (_: ks: g.items.${builtins.head ks}) (
          builtins.groupBy (k: if builtins.isString eids.${k} then same.${eids.${k}} or eids.${k} else k) (builtins.attrNames eids)
        )
      )
    ) nodes)))
  ) nodesOf;
  # a node the kernel added. `den.default`, and a part written in it, a kind or an entity's record, is the configuration's
  isOwn =
    id:
    if unbound != null then
      id == unbound
    else if authored.declared ? ${id} then
      lib.hasPrefix "den:" id && id != "den:default" && !(lib.hasPrefix "den:batteries:" id) && builtins.length authored.declared.${id} == 1
    else
      lib.hasInfix "#" id;

  asked =
    node:
    builtins.addErrorContext "while asking ${label node}.hasAspect. If this is an infinite recursion: hasAspect was asked while the graph it reads is still being built (in `includes`, in the shape of an aspect function's result, or in a condition), so its answer depends on itself. Ask it inside the class module instead.";
  settledTree = node: builtins.attrValues (lib.listToAttrs (map (e: lib.nameValuePair e.identityKey e)
    (treeOf.${node} ++ lib.concatMap (n: map (x:
      let identity = policyPath x;
      in x.value // { inherit identity; identityKey = identity; isNamed = true; }
    ) (builtins.filter (x: x.origin != null) (listed n))) nodesOf.${node})));
  tree = node: {
    aspects = asked node (settledTree node);
    # the graph is one for every class, so a class the entity has lists the same aspects
    aspectsForClass = class: if builtins.elem class classesOf.${node} then asked node (settledTree node) else [ ];
    allAspects = asked node (settledTree node);
  };
in
{
  positive = node: ref: asked node (holds false node ref);
  # what the record an aspect or a class module receives carries
  received =
    node:
    tree node
    // {
      __functor = _: ref: asked node (holds true node ref);
      forClass = class: ref: asked node (delivered node class ref);
      forAnyClass = ref: asked node (builtins.any (class: delivered node class ref) classesOf.${node});
    };
  # what the registry's record carries (`den.hosts.<system>.<name>`). Den answers there from the entity's tree, whatever
  # class is named, so long as the entity has it.
  registered =
    node:
    tree node
    // {
      __functor = _: ref: asked node (holds true node ref);
      forClass = class: ref: builtins.elem class classesOf.${node} && asked node (holds true node ref);
      forAnyClass = ref: classesOf.${node} != [ ] && asked node (holds true node ref);
    };
}
