# What `policy.when` gives for a part or an aspect: `{ meta.guard; meta.aspects; }`, content behind a condition. What an entity
# includes by itself is lowered before the graph is built (policy-elements.nix). Every other list, of a scope a policy opened, of what
# a policy includes or a function returns, is read as it was written, and what stands behind a condition there is read here.
{ lib }:
rec {
  is = v: builtins.isAttrs v && !(v ? key) && v ? meta.guard && v ? meta.aspects;
  # Whether the condition holds in `context`. A name only another kind of scope has is not here, and that decides it. A name nobody is
  # known to give decides nothing.
  holds =
    { isKind, where }:
    context: test:
    let
      args = lib.functionArgs test;
      absent = builtins.filter (n: !args.${n} && !(context ? ${n})) (builtins.attrNames args);
      unknown = builtins.filter (n: !(isKind n)) absent;
    in
    if unknown != [ ] then
      throw "den: a condition (`policy.when`) at ${where} asks for `${builtins.head unknown}`, which this scope does not hold; it holds ${
        builtins.concatStringsSep ", " (builtins.attrNames (removeAttrs context [ "self" ]))
      }"
    else
      absent == [ ] && test (builtins.mapAttrs (kind: value: (import ./early-binding.nix).supply value (_:
        throw "den: pending hasAspect for ${kind} while a condition at ${where} is decided; ${(import ./early-binding.nix).instead}"
      )) context);
  # A list as it stands where the conditions in it are decided.
  open =
    at: context: vs:
    if !(builtins.any (v: builtins.isList v || is v) vs) then
      vs
    else
      lib.concatMap (
        v:
        if builtins.isList v then
          open at context v
        else if is v then
          lib.optionals (holds at context v.meta.guard) (open at context v.meta.aspects)
        else
          [ v ]
      ) vs;
}
