# Wrong builds of core/membership.nix and core/excludes.nix, one per mistake the cells must catch. Each edit's anchor must
# occur exactly once.
{ h }:
let
  build = import ./build.nix { inherit h; };
  mk = file: b: builtins.mapAttrs (name: edits: build.apply "${b}-${name}" edits "${h.root}/core/${file}");
in
{
  membership = mk "membership.nix" "membership" {
    # reads what was delivered to a class instead of what is in the graph
    delivered = [
      [ "(lib.concatMap (declaredBy n) (builtins.attrValues g.items))" "(lib.concatMap (e: standsFor n (e.id or e)) (builtins.concatLists (builtins.attrValues projected.nodes.\${n}.elementIds)))" ]
    ];
    # a user is answered for everything under its host
    sibling = [ [ "(n: !(isGone n key)) nodesOf.\${node};\n" "(n: !(isGone n key)) nodesOf.\${if (rowOf node).containment.\${node}.parent or null != null then (rowOf node).containment.\${node}.parent else node};\n" ] ];
    # a host is answered for its own node only
    own-only = [ [ "(n: !(isGone n key)) nodesOf.\${node};\n" "(n: !(isGone n key)) [ node ];\n" ] ];
    # "nothing decided it" read as "it is not there"
    pending-false = [ [ "      open != [ ]\n" "      false\n" ] ];
    # the delivery query reads the aspect's own content and not what it includes
    own-content = [ [ "builtins.any (x: l.lands.\${x}) (l.reach k)" "false" ] ];
    # the delivery query answers membership
    class-blind = [ [ "(k: l.lands.\${k} || " "(k: true || " ] ];
    # the delivery query reads the entity's own node and misses what is routed to it
    own-node = [ [ "      ) (landings node class)\n" "      ) (builtins.filter (l: l.node == node) (landings node class))\n" ] ];
    # an excluded aspect behind an undecided condition is left undecided
    gone-pending = [ [ "(n: !(isGone n key)) " "(_: true) " ] ];
    # the registry answers delivery
    registry-delivery = [ [ "builtins.elem class classesOf.\${node} && asked node (holds node ref)" "asked node (delivered node class ref)" ] ];
  };
  excludes = mk "excludes.nix" "excludes" {
    # takes the aspect off the excluding entity's own list only, so a second route still brings it
    one-route = [
      [ "    }) (builtins.filter isFunction excluded)) tree\n" "    }) (builtins.filter isFunction excluded)) (lib.mapAttrs (n: a: if owners ? \${n} && builtins.all (o: o.top) owners.\${n} && a ? includes then a // { includes = builtins.filter (i: !(builtins.elem (i.key or i) excluded)) a.includes; } else a) tree)\n" ]
      [ "        map placed byKey.\${key}\n" "        map (_: aspects.pred.not aspects.pred.always) byKey.\${key}\n" ]
    ];
    # forgets the place: gone from every entity
    everywhere = [ [ "        map placed byKey.\${key}\n" "        map (_: aspects.pred.always) byKey.\${key}\n" ] ];
    # the content is cut, and hasAspect still reads the declaration
    has-shell = [ [ "if byKey ? \${key} then nodeOf key else key" "key" ] ];
    # an exclude leaves the aspects nested in the one it names
    exact-only = [ [ "k == r.key || lib.hasPrefix \"\${r.key}/\" k" "k == r.key" ] ];
    # an exclude that is reached elsewhere is dropped without a word
    stray-silent = [ [ "v: if message == null then v" "v: if true then v" ] ];
  };
}
