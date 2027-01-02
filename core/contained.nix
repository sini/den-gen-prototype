# contained.nix: an entity and everything contained below it, never through an isolated (marked) one. `containment` is
# the record gen-aspects' `instancesFor` takes and publishes; the walk is gen-graph's.
{ graph, containment }:
let
  below = builtins.groupBy (k: containment.${k}.parent) (
    builtins.filter (k: containment.${k}.parent != null && !containment.${k}.marked) (
      builtins.attrNames containment
    )
  );
in
builtins.mapAttrs (
  key: _: [ key ] ++ graph.reachableFrom { edges = k: below.${k} or [ ]; } key
) containment
