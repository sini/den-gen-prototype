# When two things that policies bring are one. The only place that decides it.
#
# THE IDENTITY IS THE DECLARATION: where a thing is declared, and what it is called. It says nothing of contents, and none is
# looked at. One declaration reached by many roads (by name, by value, through an alias, from two parts of a list) is one at
# each entity. What was never declared, a policy or a part written in place, is known by the place it is written in.
#
# WHAT CAN BE TOLD APART IS TWO, and both arrive: another path, another name (`b // { name = "bb"; }`), another provider
# prefix, another place its `name` is written at, and for a policy another file or a replaced `fn`.
#
# THE LIMIT. Two values of one origin, path and name are one, whatever they hold: a changed copy that kept its name, and the
# same declaration of a second evaluation. Where two of them meet at one entity the first one reached stays; an entity that
# reached only one has that one, whatever another entity reached. The way out is a name or a provider prefix of its own.
{ nodeData }:
let
  # the declaration, beside its path: the provider prefix (in `id_hash`) and the name
  declared = v: [ (v.id_hash or null) (v.name or null) ];
  # where the name is written. It can tell two of one declaration apart; that it is equal shows nothing
  namedAt = v: v.meta.__defPos or null;
  # the place of the i-th entry of what `parent` includes, as Gen names it
  below = parent: i: "${parent}/includes/${toString i}";
  # a function has no `id_hash`; its name and the files it is written in stand for it
  written = v: [ (v.name or null) (v.meta.files or (v.meta.file or null)) ];
in
{
  inherit below;
  qualified = v:
    if !builtins.isAttrs v then null
    else if builtins.isList (v.meta.denChain or null) && v.meta.denChain != []
      then v.meta.denChain
    else null;
  # a registration's name. The entity is not in it: which entity it fires at is in the firing (core/effects.nix)
  policy =
    origin: item: i:
    if origin != null then
      builtins.toJSON [ "policy" origin ]
    else if builtins.isString item.eid then
      below item.eid i
    else
      builtins.toJSON [ item.oid (item.eid.id or item.eid) i ];
  # an included aspect's module key: the graph's own where it is the aspect the graph delivers; null for one written in place
  aspect =
    v:
    if !(v ? key && v ? id_hash) then
      null
    else
      let
        ours = nodeData.${v.key} or { };
        apart = namedAt ours != namedAt v;
      in
      if declared ours == declared v && !apart then v.key else builtins.toJSON ([ v.key ] ++ declared v ++ [ (namedAt v) ]);
  # a function `v` of the aspect `key`, applied: `id` is Gen's instance of that aspect at what it was given
  applied =
    key: v: id:
    if nodeData ? ${key} && written nodeData.${key} == written v then id else builtins.toJSON ([ id ] ++ written v);
}
