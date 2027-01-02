{ lib, den }:
{
  inspect =
    { kind, context }:
    let
      ctx = context // {
        __entityKind = kind;
      };
      matches =
        _: p:
        lib.all (n: n.optional || ctx ? ${n.key}) (
          lib.mapAttrsToList (key: optional: { inherit key optional; }) (lib.functionArgs p.fn)
        );
      inspectOne =
        _: p:
        let
          call = builtins.tryEval (p.fn ctx);
          resolutions = builtins.filter (e: e.__policyEffect or null == "resolve" && e.value != { }) (
            lib.toList (if call.success then call.value else [ ])
          );
          first = lib.head (resolutions ++ [ { value = { }; } ]);
          keys = builtins.attrNames first.value;
          new = lib.remove kind keys;
          candidates = if new == [ ] then keys else new;
          targetKey =
            first.__targetKind
              or (lib.findFirst (k: den.schema ? ${k}) (lib.head (candidates ++ [ kind ])) candidates);
        in
        {
          inherit targetKey;
          targets = map (e: e.value) resolutions;
          from = kind;
          to = targetKey;
          as = "";
          routing = if targetKey == kind then "sibling" else "child";
        };
    in
    lib.mapAttrs inspectOne (lib.filterAttrs matches den.policies);
}
