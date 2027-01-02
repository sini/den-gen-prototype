# constraints.nix: Den's constraint constructors for the private `meta.denConstraints` field, as data that core/excludes.nix reads. Each covers what
# the aspect that says it includes; its `.global` form covers the whole entity that aspect configures.
let
  both = f: {
    __functor = _: ref: f ref // { scope = "subtree"; };
    global = ref: f ref // { scope = "global"; };
  };
  swap =
    scope: ref: replacement:
    if builtins.isAttrs ref then
      {
        type = "substitute";
        inherit ref replacement scope;
      }
    else
      throw "fx.substitute: expected aspect attrset for ref, got ${builtins.typeOf ref}";
in
{
  exclude = both (
    ref:
    if builtins.isAttrs ref then
      {
        type = "exclude";
        inherit ref;
      }
    else
      throw "fx.exclude: expected aspect attrset, got ${builtins.typeOf ref}"
  );
  filterBy = both (predicate: {
    type = "filter";
    inherit predicate;
  });
  substitute = {
    __functor = _: swap "subtree";
    global = swap "global";
  };
}
