# parts.nix: what a part written in place provides (`includes = [ { provides.to-users.… } ]`).
#
# Gen evaluates a part's `provides.<to>` as an aspect like any other, but only a declared aspect can be a member of an
# entity. So each stands once more in the tree, under a name of its own, `den:part:<part>:<to>`, and the kernel finds it from
# the part (`given`). What is provided there is evaluated at the entity it is provided to, as what a declared aspect
# provides is. A provided aspect may hold parts that provide again.
#
# COST. One look at each written part. Only where one provides anything is the tree extended, and read once more.
{
  lib,
  gen,
  # the evaluated aspects, and gen-aspects' facts of them
  aspects,
  facts,
  # a tree -> its facts, where parts are added
  factsOf,
  # the keys an aspect declares: none of them holds an aspect, and what is in them is not looked at
  declared ? [ ],
}@args:
let
  inherit (gen.aspects) isGuardLeaf pathKey;
  isAspect = v: builtins.isAttrs v && (isGuardLeaf v || v ? key && v ? id_hash);
  isPart = v: let loc = v.meta.loc or [ ]; in builtins.length loc > 1 && lib.last (lib.init loc) == "includes";
  provides = v: !(isGuardLeaf v) && v ? provides && isAspect v.provides;
  # the parts of a value, at any depth of its includes and of the aspects nested in it
  partsIn =
    v:
    if !(isAspect v) || isGuardLeaf v then
      [ ]
    else
      lib.concatMap (p: if isAspect p && isPart p then [ p ] ++ partsIn p else [ ]) v.includes
      ++ lib.concatMap partsIn (builtins.filter isAspect (builtins.attrValues (removeAttrs v ([ "includes" ] ++ declared))));
  # part -> what it provides: { part; to; name; value; }, and what stands in that
  lift =
    part:
    lib.concatMap (
      to:
      let
        value = part.provides.${to};
      in
      [
        {
          inherit to value;
          part = part.key;
          name = "den:part:${part.key}:${to}";
        }
      ]
      ++ lib.concatMap lift (builtins.filter provides (partsIn value))
    ) (builtins.filter (to: isAspect part.provides.${to}) (builtins.attrNames part.provides));
  lifted = lib.concatMap lift (builtins.filter (v: provides v && isPart v) (map (id: facts.nodeData.${id}) facts.nodes));
in
if lifted == [ ] then
  {
    inherit aspects facts;
    given = { };
  }
else
  rec {
    aspects = args.aspects // lib.listToAttrs (map (l: lib.nameValuePair l.name l.value) lifted);
    facts = factsOf aspects;
    # part -> to -> the aspect it provides there
    given = builtins.mapAttrs (_: ls: lib.listToAttrs (map (l: lib.nameValuePair l.to (pathKey [ l.name ])) ls)) (
      builtins.groupBy (l: l.part) lifted
    );
  }
