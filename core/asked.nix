# An aspect function that asks for a name nobody declares: a value a policy binds, or `system`. The scope it is applied in knows the
# name; the aspect is read before any scope is found. Until then the function asks for its scope as a whole, `denScope`.
{ lib }:
{
  scope = "denScope";
  # `known`: the names a function may ask for by themselves. `classes`: what an aspect can have content of
  # A name this scope lacks and one beside it gives is decided: the function is not for this scope. A name nobody gives is refused
  # (a design rule of this project).
  wrap =
    { known, classes }: fn:
    let
      formals = lib.functionArgs fn;
      needed = builtins.filter (n: !formals.${n}) (builtins.attrNames formals);
      foreign = builtins.filter (n: !(known ? ${n})) needed;
      asks =
        name:
        let
          place = builtins.unsafeGetAttrPos name formals;
        in
        "den: an aspect function${lib.optionalString (place != null) " at ${place.file}:${toString place.line}"} asks for `${name}`";
    in
    if foreign == [ ] then
      fn
    else
      { denScope, ... }:
      if denScope == null then
        throw "${asks (builtins.head foreign)}, which nobody declares, and an entity's own aspects are read before its policies bind anything; where a policy binds it, include the function from a policy that asks for `${builtins.head foreign}`"
      else
      let
        absent = builtins.filter (n: !(denScope ? ${n})) needed;
        unbound = builtins.filter (n: !(known ? ${n})) absent;
      in
      # without one of the declared names it is not for this scope, as any aspect function
      if builtins.length absent > builtins.length unbound || builtins.any (n: (denScope.__beside or { }) ? ${n}) unbound then
        { }
      else if unbound != [ ] then
        let
          refusal = throw "${asks (builtins.head unbound)}, which nothing gives where it is applied; the scope holds ${builtins.concatStringsSep ", " (builtins.attrNames (removeAttrs denScope [ "__beside" ]))}";
        in
        # An entity's scope is read for that entity. The outputs of all systems are listed together, before anyone says which is
        # asked for: there the refusal stands as content, of every class since what the function has is not known, and is met by
        # who reads that system.
        if denScope ? system && !(denScope ? host || denScope ? home || denScope ? user) then
          lib.genAttrs classes (_: { ... }: refusal)
        else
          refusal
      else
        fn (builtins.intersectAttrs formals denScope);
  # a scope's context with the scope itself in it
  given =
    sourceId:
    {
      context,
      sources,
      beside ? { },
    }:
    {
      context = context // {
        denScope = removeAttrs context [ "self" ] // (if beside == { } then { } else { __beside = beside; });
      };
      sources = sources // {
        denScope = sourceId (builtins.toJSON sources);
      };
    };
}
