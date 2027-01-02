# The cells of Den's own suite (templates/ci) by name alone, and the file that defines each. No cell is evaluated: a cell is
# forced only as far as its `expr`'s presence. Read through the flake that inventory.zsh writes.
{ ci }:
let
  inputs = ci.inputs // {
    self = ci;
  };
  ev = inputs.nixpkgs.lib.evalModules {
    specialArgs = { inherit inputs; };
    modules = [ (inputs.import-tree "${ci.outPath}/modules") ];
  };
  leaves =
    prefix: v:
    if builtins.isAttrs v && (v._type or null) == "merge" then
      builtins.concatMap (leaves prefix) v.contents
    else if builtins.isAttrs v && (v._type or null) == "override" then
      leaves prefix v.content
    else if builtins.isAttrs v && v ? _type then
      throw "inventory: ${builtins.concatStringsSep "." prefix} is a ${v._type}"
    else if builtins.isAttrs v && !(v ? expr) then
      builtins.concatMap (k: leaves (prefix ++ [ k ]) v.${k}) (builtins.attrNames v)
    else
      [ (builtins.concatStringsSep "." prefix) ];
in
{
  all = leaves [ ] ev.config.flake.tests;
  defs = map (d: {
    inherit (d) file;
    names = leaves [ ] d.value;
  }) ev.options.flake.tests.definitionsWithLocations;
}
