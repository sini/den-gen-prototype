{
  lib,
  classes,
  policy,
}:
spec:
let
  one =
    item:
    let
      fromClass = spec.fromClass item;
      destination = classes.${fromClass}.forwardTo or null;
      intoClass =
        if spec ? intoClass then
          spec.intoClass item
        else if destination != null then
          destination.class
        else
          throw "forward: no intoClass for fromClass=${fromClass}";
      path = if spec ? intoPath then spec.intoPath item else destination.path or [ ];
      specialize =
        fn:
        lib.setFunctionArgs (
          args:
          let
            result = fn args;
          in
          if lib.isFunction result then result item else result
        ) (lib.functionArgs fn);
      opts = builtins.intersectAttrs {
        receiver = null;

        evalConfig = null;
      } spec;
    in
    opts
    // {
      inherit fromClass intoClass path;
    }
    // lib.optionalAttrs (spec.guard or null != null) { guard = specialize spec.guard; }
    // lib.optionalAttrs (spec.adaptArgs or null != null) { adaptArgs = specialize spec.adaptArgs; }
    // lib.optionalAttrs (spec ? mapModule) { mapModule = spec.mapModule item; }
    // lib.optionalAttrs (spec ? fromAspect) { sourceAspect = spec.fromAspect item; }
    // lib.optionalAttrs (spec ? fromCtx) { context = spec.fromCtx item; }
    // lib.optionalAttrs (spec.adapterModule or null != null) {
      adapterModule =
        if lib.isFunction spec.adapterModule then spec.adapterModule item else spec.adapterModule;
    };
  items = map one spec.each;
in
{
  inherit items;
  effects =
    _:
    map (
      x:
      policy.route (
        (removeAttrs x [ "mapModule" ])
        // {
          forwardItem = true;
        }
        // lib.optionalAttrs (x ? mapModule) { forwardMap = x.mapModule; }
      )
    ) items;
  forwardsDecl = map (
    x:
    if
      builtins.attrNames x != [
        "fromClass"
        "intoClass"
        "path"
      ]
      || !builtins.isList x.path
    then
      throw "den: forward from ${x.fromClass} requires the receiver or adapter policy"
    else
      {
        inherit (x) fromClass intoClass;
        intoPath = x.path;
      }
  ) items;
}
