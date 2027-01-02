# Verify the author's arguments before a receiver materializes them.
{ h, denSrc, ... }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    inherit den;
    self = { };
    nixpkgs.lib = lib;
  };
  d =
    (lib.evalModules {
      specialArgs = { inherit inputs; };
      modules = [ den.flakeModule ];
    }).config.den;
  native = import ../../batteries/forward.nix {
    inherit lib;
    classes = d.classes;
    policy = d.lib.policy;
  };
  test =
    f:
    let
      at = {
        dest = "runtime";
        enabled = true;
      };
      accepted = value: if builtins.isBool value then value else (value { seen = true; }).seen or false;
      old = map (
        x:
        let
          v = x.meta.__forward;
        in
        {
          inherit (v) fromClass intoClass;
          into = v.intoPathFn at;
          accept = accepted (v.guardFn at);
          reject = accepted (v.guardFn (at // { enabled = false; }));
          adapted = (v.adaptArgsFn at).bound or null;
          mapped = (v.mapModule { }).mark or null;
          receiver = v.receiver or null;
          evalConfig = v.evalConfig;
        }
      ) (d.batteries.forward f).includes;
      new = map (x: {
        inherit (x) fromClass intoClass;
        into = if lib.isFunction x.path then x.path at else x.path;
        accept = if x ? guard then x.guard at else true;
        reject = if x ? guard then x.guard (at // { enabled = false; }) else true;
        adapted = if x ? adaptArgs then (x.adaptArgs at).bound or null else null;
        mapped = if x ? mapModule then (x.mapModule { }).mark or null else null;
        receiver = x.receiver or null;
        evalConfig = x.evalConfig or false;
      }) (native f).items;
      read =
        x:
        let
          t = builtins.tryEval (builtins.deepSeq x x);
        in
        if t.success then t.value else "REFUSED";
    in
    {
      native = read new;
      today = read old;
    };
  base = {
    each = [
      { name = "first"; }
      { name = "second"; }
    ];
    fromClass = i: i.name;
    intoClass = _: "nixos";
  };
  guarded = base // {
    intoPath = i: { dest, ... }: [
      dest
      i.name
    ];
    guard = { enabled, ... }: i: enabled && i.name == "first";
    adaptArgs = args: item: args // { bound = item.name; };
    mapModule = i: m: m // { mark = i.name; };
    receiver.name = "box";
    evalConfig = true;
  };
in
{
  plain = test base;
  nested = test (base // { intoPath = i: [ i.name ]; });
  simpleGuard = test (base // { guard = { enabled, ... }: enabled; });
  adapter = test guarded;
  reversed = test (guarded // { each = lib.reverseList base.each; });
  missing = test (removeAttrs base [ "intoClass" ]);
  none = test { each = [ ]; };
}
