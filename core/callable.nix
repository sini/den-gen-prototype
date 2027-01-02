# What a configuration wrote as a function can be called as one where it reads it. The graph holds such an aspect as data (gen-rules' door),
# so what is read is that data with the call of the definitions themselves, and where it is written again the call is taken off.
{ lib }:
let
  # a function with what it asks for of `args`; for the rest it waits. One that names nothing is left alone
  bound = args: f: and:
    let
      formals = lib.functionArgs f;
      known = builtins.intersectAttrs formals args;
      missing = removeAttrs formals (builtins.attrNames args);
    in
    if known == { } then f else if missing == { } then and (f known) else lib.setFunctionArgs (rest: and (f (rest // known))) missing;
  # what an aspect is called with holds in all that is written in it
  given = args: v:
    if builtins.isList v then map (given args) v
    else if lib.isFunction v then bound args v (given args)
    else if !(builtins.isAttrs v) || v ? key || v ? _type then v
    else builtins.mapAttrs (n: x: if n == "includes" then given args x else if lib.isFunction x then bound args x lib.id else x) v;
in
rec {
  # `here`: the definitions; `beside`: what they say for whoever reads it (reserved-keys.nix). One function is called as it is. Of several,
  # and at the root, each that has all it needs is applied, and the others wait for the rest, as in Den
  call =
    root: here: beside: v:
    let
      one = builtins.length here == 1;
      fn = builtins.head here;
      applied = args: f: given args (if lib.isFunction f && lib.functionArgs f == { } then f args else f);
    in
    v
    // beside
    // {
      __callable = [ "__callable" "__functor" "__functionArgs" ] ++ builtins.attrNames beside;
      __functionArgs = if one then lib.functionArgs fn else { };
      __functor = _: if one && !root then fn else args: { inherit (v) name; includes = map (applied args) here; };
    };
  written = v: if builtins.isList v then map written v else if builtins.isAttrs v && v ? __callable then removeAttrs v v.__callable else v;
  isFunction = v: lib.isFunction v && !(v ? __callable);
}
