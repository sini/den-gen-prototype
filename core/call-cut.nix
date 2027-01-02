{ lib, gen }:
let
  inherit (import ./occurrence.nix { inherit lib gen; }) of named covers takes telling;
  keyOf = builtins.toJSON;
  # a list as it is written, where nobody merged what a function gave
  listed = v: if builtins.isList v then builtins.concatMap listed v else if (v._type or null) == "merge" then builtins.concatMap listed v.contents
    else if (v._type or null) == "if" then lib.optionals v.condition (listed v.content) else if v ? _type && v ? content then listed v.content else [ v ];
  enterValue =
    cut: entry:
    let
      own = of entry;
      below = builtins.filter (x: x != null) (map named (listed (entry.excludes or [ ])));
    in
    if covers (telling below) own then
      throw "den: an exclude cannot depend on its own position ${builtins.toJSON own}"
    else
      lib.optional (!(takes (telling cut) entry)) (lib.unique (cut ++ below));
  identity = x: keyOf [ (x.eid.id or x.eid) (x.oid.id or x.oid) ];
  # The three lists of a class go by position. `keeps`: node -> whether what has an identity stays, or null where nothing goes
  listsOf = p: keeps:
    let
      only = node: class: xs: let stays = keeps node; in if xs == [ ] || stays == null then xs else
        let eids = p.nodes.${node}.elementIds.${class}; oids = p.instanceIds.${node}.${class}; in
        lib.concatLists (lib.imap0 (i: x: lib.optional (stays (identity { eid = builtins.elemAt eids i; oid = builtins.elemAt oids i; })) x) xs);
    in {
      instanceIds = builtins.mapAttrs (node: builtins.mapAttrs (only node)) p.instanceIds;
      nodes = builtins.mapAttrs (node: entry: entry // { classes = builtins.mapAttrs (only node) entry.classes; elementIds = builtins.mapAttrs (only node) entry.elementIds; }) p.nodes;
    };
  cutKey = cut: lib.sort lib.lessThan (map (c: if c ? of then keyOf [ c.of c.id or true ] else c.id or (keyOf c)) cut);
  # A graph without what is cut on the way: the walk carries what is cut, and an item stays if it meets it on a way that does not cut it.
  # `enter`: what is cut so far -> an item -> what is cut below it, or nothing where the way cuts the item itself. Each item says what is cut
  # on every way to it (`cuts`).
  without =
    gen:
    { covered, enter }:
    g:
    let
      itemAt = g.itemAt or (x: g.items.${x});
      step = cut: item: map (next: { inherit item; cut = next; }) (enter cut item);
      ways = builtins.groupBy (s: s.item) (gen.graph.expandPreorder { } {
        roots = lib.concatMap (step covered) g.roots;
        key = s: keyOf [ s.item (cutKey s.cut) ];
        edges = s: lib.concatMap (step s.cut) (itemAt s.item).successors;
      }).nodes;
    in
    {
      roots = builtins.filter (item: enter covered item != [ ]) g.roots;
      items = builtins.mapAttrs (item: states: itemAt item // {
        cuts = map (s: s.cut) states;
        successors = builtins.filter (to: builtins.any (s: enter s.cut to != [ ]) states) (itemAt item).successors;
      }) ways;
    };
  # an aspect in such a list by its name: its content may hold functions
  shown = r: if builtins.isList r then map shown r else if builtins.isAttrs r || lib.isFunction r then r.name or "<anon>" else r;
  # An exclude that nothing can be found by, at `where`. What was written in place has no name: as in Den nothing is excluded, and it is told.
  unfound = where: ref:
    if builtins.isAttrs ref || lib.isFunction ref then lib.warn "den: an exclude at ${where} names an aspect written in place${lib.optionalString (builtins.isString (ref.name or null)) ", `${ref.name}`"}: nothing can be found by it, and nothing is excluded; declare the aspect under den.aspects" [ ]
    else [ "den: an exclude at ${where}: expected a policy or aspect reference, got ${builtins.toJSON (shown ref)}; it is not of type `aspect or function returning aspect'" ];
in
{
  inherit
    unfound
    keyOf
    identity
    listsOf
    enterValue
    without
    ;
}
