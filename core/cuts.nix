# cuts.nix: carry positional excludes of declared aspects, qualified entries and battery calls.
# An exclude of one battery call (`excludes = [ (den.batteries.unfree [ "x" ]) ]`), or of every call of a battery
# (`[ den.batteries.unfree ]`), by position (an exclude acts below its place).
#
# WHAT IT DOES. A call is the battery and its arguments (`meta.denCall`); it has no declared aspect and stands wherever it is
# written: in a list, in an unnamed part, in a function's result, in what a policy includes. An exclude covers what stands
# below the place it is written at:
#   on a host, a home or a user (its own aspect, its declaration), a kind or the root      the entity and all it contains
#   on any other aspect                                                                    what is reached through it
# What another route also reaches stays, and the order of any list changes nothing.
#
# HOW. Gen publishes per entity what is reached, after every condition is decided (`project`.contentGraph). One walk over
# it carries the calls that are cut on the way; an item stays if the walk meets it on a way that does not cut it. Everything
# the kernel reads afterwards (content, policies, attributes, hasAspect) reads the graph that is left.
# What a policy brought, and what a policy excludes, is not in that graph: a place reads it without the calls itself (core/decide.nix `seen`),
# by the same walker (call-cut.nix `without`).
#
# COST. Nothing where nothing excludes a call. An entity that no cut covers, and that reaches no aspect which excludes one,
# keeps its record as it is. It is asked for the ids of its items, once, and only where one of its lists holds something: an
# empty list is settled by Gen's count, without a walk.
{
  lib,
  gen,
  # node of the projection -> the calls cut on the whole entity
  coveredAt,
  # the ids of the aspects that exclude a call
  excluders,
  enterRoot ? null,
  # node -> an item a function gave there -> the keys of the aspects written as that function: what it gave does not say so
  functionsOf ? _: _: [ ],
  # node -> the reading that decided what stands there, or null
  readAt ? _: null,
  # the graph without its refusals: what a neighbour's list keeps is asked of this one, and a refusal stands on the modules
  plain ? null,
}:
let
  inherit (import ./call-cut.nix { inherit lib; inherit (gen.aspects) aspectKey; }) callOf callsIn isCut keyOf enterValue without;
  identity = x: keyOf [ (x.eid.id or x.eid) (x.oid.id or x.oid) ];
  cutNode =
    node: covered: g:
    let itemAt = g.itemAt or (x: g.items.${x}); in
    removeAttrs g [ "itemAt" ] // without gen {
      inherit covered;
      enter = cut: item:
        let v = itemAt item; in
        if enterRoot != null then enterRoot cut v
        else if cut != [ ] && builtins.any (key: isCut cut { declared = key; }) (functionsOf node v) then [ ]
        else enterValue cut v.entry;
    } g;
in
{
  inherit callOf callsIn isCut;
  cut =
    p:
    let
      read = builtins.mapAttrs (node: _: readAt node) p.contentGraph;
      touched = builtins.mapAttrs (
        node: g:
        coveredAt node != [ ] || read.${node} != null
        || excluders != { } && builtins.any (i: builtins.isString i.eid && excluders ? ${i.eid}) (builtins.attrValues g.items)
      ) p.contentGraph;
      # what gen-aspects' walk reached there with all that is excluded
      reached = node: g:
        if read.${node} == null then g else
        let
          r = read.${node};
          there = lib.genAttrs (map (k: identity (r.itemAt k)) (gen.graph.expandPreorder { } { inherit (r) roots; key = k: k; edges = k: (r.itemAt k).successors; }).nodes) (_: true);
          stays = builtins.filter (k: there ? ${identity g.items.${k}});
        in g // { roots = stays g.roots; items = lib.genAttrs (stays (builtins.attrNames g.items)) (k: g.items.${k} // { successors = stays g.items.${k}.successors; }); };
      cutAll = builtins.mapAttrs (node: g: if touched.${node} then (let c = if read.${node} == null then coveredAt node else [ ]; g' = reached node g; in if c == [ ] && excluders == { } then g' else cutNode node c g') else g);
      graph = cutAll p.contentGraph;
      kept = builtins.mapAttrs (
        _: g: lib.genAttrs (map identity (builtins.attrValues g.items)) (_: true)
      ) (if plain == null then graph else cutAll plain);
      # the three lists of a class go by position
      only =
        node: class: xs:
        let
          eids = p.nodes.${node}.elementIds.${class};
          oids = p.instanceIds.${node}.${class};
        in
        lib.concatLists (
          lib.imap0 (
            i: x:
            lib.optional (kept.${node} ? ${identity { eid = builtins.elemAt eids i; oid = builtins.elemAt oids i; }}) x
          ) xs
        );
      at = node: class: xs: if xs == [ ] || !touched.${node} then xs else only node class xs;
    in
    p
    // {
      contentGraph = graph;
      instanceIds = builtins.mapAttrs (node: builtins.mapAttrs (at node)) p.instanceIds;
      nodes = builtins.mapAttrs (
        node: entry:
        entry
        // {
          classes = builtins.mapAttrs (at node) entry.classes;
          elementIds = builtins.mapAttrs (at node) entry.elementIds;
        }
      ) p.nodes;
    };
}
