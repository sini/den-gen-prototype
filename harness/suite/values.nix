keys: tests: let
  show = d: v: let t = builtins.tryEval v; in
    if !t.success then "<throws>"
    else if builtins.isFunction v then "<function>"
    else if builtins.isPath v then toString v
    else if builtins.isList v then (if d == 0 then "[...]" else map (show (d - 1)) v)
    else if builtins.isAttrs v then
      (if (builtins.tryEval (v.type or null)).value == "derivation" then "<drv ${v.name or "?"}>"
       else if d == 0 then "{...}" else builtins.mapAttrs (_: show (d - 1)) v)
    else v;
  one = key: let
    v = builtins.foldl' (a: k: a.${k}) tests (builtins.filter builtins.isString (builtins.split "\\." key));
  in derivation { name = "value"; system = "x86_64-linux"; builder = "/bin/sh"; } // {
    meta = {
      inherit key;
      got = builtins.toJSON (show 6 v.expr);
      want = builtins.toJSON (if v ? expected && !(v.expected ? undefined) then show 6 v.expected else { expectedError = show 3 (v.expectedError or "none"); });
    };
  };
in builtins.listToAttrs (builtins.genList (i: { name = "c${toString i}"; value = one (builtins.elemAt keys i); }) (builtins.length keys))
