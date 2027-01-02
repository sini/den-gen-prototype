{
  lib,
  gen,
  resolve,
  effects,
  route,
  builds,
  deliveryClasses,
  projected,
  at,
  mergeable,
  nodes,
  contained,
  sourceId,
  partsKey,
  partsEnabled,
  systemFirings,
  memberRoutes,
}:
let
  select =
    i: a:
    let
      inherit (a) key row;
      spec = a.d.payload;
      r = spec.route;
      receiver = row.host;
      class = deliveryClasses.${key}.${r.fromClass} or r.fromClass;
      parts = row.kind == "flake-parts";
      selected = map (x: x.d.payload.bindings.host.id_hash) (
        builtins.filter (
          x: x.key == key && x.d.payload.scopeTarget or null == "host"
        ) (effects.reachedOf row.host)
      );
      hosts = builtins.filter (k: nodes.${k}.kind == "host" && builtins.elem (sourceId k) selected) (
        builtins.attrNames nodes
      );
      descendants = lib.unique (lib.concatMap (k: contained.${k}) hosts);
      fromSpawn =
        row.kind == "user"
        && nestedTarget != null
        && builtins.any (
          e:
          let
            classes = e.d.payload.spawn.classes;
          in
          builtins.elem r.intoClass (if classes == null then nodes.${key}.record.classes else classes)
        ) (effects.spawnsAt key);
      sourceNodes = [
        key
      ]
      ++ lib.optional fromSpawn "parent-view:${key}"
      ++ lib.optionals (parts && r.collectSubtree or false) descendants;
      child = row.childScope or null;
      childModules = root:
        let
          scopes = (gen.graph.expandPreorder {} {
            roots = [root];
            key = f: f.key;
            edges = f: lib.optionals (r.collectSubtree or false) f.below;
          }).nodes;
          read = f:
            let
              record = f.context.${f.kind} or {};
              aspect = record.aspect or {};
              aliases = lib.concatMap (d:
                let x = d.payload.route or null;
                in if x == null || x.intoClass != r.fromClass then []
                else if x.path != [] || x ? guard || x ? adaptArgs || x.reinstantiate or false then
                  throw "den: unsupported local adapter at ${f.label}"
                else [x.fromClass]
              ) f.localEffects;
              # what stands at a guest, of the one reading that decided it; any other scope has its host's own
              modules = if f ? local then effects.standingBelow key (effects.scopeKey f) else _: [ ];
            in assert f.check or true;
              if f.bindings ? host && f.kind != "host" && (record.users or {}) != {} then
                throw "den: users of a rebound guest host require separate receivers at ${f.label}"
              else if aspect == null then throw "den: null aspect at ${f.label}"
              else if aspect ? key && aspect ? id_hash then throw "den: cannot establish the origin of aspect `${aspect.key}` at ${f.label}"
              else builtins.seq f.settledHere (lib.concatMap modules (lib.unique ([r.fromClass] ++ aliases)));
        in lib.concatMap read scopes;
      # The host sees the unmarked contributions already lifted into its scope.
      lifted = lib.optionals (row.kind == "host" && r.collectSubtree or false) (
        lib.concatMap (x: lib.optionals (x.key == key && x.d.payload.lifted or false)
          (childModules x.row.childScope)) (effects.routesOf row.host)
      );
      collected = if child != null then childModules child else lifted ++ lib.concatMap (
        n: projected.nodes.${n}.classes.${deliveryClasses.${n}.${r.fromClass} or r.fromClass} or [ ]
      ) sourceNodes;
      # Den compiles a simple local forward to a direct route before mapping.
      forward = r.forwardItem or false && (
        collected == [] || r ? guard || r ? adaptArgs || r ? adapterModule || r.evalConfig or false
        || lib.isFunction r.path || r ? context || (r.sourceAspect.__scopeHandlers or {}) != {}
      );
      source = collected;
      verbatim = r.reinstantiate or false && r.path != [];
      verbatimModule = if child != null then
        lib.setFunctionArgs (args: {
          config = lib.setAttrByPath r.path (if (r.guard or (_: true)) args then { imports = source; } else {});
        }) (lib.functionArgs (r.guard or (_: true)))
      else { imports = map (m:
        let config = lib.setAttrByPath r.path { imports = [ m ]; };
        in if !(r ? guard) then { inherit config; }
        else lib.setFunctionArgs (args: { config = lib.optionalAttrs (r.guard args) config; })
          (lib.functionArgs r.guard)
      ) source; };
      target = builds.${receiver}.class;
      nestedTarget = lib.findFirst (edge: edge.from.node == key && edge.from.class == r.intoClass) null (
        memberRoutes.${target}.${receiver} or [ ]
      );
      # A nested adapter sees the receiver's final arguments. Its result supplies the imported modules.
      nested =
        args:
        let
          context = args // (args.config._module.args or { });
          adapted = if r ? adaptArgs then r.adaptArgs context else context;
          result =
            gen.bind.crossEval
              {
                specialArgs = adapted;
                absorb = false;
              }
              args.lib
              {
                imports = source;
                config._module.freeformType = args.lib.types.lazyAttrsOf mergeable;
              };
        in
        {
          config = args.lib.mkIf ((r.guard or (_: true)) args) (
            lib.setAttrByPath r.path (
              removeAttrs result.config [
                "_module"
                "warnings"
                "assertions"
              ]
            )
          );
        };
      top =
        if r ? guard then gen.bind.configGate { } r.guard { imports = source; } else { imports = source; } // lib.optionalAttrs (child != null) { key = "den:child:${child.key}:${r.fromClass}"; };
      module = if forward then (import ./forward-item.nix {inherit lib gen resolve;}) row r collected
        else if verbatim then verbatimModule
        else if r.path == [ ] then top else nested;
    in
    if child == null && row.kind == "host" && spec.appendToParent or false && (spec.receiver or null) == null then
      { }
    else if !a.admitted || child == null && !forward && source == [ ] then
      { }
    else if parts && r.intoClass == "flake-parts" then
      {
        system = nodes.${key}.system;
        part = builtins.seq row.served module;
      }
    else if
      row.kind == "user" && (spec.receiver.id_hash or row.id) == row.id && nestedTarget != null
    then
      let
        destination = nestedTarget.recipe.importsAt;
      in
      if forward || r ? guard || r ? adaptArgs || r.reinstantiate or false then
        {
          modules = [
            (at target receiver [
              (lib.setAttrByPath destination { imports = [ (builtins.seq row.served module) ]; })
            ])
          ];
        }
      else
        {
          direct = lib.imap0 (
            j: node:
            route receiver "nested:${a.id}:${node}" [ 9 i j ] {
              inherit node;
              class = deliveryClasses.${node}.${r.fromClass} or r.fromClass;
            } (destination ++ r.path)
          ) sourceNodes;
        }
    # into its host's class, a user's route goes where what it says itself for that class goes: to the host that takes it
    else if row.kind == "user" && (spec.receiver.id_hash or row.id) == row.id && r.intoClass == target && !(row.accepts target) && !(spec.appendToParent or false) then
      { }
    else if r.intoClass != target || (spec.receiver.id_hash or row.receiver) != row.receiver then
      throw "den: route from ${r.fromClass} to ${r.intoClass} has no such receiver at ${key}"
    else if child != null || forward || r ? guard || r.path != [ ] || r.collectSubtree or false then
      { modules = [ (at target receiver [ (builtins.seq row.served module) ]) ]; }
    else
      {
        direct = [
          (route receiver "policy:${a.id}" [ 6 i ] {
            inherit class;
            node = key;
          } r.path)
        ];
      };
  plan = i: a:
    let
      result = select i a;
      source = a.row.host;
      # Only ask which slots the plan fills. Its module content stays lazy.
      shape = builtins.tryEval (builtins.seq result true);
    in if shape.success then result else {
      modules = [ (at builds.${source}.class source [ (builtins.seq result (throw "den: refused route at ${source}")) ]) ];
    };
  # host -> what its own policies, and its users', have routed there. Every route ends at the host of who asks for it
  plansOf = h: lib.imap0 plan (effects.routesOf h);
in
{
  partsFor =
    system:
    let
      key = partsKey system;
      selected = builtins.any (
        f:
        f.payload.scopeTarget or null == "flake-parts"
        && f.payload.bindings.flake-parts.name == nodes.${key}.name
      ) (systemFirings.${system} or [ ]);
    in
    {
      imports = lib.optionals (partsEnabled && nodes ? ${key} && selected) (
        map (p: p.part) (builtins.filter (p: p.system or null == system) (plansOf key))
      );
    };
  directOf = h: lib.concatMap (p: p.direct or [ ]) (plansOf h);
  modulesOf = h: lib.concatMap (p: p.modules or [ ]) (plansOf h);
}
