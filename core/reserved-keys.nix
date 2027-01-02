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
  # the definitions of one place that count, as the module system settles them
  standing = values: map (d: d.value) (lib.modules.mergeDefinitions [ ] lib.types.raw (map (value: { file = "<den>"; inherit value; }) values)).defsFinal;
  # A class as a configuration reads it: one definition as it is written, several joined key by key, with the rest (a function, a list, a module
  # with parts) as `imports`. Which definitions it was made of stands where a module says its file, for who delivers it (`definitionsOf`).
  classOf =
    place: given:
    let
      values = lib.concatMap (v: if made v then v._file.definitions else [ v ]) given;
      plain = v: builtins.isAttrs v && !(v ? _type || v ? __functor || v ? imports || v ? config || v ? options || v ? _file);
      join = vs:
        let here = standing vs; in
        if builtins.all plain here then lib.zipAttrsWith (_: join) here
        else if builtins.all builtins.isList here then lib.concatLists here
        else lib.last here;
      apart = lib.partition plain values;
    in
    if builtins.length values == 1 then builtins.head values
    else join ([ { } ] ++ apart.right)
      // lib.optionalAttrs (apart.wrong != [ ]) { imports = map (v: if builtins.isList v then { imports = v; } else v) apart.wrong; }
      // { _file = { __toString = _: place; definitions = values; }; };
  made = v: builtins.isAttrs v && v ? _file.definitions;
  definitionsOf = v: if made v then lib.concatMap lib.toList v._file.definitions else v;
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
