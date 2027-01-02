# `den.reservedKeys`: keys an aspect carries for whoever reads it. Each is a facet of Gen's declared vocabulary, so it is no class, no
# attribute and no nested aspect, and no reader of the graph opens it.
{
  lib,
  merge,
  # how many names stand before an aspect at the root of its tree, itself included
  root ? 1,
}:
rec {
  # several definitions, key by key; lists are concatenated
  together =
    values:
    let
      joined = a: b:
        if builtins.isAttrs a && builtins.isAttrs b then a // builtins.mapAttrs (n: v: if a ? ${n} then joined a.${n} v else v) b
        else if builtins.isList a && builtins.isList b then a ++ b
        else b;
    in
    lib.foldl' joined (builtins.head values) (builtins.tail values);
  # What several definitions give, as in Den: of an aspect at the root, or one that is provided there, the last one; deeper down all of
  # them. `at`: the aspect's place
  settled =
    at: values:
    let
      above = at: lib.take (builtins.length at - 2) at;
      own = at: builtins.length at == root || builtins.length at > root + 1 && builtins.elem (lib.last (lib.init at)) [ "provides" "_" ] && own (above at);
    in
    if values == [ ] then throw "den: `${builtins.concatStringsSep "." at}` has a reserved key whose every definition is switched off (`mkIf`)"
    else if own at then lib.last values
    else together values;
  # What is an aspect in a value, without what says nothing an aspect says, as an option does not; null where nothing is. `isContent`: the
  # names whose content is delivered
  aspectsOf =
    { isContent, isStructuralKey }:
    let
      property = v: builtins.elem (v._type or null) [ "if" "override" "order" "merge" ];
      within = v: if v._type or null == "merge" then v.contents else if property v then [ v.content ] else builtins.attrValues v;
      closed = v: !(builtins.isAttrs v) || v ? key || v ? _type && !(property v);
      # a module's own parts, where it is written as one
      parts = v: if v ? options then [ "options" "config" "imports" ] else [ ];
      # by the names alone, where one decides: what is delivered is not looked at
      speaks = v: lib.isFunction v || v ? key && v ? id_hash || !(closed v) && (!(property v) && builtins.any isContent (builtins.attrNames v) || builtins.any speaks (within (removeAttrs v (parts v))));
      go = v:
        if !(speaks v) then null
        else if closed v || lib.isFunction v then v
        else if v._type or null == "merge" then v // { contents = builtins.filter (c: c != null) (map go v.contents); }
        else if property v then v // { content = go v.content; }
        else builtins.mapAttrs (n: x: if isContent n || isStructuralKey n then x else go x) (lib.filterAttrs (n: x: isContent n || isStructuralKey n || speaks x) (removeAttrs v (parts v)));
    in
    go;
  type = merge.mkOptionType {
    name = "den-reserved";
    description = "a value kept as it is written";
    merge = loc: defs: settled (lib.init loc) (map (d: d.value) defs);
  };
  facet = {
    category = "facet";
    option = merge.mkOption {
      inherit type;
      default = null;
      description = "kept for whoever reads the aspect";
    };
  };
}
