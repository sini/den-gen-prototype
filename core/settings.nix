# An aspect's `settings`: the options it declares for the hosts that carry them, and a host's `settings` read against them.
# On an aspect the value is a facet: a bare attribute set of options, or a module (`options`, `config`, `imports`), kept
# verbatim and unforced, one entry per definition, so an aspect written in several files declares in each. The type of a
# host's `settings` mirrors the aspect tree: `settings.<aspect>.<nested aspect>.<option>`. The module system merges the
# declarations, refusing an option declared twice, and reads each option of a host lazily.
{ lib, merge }:
let
  empty = p: {
    inherit p;
    own = [ ];
    children = { };
  };
  insert =
    node: at: defs:
    if at == [ ] then
      node // { own = defs; }
    else
      let
        k = builtins.head at;
      in
      node
      // {
        children = node.children // {
          ${k} = insert (node.children.${k} or (empty (node.p ++ [ k ]))) (builtins.tail at) defs;
        };
      };
  # a definition names its aspect and its place among that aspect's definitions
  declaration = at: i: d: {
    _file = "den.aspects.${builtins.concatStringsSep "." at}.settings#${toString i} (${d.file})";
    imports = [
      (
        if lib.isFunction d.value || d.value ? options || d.value ? config || d.value ? imports then
          d.value
        else
          { options = d.value; }
      )
    ];
  };
  moduleOf = node: {
    imports = lib.imap0 (declaration node.p) node.own;
    options = builtins.mapAttrs (
      k: child:
      lib.mkOption {
        type = lib.types.submodule (moduleOf child);
        default = { };
        description = "Settings under ${k}";
      }
    ) node.children;
  };
in
{
  facet = {
    category = "facet";
    option = merge.mkOption {
      default = null;
      description = "options this aspect declares for a host's `settings`";
      type = merge.mkOptionType {
        name = "den-settings";
        description = "settings declarations";
        merge = _: defs: builtins.filter (d: d.value != null) (map (d: { inherit (d) file value; }) defs);
      };
    };
  };
  # declared: [ { at = <aspect path>; settings = [ { file; value; } ]; } ]
  # -> null where no aspect declares settings, else: option path -> definitions -> the settings
  read =
    declared:
    let
      stated = builtins.filter (d: d.settings != [ ]) declared;
      tree = lib.foldl' (t: d: insert t d.at d.settings) (empty [ ]) stated;
    in
    if stated == [ ] then
      null
    else
      prefix: defs:
      (merge.evalModuleTree {
        inherit prefix;
        specialArgs = { inherit lib; };
      } ([ (moduleOf tree) ] ++ defs)).config;
}
