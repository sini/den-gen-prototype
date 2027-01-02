# A graph with something nothing decided. The kernel declares its coordinates, so there a missing one is decided false;
# this fixture hands membership.nix an open-world graph of Gen's own (host h, users ann and bob), where a guard on a
# coordinate nobody supplies is neither on nor off. `ask` reads through membership.nix alone.
{ h, membershipPath, excludesPath ? "${h.root}/core/excludes.nix", excludes ? [ ], flip ? false }:
let
  inherit (h) r np;
  A = r.aspects;
  inc = xs: if flip then np.reverseList xs else xs;
  cnf = { nodeKinds = null; keySemantics.T.category = "class"; };
  src = n: "entity:${builtins.hashString "sha256" n}";
  at = parent: key: n: { inherit parent key; identity = src n; marked = false; bindings = { }; };
  open = A.pred.has "home";
  marked = n: { T.marks = [ n ]; };
  values = (r.merge.evalModuleTree { } [
    ((A.mkAspectSchema cnf).mkAspectModule { })
    { aspects = {
        h.includes = inc [ "sure" ]; x = marked "x";
        ann.includes = inc [ "maybe" "own" ];
        bob.includes = inc [ "own" ];
        sure = marked "sure"; own = marked "own"; other = marked "other"; behind = marked "behind";
        maybe = A.guard open { includes = [ "behind" "x" ]; };
      }; }
  ]).config;
  nodes = { h.aspects = [ "h" ]; ann.aspects = [ "ann" ]; bob.aspects = [ "bob" ]; };
  instances = A.instancesFor cnf tree.aspects {
    suppliers = { ${src "h"}.host.denKey = "h"; ${src "ann"}.user.denKey = "ann"; ${src "bob"}.user.denKey = "bob"; };
    containment = { h = at null "host" "h"; ann = at "h" "user" "ann"; bob = at "h" "user" "bob"; };
    cuts = { };
  } {
    h = { members = [ "h" ]; sources.host = src "h"; };
    ann = { members = [ "ann" ]; sources = { host = src "h"; user = src "ann"; }; };
    bob = { members = [ "bob" ]; sources = { host = src "h"; user = src "bob"; }; };
  };
  declared = A.graphFacts cnf values.aspects;
  containment = { h = at null "host" "h"; ann = at "h" "user" "ann"; bob = at "h" "user" "bob"; };
  contained = import (h.root + "/core/contained.nix") { inherit (r) graph; inherit containment; };
  cut = import excludesPath { lib = np; gen = r; inherit cnf contained; tree = values.aspects; facts = declared; classNames = [ "T" ]; attributeNames = [ ]; ownResults = { }; owners = { }; label = n: n; cutsWith = import (h.root + "/core/cuts.nix"); entitiesOf = _: [ ]; entityAt = n: n; withoutExcludes = _: v: v;
    tops = [ { key = "h"; kind = "host"; } ]; stated = [ { name = "h's excludes"; key = "h"; kind = "host"; excludes = map (a: values.aspects.${a}) excludes; } ]; };
  facts = if excludes == [ ] then declared else cut.facts;
  tree = if excludes == [ ] then values else values // { aspects = cut.tree; };
  membership = (import membershipPath ({
    lib = np; aspects = A; inherit (r) prelude; rowOf = _: instances; label = n: "`${n}`";
    inherit facts; inherit (declared) references;
    inherit contained; graph = r.graph; classesOf = np.genAttrs [ "h" "ann" "bob" ] (_: [ ]); landings = _: _: [ ]; attributeNames = [ ]; sourceName = s: s;
    projected = r.delivery.project { selectNodes = _: nodes; inherit instances; } cnf tree;
  } // np.optionalAttrs (excludes != [ ]) { inherit (cut) contentKey isGone; })).received;
in
rec {
  ask = n: a: membership n values.aspects.${a};
  try = n: a: let t = builtins.tryEval (ask n a); in if t.success then t.value else "refused";
}
