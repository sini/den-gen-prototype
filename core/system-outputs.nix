{
  gen,
  lib,
  resolve,
  mergeable,
  specialArgs,
  classNames,
  systemScopes,
  # scope -> declaration -> module -> the module, reading the attributes of that scope
  readerAt,
  contentOfSystem,
  isScope,
}:
let
  decide = import ./decide.nix { inherit lib gen; };
  classes = lib.genAttrs classNames (_: null);
  # Every name that a system or a scope created below one holds. Names alone: that a scope is known at all says them.
  beside = builtins.foldl' (acc: f: acc // builtins.mapAttrs (_: _: true) (removeAttrs f.bound.context [ "self" ])) { } (
    lib.concatMap scopesIn (builtins.attrValues systemScopes)
  );
  # What one scope gives of a class, without what is excluded there.
  contentAt =
    f:
    let
      context = removeAttrs f.bound.context [ "self" ];
      # a class function of an aspect is given what the scope holds of what it asks for, as it stands nowhere else
      given = v: let formals = if lib.isFunction v then lib.functionArgs v else { }; own = builtins.intersectAttrs formals context; in
        if own != { } then lib.setFunctionArgs (args: v (args // own)) (removeAttrs formals (builtins.attrNames own)) else if v ? imports then v // { imports = map given v.imports; } else v;
      # each thing that stands there by itself: who brought it, and what was cut, is decided
      held = found: map (v: builtins.mapAttrs (_: given) (builtins.intersectAttrs classes v) // lib.optionalAttrs (v ? meta.denCall) { meta = { inherit (v.meta) denCall; }; })
        (builtins.filter builtins.isAttrs (map decide.valueOf (decide.below found)));
      includes = builtins.filter (v: v != { }) (lib.optionals (f.graph != null) (held f.lists) ++ lib.concatMap (d: if d.payload ? module then [ { ${d.payload.class} = d.payload.module; } ] else lib.optionals (d ? found) (held d.found)) f.fired)
        # A name that no system and no scope below one holds is refused. The outputs of all systems are listed together, before
        # anyone says which is asked for: the refusal stands as content of every class, and is met by who reads that system.
        ++ lib.concatMap (x: map (n: lib.genAttrs classNames (_: { ... }: throw (unheldAt x n))) (builtins.filter (n: !(beside ? ${n})) x.needs)) f.unmet;
      unheldAt = x: n: let at = builtins.unsafeGetAttrPos n (lib.functionArgs x.fn); in
        "den: an aspect function${lib.optionalString (at != null) " at ${at.file}:${toString at.line}"} asks for `${n}`, which nothing gives where it is applied; the scope holds ${builtins.concatStringsSep ", " (builtins.attrNames context)}";
      excludes = builtins.filter (ref: !(ref.__isPolicy or false)) f.excluded;
      root = {
        includes = if excludes == [ ] then includes else [ { inherit includes excludes; } ];
        __scopeSources = f.bound.sources;
        __scopeBeside = beside;
        __scopeReader = readerAt f;
        __scopeHandlers = builtins.mapAttrs (_: value: { state, ... }: {
          inherit state;
          resume = value;
        }) context;
      };
    in
    class: lib.optionals (includes != [ ]) (builtins.seq f.settledHere (resolve class root).imports);
  # a system's own scope, and those policies created in it
  scopesIn = f: [ f ] ++ lib.concatMap scopesIn (lib.filter isScope f.children);
  at =
    f:
    let
      contents = map contentAt (scopesIn f);
      sources = lib.genAttrs classNames (
        class: lib.concatMap (content: content class) contents ++ contentOfSystem f.name class
      );
      deliver =
        d:
        let
          r = d.payload.route or { };
          args = specialArgs // {
            inherit lib;
            config.flake = outputs;
          };
          source = sources.${r.fromClass};
          placed =
            if r ? instantiate then
              r.instantiate ({ modules = source; } // (r.adaptArgs or (_: { })) { })
            else if r.reinstantiate or false then
              { imports = source; }
            else
              removeAttrs value.config [
                "warnings"
                "assertions"
              ];
          value =
            gen.bind.crossEval
              {
                specialArgs = if r ? adaptArgs then r.adaptArgs args else specialArgs;
                absorb = false;
              }
              lib
              {
                imports = source;
                config._module.freeformType = lib.types.lazyAttrsOf mergeable;
              };
        in
        if r.intoClass or null != "flake" then
          [ ]
        else if !(sources ? ${r.fromClass}) then
          throw "den: route from undeclared class `${r.fromClass}`"
        else if source == [ ] || !(r.guard or (_: true) args) then
          [ ]
        else if r.path == [ ] then
          [ (placed.flake or { }) ]
        else if builtins.head r.path != "flake" then
          throw "den: system route requires a flake path"
        else
          [ (lib.setAttrByPath (builtins.tail r.path) placed) ];
    in
    lib.concatMap deliver f.fired;
  entries = lib.concatMap at (builtins.attrValues systemScopes);
  outputs =
    if entries == [ ] then
      { }
    else
      mergeable.merge [ "flake" ] (
        map (value: {
          inherit value;
          file = "<den system route>";
        }) entries
      );
in
{
  inherit outputs;
  # what is written at one scope itself
  contentIn = contentAt;
}
