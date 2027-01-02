{
  gen,
  lib,
  cnf,
  policy,
  # where a policy is declared -> its node in the tree, or null
  policyNode ? _: null,
  isKind,
  # what a call gave says who it is before anything here writes into it (core/occurrence.nix)
  settled ? v: v,
}:
let
  make = gen.aspects.mkIncludeElement cnf "policy";
  # the function stands in a list: gen-rules' loader lowers a function it finds in an attribute of an includes element, and
  # this one is the policy door's to register (core/effect-rows.nix)
  mkPolicy =
    name: fn:
    make {
      inherit name;
      fn = [ fn ];
    };
  # A policy stands where it is listed: one that is declared is an aspect of the tree, and a list names it; any other is a part of the
  # list itself. Either is a function of `denLate`, by which a scope says what it brings there (core/late.nix).
  stand = el: let node = policyNode el.payload; in if node != null then node else { denLate, ... }: denLate el;
  standing = el: { denLate, ... }: denLate el;
  # what a function gives: effects, and whatever else it lists is included, a list in the list as its entries and null as nothing
  effects = r: map (e: if e ? __policyEffect then e else policy.include e) (builtins.filter (e: e != null) (lib.flatten r));
  # a function that gives a list is a policy where it stands, and that is where the function is listed (`hoisted`)
  listing = r: standing (make { name = "<inline>"; content = true; hoisted = true; fn = [ ({ ... }: effects r) ]; });
  # data of an aspect may hold functions, and what a function gives may not: there it is carried as an element beside the rest
  carrying = data: make { inherit data; };
  # a function that takes a name only policies give waits for it as a policy does, and what it gives stands where it is listed. So does one
  # that `lib.setFunctionArgs` made, which Gen takes at no such place. A set that says anything beside its call stays Gen's to refuse
  reading = isNative: v: let formals = lib.functionArgs v; in if (builtins.isFunction v || builtins.attrNames v != [ "__functionArgs" "__functor" ]) && builtins.all isNative (builtins.attrNames formals) then v else
    standing (make { name = "<function>"; content = true; fn = [ (lib.setFunctionArgs (args: effects (v args)) formals) ]; });
  originOf = (import ./policy-origin.nix).path;
  # the node a policy has in the tree, or null
  nodeOf = v: policyNode { inherit (v) name; origin = originOf v; };
  # an entry of a list, as the tree holds it
  placed = loose: v: map (e: if !loose && builtins.isAttrs e && e.__includeElement or false && !(e.payload ? at || e.payload ? data) then stand e else e) (elementIn loose v);
  conditional = import ./conditional.nix { inherit lib; };
  callable = import ./callable.nix { inherit lib; };
  # over a part the condition itself says what it needs; a policy whose names are not all here waits, as any other does not fire
  # `loose`: written in content that is resolved by itself, where no policy fires. There a condition is a function of the scope as a
  # whole (core/asked.nix)
  whenPart =
    loose: pred: part:
    if loose then
      { denScope, ... }: {
        # what is left may hold no condition: its result is read as an aspect
        includes = lib.optionals (conditional.holds { inherit isKind; where = "a scope's own content"; } denScope pred) (elementIn loose part);
      }
    else make {
      name = "<when>"; content = true;
      fn = [ (ctx: lib.optionals (conditional.holds { inherit isKind; where = "an entity's own aspects"; } ctx pred) [ (policy.include part) ]) ];
    };
  when =
    pred: value:
    let
      wrap =
        x:
        let
          inner =
            if x.__includeElement or false then
              builtins.head x.payload.fn
            else if x.__isPolicy or false then
              x.fn
            else if callable.isFunction x then
              x
            else
              _: [ (policy.include x) ];
          args = lib.zipAttrsWith (_: builtins.all lib.id) [
            (lib.functionArgs pred)
            (lib.functionArgs inner)
          ];
        in
        mkPolicy "<when>" (
          ctx:
          if builtins.all (k: args.${k} || ctx ? ${k}) (builtins.attrNames args) && pred ctx then
            inner ctx
          else
            [ ]
        );
    in
    if builtins.isList value then map wrap value else wrap value;
  # Apply the same conversion at the aspect result boundary before the Gen
  # guard looks through a returned policy as if it were another aspect.
  lowerRegistrations = builtins.mapAttrs (
    _:
    builtins.mapAttrs (
      _: reg:
      if !(reg ? fn) then
        reg
      else
        reg
        // {
          fn = lib.setFunctionArgs (
            args:
            let
              result = reg.fn args;
            in
            if builtins.isList result then
              { includes = [ (listing result) ]; }
            else
              returned result
          ) (lib.functionArgs reg.fn);
        }
    )
  );
  # Check the returned aspect before Gen validates functions inside its metadata.
  returned =
    v:
    if v ? key || v ? __includeElement || v ? __functor then
      v
    else if v ? meta.handleWith then
      throw "den: meta.handleWith is no longer supported"
    else if v ? includes && builtins.isList v.includes then
      settled v // { includes = lib.concatMap (x: map returned (placed false x)) v.includes; }
    else
      v;
  # Lower only policy sites. Preserve the module system's handling of other properties.
  entry = entryIn false;
  entryIn =
    loose: v:
    if builtins.isAttrs v && v ? includes && builtins.isList v.includes then
      settled v // { includes = lib.concatMap (elementIn loose) v.includes; }
    else
      v;
  element = elementIn false;
  elementIn =
    loose: v:
    if builtins.isList v then
      lib.concatMap (elementIn loose) v
    else if v.__isPolicy or false then
      [
        (
          make {
            inherit (v) name;
            origin = originOf v;
            channel = (import ./policy-origin.nix).isChannel v;
            strict = v.__strict or false;
            value = [ v ];
            fn = [ v.fn ];
          }
        )
      ]
    else if v ? meta.guard && v ? meta.aspects then
      map (
        part:
        if part.__includeElement or false || part.__isPolicy or false || callable.isFunction part then when v.meta.guard part else whenPart loose v.meta.guard part
      ) v.meta.aspects
    else if
      v._type or null == "if" && (v.content.__includeElement or false || v.content.__isPolicy or false)
    then
      if v.condition then elementIn loose v.content else [ ]
    else if
      builtins.isAttrs v
      && !(v ? key || v ? __functor || v ? __includeElement || v ? _type)
      && v ? includes
    then
      [ (entryIn loose v) ]
    else
      [ v ];
in
{
  inherit
    mkPolicy
    when
    entry
    element
    elementIn
    placed
    standing
    reading
    carrying
    listing
    nodeOf
    lowerRegistrations
    ;
}
