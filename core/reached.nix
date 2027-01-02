# reached.nix: the facts of the aspects for a question about ONE entity: every name, and of the includes lists those it reaches.
#
# WHY. Another aspect's includes list may be computed from the very answer that is asked for, or throw. What that aspect is
# called, and that it exists, is asked of all; its list is no part of this entity's graph.
#
# HOW. Gen classifies the include sites of each declaration by itself (`includeSitesOfInstance`), so following them opens
# no other list. The facts are then Gen's own, of the same tree with the lists that are not reached left out.
#
# ONLY THE FACTS ARE LEFT OUT. The tree itself is whole, and Gen's relation reads it from the entity: what a function returns
# may include any aspect, and that is not known before the function is applied. Those are added for the names (`including`).
#
# COST. Once for each entity somebody asks about; nothing where nobody asks.
{
  lib,
  gen,
  cnf,
  # the evaluated aspects, and gen-aspects' facts of them
  aspects,
  facts,
  # the keys of the aspects the entity includes by being that entity
  roots,
  # what a `provides` calls what stands in this view
  names,
}:
let
  inherit (gen.aspects) isGuardLeaf pathKey parsePath projectionFacts;
  written = facts;
  # the declarations of a list of sites, those that parts written in place include among them
  targets = lib.concatMap (s: if s.kind == "local" then [ s.target ] else if s.kind == "content" then targets s.sites else [ ]);
  # what stands in the tree by a name: id -> the aspect
  entriesOf = whole: lib.mapAttrs' (k: lib.nameValuePair whole.nodeIdOf.${k}) whole.registry;
  # `start` and everything that leads to, before any condition is decided, by id
  closure =
    tree: whole: start:
    let
      entries = entriesOf whole;
      sites = gen.aspects.includeSitesOfInstance cnf tree { vertices = builtins.mapAttrs (_: entry: { inherit entry; }) entries; };
      declared = builtins.filter (id: entries ? ${id});
      # an aspect answers to its own name wherever it is included
      provided = id: map (to: whole.nodeIdOf.${pathKey (parsePath id ++ [ "provides" to ])} or "") (names ++ [ (lib.last (parsePath id)) ]);
      follow = gen.graph.reachableFrom { edges = id: declared (targets (sites id) ++ provided id); };
      ids = declared start;
    in
    lib.genAttrs (ids ++ lib.concatMap follow ids) (_: true);
  # the tree with the lists left out that `seen` does not name. A name the configuration did not write was made for this view
  hide =
    seen: tree:
    let
      isHidden = key: written.registry ? ${key} && !(seen ? ${written.nodeIdOf.${key}});
      at =
        place: v:
        let
          key = pathKey place;
        in
        if isGuardLeaf v then
          # one aspect of several definitions, functions among them
          if v ? fragments && isHidden key then v // { fragments = builtins.filter (f: f.kind == "record") v.fragments; } else v
        else
          builtins.mapAttrs (
            n: x:
            let
              below = place ++ [ n ];
            in
            if n == "includes" then
              if isHidden key then [ ] else x
            else if written.registry ? ${pathKey below} then
              at below x
            else
              x
          ) v;
    in
    builtins.mapAttrs (n: at [ n ]) tree;
  factsWith = seen: tree: projectionFacts cnf (hide seen tree);
  # A part written in place may provide, and that stands in the tree as an aspect of its own (parts.nix), which may reach more
  grown =
    tree: whole:
    let
      made = map (n: pathKey [ n ]) (builtins.filter (n: !(aspects ? ${n})) (builtins.attrNames tree));
      seen = closure tree whole (map (k: whole.nodeIdOf.${k}) (roots ++ made));
      facts = factsWith seen tree;
      parts = import ./parts.nix {
        inherit lib gen facts;
        aspects = tree;
        factsOf = _: null;
        declared = builtins.attrNames cnf.keySemantics;
      };
    in
    if builtins.all (n: tree ? ${n}) (builtins.attrNames parts.aspects) then
      { inherit tree whole seen facts; inherit (parts) given; }
    else
      grown parts.aspects (projectionFacts cnf parts.aspects);
  own = grown aspects written;
in
{
  inherit (own) facts given;
  aspects = own.tree;
  # every aspect as it is written, by key
  entries = own.whole.registry;
  # a tree made from this one -> its facts
  factsOf = factsWith own.seen;
  # `more`: what the relation found besides, by id -> a tree and its facts -> its facts with what that leads to
  including =
    more:
    let
      entries = entriesOf own.whole;
      new = builtins.filter (id: entries ? ${id} && !(own.seen ? ${id})) more;
      seen = own.seen // closure own.tree own.whole new;
    in
    if new == [ ] then _: facts: facts else tree: _: factsWith seen tree;
}
