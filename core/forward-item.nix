{
  lib,
  gen,
  resolve,
}:
row: r: collected:
let
  raw = r.sourceAspect or { };
  handlers = builtins.mapAttrs (_: value: { state, ... }: {
    inherit state;
    resume = value;
  }) (row.context // (r.context or { }));
  fallback = raw // {
    __scopeHandlers = handlers // (raw.__scopeHandlers or { });
  };
  modules =
    if collected != [ ] || !(r ? sourceAspect) then
      collected
    else
      (resolve r.fromClass (
        if lib.isFunction raw then
          {
            includes = [ raw ];
            __scopeHandlers = handlers;
          }
        else
          fallback
      )).imports;
  dynamic = lib.isFunction r.path;
  top = !dynamic && r.path == [ ];
  adapter = r ? guard || r ? adaptArgs || r ? adapterModule || dynamic;
  source = (r.forwardMap or lib.id) { imports = modules; };
  formals = fn: if lib.isFunction fn then lib.functionArgs fn else { };
  argsFor = formals (r.guard or null) // formals (r.adaptArgs or null) // formals r.path;
  evaluated =
    args:
    let
      adapted = (r.adaptArgs or lib.id) args;
      extra = removeAttrs adapted (builtins.attrNames args);
      specialArgs =
        if !adapter then
          { }
        else if top then
          removeAttrs args [
            "config"
            "options"
            "lib"
          ]
          // extra
        else
          adapted;
      out =
        gen.bind.crossEval
          {
            inherit specialArgs;
            absorb = false;
          }
          args.lib
          {
            imports = lib.optional (r ? adapterModule) r.adapterModule ++ [ source ];
            config._module.freeformType = args.lib.types.lazyAttrsOf (r.type or args.lib.types.unspecified);
          };
      dest = if dynamic then r.path args else r.path;
      # A guard answers yes or no, or with what is done to the content (`_: _: lib.mkIf condition`). Which of the two is asked
      # under each name of the content, for the answer may read the configuration that the names belong to.
      gated =
        content:
        let
          answer = (r.guard or (_: true)) args;
          done = answer content;
          under =
            n: v:
            if !(builtins.isAttrs v) then
              throw "den: the guard of `${r.fromClass}` answers with a function that gives a ${builtins.typeOf v}, and not what is done to the content, such as `lib.mkIf condition`"
            else if v._type or null == "merge" then
              args.lib.mkMerge (map (under n) v.contents)
            else if v ? _type then
              v // { content = under n v.content; }
            else if removeAttrs v (builtins.attrNames content) != { } then
              throw "den: the guard of `${r.fromClass}` answers with `${builtins.head (builtins.attrNames (removeAttrs v (builtins.attrNames content)))}`, which is not in the content it was given"
            else
              v.${n} or (args.lib.mkMerge [ ]);
        in
        builtins.mapAttrs (
          n: v:
          if lib.isFunction answer then under n done
          else if builtins.isBool answer then args.lib.mkIf answer v
          else throw "den: the guard of `${r.fromClass}` answers with a ${builtins.typeOf answer}; it says true or false, or gives a function of the content, such as `lib.mkIf condition`"
        ) content;
    in
    {
      config = gated (
        lib.setAttrByPath dest (
          removeAttrs out.config [
            "_module"
            "warnings"
            "assertions"
          ]
        )
      );
    };
in
if adapter || r.evalConfig or false then
  lib.setFunctionArgs evaluated argsFor
else
  lib.setAttrByPath r.path { imports = [ source ]; }
