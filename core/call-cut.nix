{ lib, aspectKey ? null }:
let
  inherit (import ./same.nix { nodeData = { }; }) qualified;
  # A copy of an aspect that was given a name of its own (`b // { name = "bb"; }`) is another one: known by what it copies and that name. The
  # names of the tree are written nowhere, and those of a function are its place.
  copyOf = v:
    let of = if v ? key && v ? id_hash then (if builtins.unsafeGetAttrPos "name" v == null then null else v.key) else if v.__guard or false && aspectKey != null && v.meta.loc or [ ] != [ ] && v.name or null != toString (lib.last v.meta.loc) then aspectKey v else null; in
    v.meta.__denCopy or (if of == null || v.name or null == null || lib.hasPrefix "den:" of || v.name == lib.last (lib.splitString "/" of) then null else { copy = of; inherit (v) name; });
  callOf =
    v:
    if !builtins.isAttrs v then
      null
    else if v ? meta.denCall then
      v.meta.denCall
    else if copyOf v != null then
      copyOf v
    else if qualified v != null then
      { qualified = qualified v; }
    else
      null;
  target =
    v:
    if copyOf v != null then
      copyOf v
    else if v ? meta.__denEdit then
      { declared = v.meta.__denEdit; }
    else if v ? key && v ? id_hash then
      { declared = v.key; }
    # an aspect written as a function
    else if v.__guard or false && aspectKey != null then
      { declared = aspectKey v; }
    else
      callOf v;
  callsIn = refs: builtins.filter (c: c != null) (map callOf refs);
  isCut =
    cut: call:
    call != null
    # what another flake's aspect is named by covers what is nested in it
    && builtins.any (c: c == call || call ? battery && c == { inherit (call) battery; } || call ? qualified && c ? qualified && lib.take (builtins.length c.qualified) call.qualified == c.qualified) cut;
  keyOf = builtins.toJSON;
  enterValue =
    cut: entry:
    let
      here = callOf entry;
      own = target entry;
      below = builtins.filter (x: x != null) (map target (entry.excludes or [ ]));
    in
    if own != null && isCut below own then
      throw "den: an exclude cannot depend on its own position ${builtins.toJSON own}"
    else
      lib.optional (!(isCut cut here || isCut cut own)) (lib.unique (cut ++ below));
  cutKey = cut: lib.sort lib.lessThan (map (c: c.id or (keyOf c)) cut);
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
    target
    callOf
    callsIn
    copyOf
    isCut
    keyOf
    enterValue
    without
    ;
}
