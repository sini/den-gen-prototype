# claims.nix: what an authored `name` says of an aspect, as Den reads it.
#
# TWO DECLARATIONS OF ONE NAME at one entity are refused by name, with both places. A name's place is where it is written
# (`meta.__defPos`, stamped while the raw definitions are prepared, as Den stamps it); an aspect nobody named claims the
# path it is declared at. An excluded aspect claims nothing.
# ONE VALUE written in several includes lists is one aspect: it has one place and compares equal, whole. Its modules carry
# one key, so an evaluation it reaches twice has it once. Den compares within one entity's run, and so do we.
# Two values of one place that differ (a factory called twice) all arrive. Den keeps the first where one aspect includes
# both; so it does where a function's result bears the name of another aspect.
{
  lib,
  gen,
  who,
  # node -> an id -> { of; given; } where a function gave it
  instanceAt,
  facts,
  # node -> its items in delivered order
  itemsAt,
  isGone,
  # node -> v1's scope id, for the message
  scopeName,
}:
let
  inherit (gen.aspects) parsePath pathKey;
  metaOf = id: if builtins.isString id then facts.nodeData.${id}.meta or { } else { };
  placeOf = id: (metaOf id).__defPos or null;
  valueOf = id: (metaOf id).__defValue or null;
  # Of the aspects that meet in one place (what is delivered to one evaluation in one class, what one entity lists): each
  # -> the first of them that is the same written value. Only those are compared, and only where two share a written
  # place, so a value nobody else brings along is not looked into, and an aspect the evaluation does not reach is no
  # party. Of two that are, whether they are one aspect is a question about the whole value, and Den asks it whole: a
  # class nobody reads may be all that tells them apart. The class at hand is asked first; it settles most.
  # `intersectAttrs` keeps the shared values themselves: a selected function is not equal to itself.
  # An equal call of one aspect is no second thing (core/occurrence.nix): of two that stand at one place the first stays, and has what either has.
  once =
    p:
    let
      idOf = i: i.eid.id or i.eid;
      # only a part written in place can be a call, and nothing of one that stands alone is asked
      named = builtins.mapAttrs (node: g:
        let
          at = above: k: let i = g.items.${k}; e = idOf i; s = who.shared above e (if builtins.isString e then instanceAt node e else null) i.entry; in lib.optional (s != null) { key = k; inherit s; };
          calls = builtins.filter (k: let i = g.items.${k}; e = idOf i; in builtins.isString e && lib.hasInfix "/includes/" e && builtins.isAttrs i.entry && i.entry ? meta.denOf.once) (builtins.attrNames g.items);
        in
        lib.listToAttrs (map (x: lib.nameValuePair x.key x.s) (builtins.genericClosure { startSet = lib.concatMap (at null) calls; operator = x: lib.concatMap (at x.s) g.items.${x.key}.successors; }))) p.contentGraph;
      # What a function gave is written as it is, and may hold what that one's scope gave it. Nobody looks into it here for that: equal ones
      # that were given for two are told apart, and their modules, where one is asked for, say whether they are one (`labelModule`)
      nameIn = node: k: let i = p.contentGraph.${node}.items.${k}; s = named.${node}.${k}; in
        if s.name == null then "itself ${k}" else if i.entry ? id_hash then s.name else builtins.toJSON [ s.name (instanceAt node (i.oid.id or i.oid)).given or { } ];
      isCall = node: k: who.isListed p.contentGraph.${node}.items.${k}.entry;
      first = builtins.mapAttrs (node: shared: lib.concatMapAttrs (_: ks: lib.optionalAttrs (builtins.length (builtins.filter (isCall node) ks) > 1) (lib.filterAttrs (k: f: k != f) (lib.concatMapAttrs (_: ks: lib.genAttrs ks (_: builtins.head ks)) (builtins.groupBy (nameIn node) ks))))
        (builtins.groupBy (k: shared.${k}.of) (builtins.attrNames shared))) named;
      graph = builtins.mapAttrs (node: g:
        let
          at = first.${node}; own = k: at.${k} or k; others = builtins.groupBy (k: at.${k}) (builtins.attrNames at);
          items = builtins.mapAttrs (k: i: i // { successors = lib.unique (map own (lib.concatMap (k: g.items.${k}.successors) ([ k ] ++ others.${k} or [ ]))); }) (removeAttrs g.items (builtins.attrNames at));
        in if at == { } then g else g // { inherit items; roots = lib.unique (map own g.roots); }) p.contentGraph;
      gone = builtins.mapAttrs (node: at: lib.genAttrs (map (k: lists.identity p.contentGraph.${node}.items.${k}) (builtins.attrNames at)) (_: true)) first;
      lists = import ./call-cut.nix { inherit lib gen; };
    in
    p // lists.listsOf p (node: if first.${node} == { } then null else x: !(gone.${node} ? ${x})) // {
      contentGraph = graph;
      # node -> id -> what it shares with an equal call, and the aspects that are called there
      shared = builtins.mapAttrs (node: lib.mapAttrs' (k: lib.nameValuePair (idOf p.contentGraph.${node}.items.${k}))) named;
      called = builtins.mapAttrs (node: shared: map (k: shared.${k}.of) (builtins.filter (isCall node) (builtins.attrNames (removeAttrs shared (builtins.attrNames first.${node}))))) named;
    };
  sameAmong =
    class: ids:
    lib.concatMapAttrs (
      _: sharing:
      let
        here = lib.unique sharing;
        only = builtins.intersectAttrs { ${class} = null; };
        same =
          id: other:
          id == other
          || (
            let
              value = valueOf id null;
              earlier = valueOf other null;
            in
            only value == only earlier && value == earlier
          );
      in
      lib.genAttrs here (id: lib.findFirst (same id) id here)
    ) (builtins.groupBy placeOf (builtins.filter (id: valueOf id != null) ids));
  # the path of the aspect whose list an inline one stands in, or the one a declared one stands under
  above =
    id:
    let
      p = parsePath id;
      inline = lib.lists.findFirstIndex (s: s == "includes") null p;
    in
    if inline != null then lib.take inline p else lib.init p;
  refusalAt =
    node:
    let
      ids = lib.unique (
        builtins.filter (id: builtins.isString id && !(lib.hasPrefix "den:" id) && !(lib.hasInfix "#" id) && !(isGone node id)) (
          map (i: i.eid) (itemsAt node)
        )
      );
      claims = map (id: {
        inherit id;
        place = (metaOf id).__editAt or (placeOf id);
        path = (metaOf id).denChain or (if placeOf id == null then parsePath id else above id ++ [ facts.nodeData.${id}.name ]);
      }) ids;
      byPath = builtins.groupBy (c: pathKey c.path) claims;
      against = c: lib.findFirst (o: o.place != c.place && !(
        (metaOf c.id) ? __editAt && (metaOf o.id) ? __editAt
        && valueOf c.id null == valueOf o.id null
      )) null byPath.${pathKey c.path};
      clash = lib.findFirst (c: against c != null) null claims;
      where =
        c:
        if (metaOf c.id) ? __editAt then "the edited body at ${c.place}"
        else if c.place != null then "the `name` at ${c.place}" else "the attribute ${builtins.concatStringsSep "/" c.path} (no explicit name)";
    in
    if builtins.all (c: c.place == null) claims || clash == null then
      null
    else
      "den: two different aspects claim the identity `${builtins.concatStringsSep "/" clash.path}` in scope ${scopeName node}: ${where clash}, and ${where (against clash)}. Give one of them a different `name`.";
in
{
  inherit sameAmong once;
  guarded =
    p:
    p
    // {
      nodes = builtins.mapAttrs (
        node: entry:
        let
          refusal = refusalAt node;
        in
        entry // { classes = builtins.mapAttrs (_: map (m: if refusal == null then m else throw refusal)) entry.classes; }
      ) p.nodes;
    };
}
