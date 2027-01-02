# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
# Public constructors. Only registration turns a policy into a Gen include element.
{
  lib,
  attributes ? { },
  kindById ? { },
  registered ? lib.id,
}:
let
  callable = import ./callable.nix { inherit lib; };
  targeted = value: if value ? receiver then value // { receiver = registered value.receiver; } else value;
  mkPolicy = name: fn: {
    __isPolicy = true;
    inherit name fn;
  };
  registry = lib.mkOption {
    type = lib.types.lazyAttrsOf (
      lib.mkOptionType {
        name = "policyFunction";
        description = "policy function returning a list of effects";
        check = v: lib.isFunction v || (v.__isPolicy or false);
        merge =
          loc: defs:
          let
            name = lib.last loc;
            v = (lib.last defs).value;
            origin = import ./policy-origin.nix;
            place = origin.declare loc (lib.last defs).file name;
          in
          if v.__isPolicy or false then removeAttrs v [ "__declared" ] // place v.fn else place v;
      }
    );
    default = { };
    description = "Policy registrations. A policy acts where included.";
  };
  wrap =
    p:
    if p.__isPolicy or false then
      p
    else if callable.isFunction p then
      mkPolicy "<inline>" p
    else
      mkPolicy "<effect>" (_: [ (if p ? __policyEffect then p else include p) ]);
  many = f: x: if builtins.isList x then map f x else f x;
  predicate =
    test: p:
    let
      inner = wrap p;
      args = lib.zipAttrsWith (_: builtins.all lib.id) [
        (lib.functionArgs test)
        (lib.functionArgs inner.fn)
      ];
      eligible = ctx: builtins.all (n: args.${n} || ctx ? ${n}) (builtins.attrNames args);
      core = mkPolicy inner.name (
        lib.setFunctionArgs (ctx: if eligible ctx && test ctx then inner.fn ctx else [ ]) args
      );
    in
    core
    // (import ./policy-origin.nix).copy inner
    // {
      __denWrap = {
        inherit core;
        wraps = inner;
      };
    };
  include = {
    __functor = _: aspect: {
      __policyEffect = "include";
      value = aspect;
    };
    at = receiver: aspect: (include aspect) // { __at = receiver; };
    atClass =
      class: receiver: aspect:
      (include.at receiver aspect) // { __atClass = class; };
  };
  resolveAt =
    kind: includes: value:
    {
      __policyEffect = "resolve";
      inherit value includes;
    }
    // lib.optionalAttrs (kind != null) { __targetKind = kind; };
  deliver =
    {
      from,
      to,
      at ? [ ],
      mode ? "merge",
      guard ? null,
      adaptArgs ? null,
      __extra ? { },
    }:
    if
      !(builtins.elem mode [
        "merge"
        "nest"
        "verbatim"
      ])
    then
      throw "den: deliver: mode must be one of merge|nest|verbatim, got '${toString mode}'"
    else if from ? module then
      if mode == "verbatim" then
        throw ''den: deliver: mode "verbatim" applies to class sources (collected modules), not module sources''
      else
        {
          __policyEffect = "provide";
          value = {
            class = to;
            inherit (from) module;
            path = at;
          }
          // __extra;
        }
    else
      {
        __policyEffect = "route";
        value = {
          fromClass = from;
          intoClass = to;
          path = at;
          reinstantiate = mode == "verbatim";
        }
        // lib.optionalAttrs (guard != null) { inherit guard; }
        // lib.optionalAttrs (adaptArgs != null) { inherit adaptArgs; }
        // __extra;
      };
  policy = {
    inherit mkPolicy include deliver;
    exclude = value: {
      __policyEffect = "exclude";
      inherit value;
    };
    provide =
      x:
      deliver {
        from.module = x.module;
        to = x.class;
        at = x.path or [ ];
        __extra = removeAttrs x [
          "module"
          "class"
          "path"
        ];
      };
    instantiate = value: {
      __policyEffect = "instantiate";
      inherit value;
    };
    resolve = {
      __functor = _: resolveAt null [ ];
      withIncludes = resolveAt null;
      to = {
        __functor = _: kind: resolveAt kind [ ];
        withIncludes = resolveAt;
      };
      shared = throw "den: `policy.resolve.shared` was removed";
    };
    route =
      x:
      if x ? intoPath && x ? path then
        throw "den: policy.route: pass either `intoPath` or `path`, not both"
      else
        deliver {
          from = x.fromClass or "?";
          to = x.intoClass or "?";
          at = x.intoPath or (x.path or [ ]);
          mode = if x.reinstantiate or false then "verbatim" else "merge";
          guard = x.guard or null;
          adaptArgs = x.adaptArgs or null;
          __extra = removeAttrs x [
            "fromClass"
            "intoClass"
            "path"
            "intoPath"
            "guard"
            "adaptArgs"
            "reinstantiate"
          ];
        };
    spawn =
      {
        classes ? null,
      }:
      {
        __policyEffect = "spawn";
        value = { inherit classes; };
      };
    pipelineOnly =
      v:
      assert lib.isFunction v || builtins.isAttrs v;
      (if builtins.isAttrs v then v else { __functor = _: v; }) // { collisionPolicy = "class-wins"; };
    strict =
      p:
      p
      // {
        __strict = true;
      }
      // (import ./policy-origin.nix).copy p;
    when =
      test:
      many (
        p:
        if p.__isPolicy or false || callable.isFunction p then
          predicate test p
        else
          {
            name = "<when>";
            meta.guard = test;
            meta.aspects =
              let effect = p.__policyEffect or null;
              in if effect == "include" then [ p.value ]
              else if effect == null then [ p ]
              else throw "den: policy.when does not support ${effect} effect descriptors — only include and inline aspects";
            includes = [ ];
          }
      );
    for =
      targets:
      let
        hashes = lib.filter (x: x != null) (map (x: (registered x).id_hash or null) (lib.toList targets));
        kindOf =
          id:
          kindById.${id} or (
            let
              split = lib.splitString ":" id;
            in
            if builtins.length split > 1 then builtins.head split else null
          );
        kinds = lib.unique (builtins.filter (k: k != null) (map kindOf hashes));
        matches =
          ctx:
          builtins.any (n: builtins.elem (ctx.${n}.id_hash or null) hashes) (
            if kinds == [ ] then builtins.attrNames ctx else kinds
          );
      in
      many (predicate (lib.setFunctionArgs matches (lib.genAttrs kinds (_: builtins.length kinds > 1))));
    pipe =
      lib.genAttrs [ "filter" "transform" "for" "collect" "collectAll" "broadcast" ] (
        name: fn: {
          __pipeStage = name;
          inherit fn;
        }
      )
      // {
        from = p: stages: {
          __policyEffect = "pipe";
          value = {
            pipeName = if builtins.isAttrs p then p.name else p;
            inherit stages;
          };
        };
        fold = fn: init: {
          __pipeStage = "fold";
          inherit fn init;
        };
        append = value: {
          __pipeStage = "append";
          inherit value;
        };
        to = aspects: {
          __pipeStage = "to";
          inherit aspects;
        };
        as = targetPipeName: {
          __pipeStage = "as";
          inherit targetPipeName;
        };
        expose.__pipeStage = "expose";
        withProvenance.__pipeStage = "withProvenance";
      };
  };
  # The registry keeps the original function. The door sees the declared Gen constructors.
  lower =
    d:
    let
      e = d.__policyEffect or null;
      p = (import ./effects.nix).policy;
    in
    if e == null then
      d
    else if e == "spawn" then
      p.provide { spawn = d.value; }
    else if e == "pipe" then
      p.provide { pipe = d.value; }
    else if e == "route" then
      let
        inherit (d.value) fromClass intoClass;
        quirk = lib.findFirst (c: attributes ? ${c}) null [
          fromClass
          intoClass
        ];
      in
      if quirk != null then
        throw "den: the route from ${fromClass} to ${intoClass} names den.attributes.${quirk}. Routes move class content only."
      else
        p.provide (
          {
            route = d.value;
            class = intoClass;
          }
          // builtins.intersectAttrs {
            receiver = null;
            appendToParent = null;
          } (targeted d.value)
        )
    else if e == "provide" then
      p.provide (targeted d.value)
    else if e == "include" then
      if d ? __atClass then
        p.include.atClass d.__atClass (registered d.__at) d.value
      else if d ? __at then
        p.include.at (registered d.__at) d.value
      else
        p.include d.value
    else if e == "instantiate" then
      # `origins`: the entity that the builder asked for, and the `pkgs`, were registered with, null for one of the request's own (`marked`, kernel.nix)
      let target = registered d.value; in
      p.instantiate (target // {
        origins = builtins.mapAttrs (_: v: let r = builtins.tryEval (if v ? __denOrigin then v.__denOrigin v else null); in if r.success then r.value else null) (builtins.intersectAttrs { instantiate = null; pkgs = null; } target);
      })
    else if e == "resolve" && d ? __targetKind then
      p.provide {
        scopeTarget = d.__targetKind;
        bindings = builtins.mapAttrs (_: registered) d.value;
        scopeIncludes = d.includes or [];
      }
    else if e == "exclude" then p.provide { cut = [ d.value ]; }
    else if e == "resolve" && !(d ? __targetKind) then
      if d.includes == [ ] then p.resolve d.value else p.resolve.withIncludes d.includes d.value
    else
      throw "den: policy effect ${e} has no receiving route yet";
in
{
  inherit registry policy lower;
}
