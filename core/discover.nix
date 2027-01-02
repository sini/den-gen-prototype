{
  gen,
  lib,
  kinds,
  # a place -> registration, context, sources -> its application for gen-program
  doorAt,
  same,
  # how often a place may be read and its names given again before it is said not to settle
  rounds,
  registered,
  aspectAt,
  positiveAt,
  sourceId,
  # the systems whose policies are asked, and the policies every one of them has beside its kind's. They are asked by name:
  # where the last of two requests is kept (`contested`, kernel.nix), a name decides which
  systems,
  systemPolicies,
  # name -> where the walk answers what is asked there (core/late.nix)
  askAt,
  # an aspect, as an exclude names it -> its nodes
  aspectIds,
  # whether a policy is one of Den's own, that an entity opens and closes
  isChannel,
  # whether nothing in what a policy brings can be a policy or an exclude
  isClosed,
  # whether an exclude can take no policy
  isInert,
  # whether a scope below a created one is a node of the fleet's graph itself, and so nobody else's to walk
  isNode,
  # what a list holds where its conditions are decided (core/conditional.nix)
  conditional,
  isKind,
}:
let
  inherit (builtins) concatMap filter;
  graph = import ./scope-graph.nix {
    inherit
      gen
      lib
      kinds
      fire
      roots
      ;
  };
  named = x: x.__isPolicy or false || (x.__includeElement or false && x.tag == "policy");
  # what a record says as its `aspect` is written under the record's name, where it says none itself
  recorded = record:
    let v = record.aspect; in
    if builtins.isAttrs v && !(lib.isFunction v || v ? name || v ? key || v ? _type || v.__isPolicy or false) && record ? name then v // { inherit (record) name; } else v;
  # A condition is decided by what the scope was given. What is behind it stands in its place, so what it brings is found as any other.
  opened = f: conditional.open { inherit isKind; where = f.label; } f.context;
  members =
    f: kind:
    let
      bound = f.context.${kind} or { };
      own = lib.optionals (f.kind == kind) (
        f.includes ++ (bound.includes or []) ++ lib.optional (bound.aspect or null != null) (recorded bound)
        # the aspect of a declared entity; a scope that a policy opened and that merely bears the name has none
        ++ lib.optional (!(f ? bindings) && bound.aspect or null == null && bound ? name) (aspectAt bound.name)
      );
    in
    opened f ((kinds.${kind}.includes or [ ]) ++ own);
  decide = import ./decide.nix { inherit lib gen same isChannel isClosed isInert; };
  policyOrigin = import ./policy-origin.nix;
  # the policies every system has beside its kind's, listed by nobody
  stock = lib.imap0 (i: policy: { id = same.policy (policyOrigin.path policy) { eid = "system"; } i; inherit (policy) name fn; origin = policyOrigin.path policy; }) systemPolicies;
  fire = f: routes:
    let
      entity = f ? initial;
      own = filter (v: !(policyOrigin.isGroup v)) (members f f.kind);
      # where the walk for scopes starts at an entity, which has its own place, the tree is asked for policies alone
      read = entity || f.above != [ ] || !(f.context ? ${f.kind});
      bareOf = v: if read || !(builtins.isAttrs v) || lib.isFunction v || named v || v ? key && v.includes or [ ] != [ ] || v ? _type || v ? meta.guard then v else lib.optionalAttrs (builtins.isList (v.includes or null)) { includes = map bareOf v.includes; };
      held = filter (v: v != { includes = [ ]; } && v != { }) (map bareOf own);
      excludes = lib.flatten (kinds.${f.kind}.excludes or [ ]) ++ lib.optionals (f ? bindings) (lib.flatten (f.context.${f.kind}.excludes or [ ]));
      listing = if f ? bindings && (f.context ? host || f.context ? home) then filter (v: !(isClosed v)) held else held;
      settled = decide.settle {
        f = f // {
          inherit entity;
          holds = builtins.length listing != builtins.length held;
          includes = if entity then f.attached else held;
          waiting = f.waiting or [ ] ++ lib.optionals (f.kind == "flake-system") stock;
          inherit (f) cut;
          own = lib.optionals (!entity) excludes;
          doubt = f.doubt or [ ];
          inherit isKind;
          ofScope = f.ofScope or null;
          receives = f.receives or (d: !(d.payload ? receiver));
          offered = f.offered or (_: [ ]);
          sourceOf = n: sourceId "${f.key}/${n}";
        };
        # A list of declared policies says by itself who stands. The tree is not read for it: what any aspect holds may hang on who asks here.
        # Below an entity the aspects are known: what can hold none is passed over.
        listed = f.listed or (let ps = map (v: if v.__isPolicy or false then { inherit (v) name; fn = [ v.fn ]; origin = policyOrigin.path v; channel = policyOrigin.isChannel v; } else v.payload or { }) listing; in
          if builtins.all (p: p.channel or false || p.origin or null != null) ps then decide.listOf ps else null);
        rootsOf = g: g.roots;
        inherit aspectIds rounds;
        door = doorAt f;
        # a scope that is this very place brings what its kind lists, where it is of another kind, and what it was given
        normal = map (d: let kind = routes d; in if kind == null then d else d // {
          ctor = "deliver"; chained = kind;
          payload.includes = [ (if kind == f.kind then { includes = d.payload.scopeIncludes or [ ]; }
            else { includes = members f kind ++ d.payload.scopeIncludes or [ ]; excludes = lib.flatten (kinds.${kind}.excludes or [ ]); }) ];
        });
      };
      supported = x: d: d // {
        support = { policy = x.name; content = x.content or false; item = d.index; inherit (d) index; inherit (x) origin fn; creator = x.id; };
        spots = x.spots or [ ];
      };
      given = lib.concatMap (e: map (supported (e.x // { inherit (e) spots; })) e.effects) (if f.kind == "flake-system" then builtins.sort (a: b: a.x.name < b.x.name) settled.effects else settled.effects);
      # Under a host the refusal is delivered to the host, beside what the others gave there. Elsewhere it stands in the policy's place.
      refused = map (why: { ctor = "deliver"; payload = { refusal = throw why; refusedHere = true; }; index = 0; support = { policy = "<refused>"; item = "refused"; }; }) settled.refused;
      original = given ++ (if f.context ? host || f.context ? home then refused else map throw settled.refused);
      # Only the names needed to place claims belong in the probe. Modules stay suspended.
      shape = d:
        if d.payload ? refusal then d.payload.refusal
        else if d.ctor == "realize" then d.target.intoAttr or []
        else if d.payload.route.intoClass or null == "flake" then d.payload.route.path
        else if d.payload ? scopeTarget then
          let k = d.payload.scopeTarget; in [ k (d.payload.bindings.${k}.name or k) ]
        else [];
      failed = lib.findFirst (d: !(builtins.tryEval (builtins.deepSeq (shape d) true)).success) null original;
      system = f.context.system or "<flake>";
      placing = (f.kind == "flake" || f.kind == "flake-system" || f ? bindings)
        && !(f.context ? host || f.context ? user || entity);
    in settled // {
      inherit original;
      settledHere = settled.open;
      # a refusal by name, or a ring, at the flake or a system stops whoever reads that place
      effects = if placing && !settled.decided then original else if !placing || failed == null then original else
        lib.warn "den: policy `${failed.support.policy}` at scope `${f.label}` on system `${system}` could not be read; its hosts and claims are not seen" [];
    };
  root = {
    key = sourceId "flake";
    kind = "flake";
    label = "flake";
    name = "flake";
    sources = { };
    context = { };
    parent = null;
    above = [ ];
    cut = [ ];
    includes = [ ];
    supports = [ ];
    ask = askAt "flake";
  };
  # Declared systems are independent traversal roots, but inherit the flake's settled context.
  flake = builtins.head graph.opened;
  roots = [
    root
  ]
  ++ map (
    n:
    root
    // {
      key = sourceId n.key;
      ask = askAt "root/${n.key}";
      inherit (n) kind name;
      label = "${n.kind}:${n.name}";
      context.${n.kind} = n.record // {
        id_hash = sourceId n.key;
        hasAspect = positiveAt n.key;
      };
      sources.${n.kind} = sourceId n.key;
    }
  ) registered
  ++ map (
    system:
    root
    // {
      key = sourceId "system/${system}";
      ask = askAt "system/${system}";
      kind = "flake-system";
      name = system;
      label = "flake/flake-system:${system}";
      waiting = flake.pending;
      cut = flake.excluded;
      doubt = flake.doubtful;
      inherit (flake.opened) before;
      context = removeAttrs flake.bound.context [ "self" ] // { inherit system; };
      sources = removeAttrs flake.bound.sources [ "self" ] // { system = sourceId "system/${system}"; };
    }
  ) systems;
  systemScopes = lib.listToAttrs (map (f: lib.nameValuePair f.name f)
    (filter (f: f.kind == "flake-system" && f.above == []) graph.opened));
in
graph // {
  inherit systemScopes;
  # what the roots ask, by the names the walk knows them by
  askedAt = lib.listToAttrs (lib.zipListsWith lib.nameValuePair ([ "flake" ] ++ map (n: "root/${n.key}") registered ++ map (s: "system/${s}") systems) (map (f: f.asked) graph.opened));
  systemFirings = builtins.mapAttrs (_: f: f.fired) systemScopes;
  # Continue from the very firing that the parent used for its own content.
  start = row: initial: graph.open (root // {
        inherit initial;
        inherit (row) waiting cut written doubt survives ask before listed receives offered attached ofScope upper;
        key = row.id;
        inherit (row) context sources kind;
        name = row.context.${row.kind}.name or row.kind;
        label = row.context.${row.kind}.name or row.kind;
      });
  # `scopes`: the positions opened below this one. `effects`: what was given there, each with the position it stands at.
  # `guests`: what an entity with a class of its own holds. Its content is resolved for it alone (core/policy-routes.nix).
  below = row: start:
    let
      branch = gen.graph.expandPreorder {} {
        roots = [start];
        key = f: f.key;
        edges = f: if row.created then filter (c: !(isNode c)) f.children else f.children;
      };
      childScope = f:
        let
          local = d: d.ctor == "deliver"
            && (d.payload.receiver or null) == null && !(d.payload.appendToParent or false)
            && (d.payload ? includes || d.payload ? module || d.payload ? route);
        in f // {
          localEffects = filter local f.fired;
          below = map childScope (filter (c: !(kinds.${c.kind}.isolated or false)) f.children);
          inherit local;
        };
      isGuest = f: f ? bindings && kinds.${f.kind}.isEntity or false && (f.context.${f.kind} or { } ? class ||
        builtins.any (p: p ? bindings && p.context ? ${p.kind}.class) f.above);
      given = policy: includes: { ctor = "deliver"; payload = { inherit includes; }; support = { inherit policy; item = "content"; content = true; }; };
      # what the scope's own lists hold stands at its root
      heldAt = f: lib.optional f.isRead (given "scope-content" [ ] // { found = f.lists; });
      guestAt = f: let here = childScope f; in map (d: { f = here; inherit d; }) (heldAt f ++ filter (d: d.payload ? includes || d.payload ? module) here.localEffects);
      effectsAt = f:
        let
          child = f.context.${f.kind} or {};
          lift = f ? bindings && kinds.${f.kind}.isEntity or false && child ? class
            && !(child ? id_hash) && !(kinds.${f.kind}.isolated or false)
            && f.parent == start.key && child.class == row.class;
          upward = {
            ctor = "deliver";
            support = { policy = "den:unmarked"; item = f.key; };
            payload = {
              class = child.class;
              appendToParent = true;
              lifted = true;
              route = { collectSubtree = true; fromClass = child.class; intoClass = child.class; path = []; };
            };
          };
          own = isGuest f;
          here = if own then childScope f else f // {localEffects=[];below=[];};
          placed = lib.optionals (!own && !(f ? initial) && (f.context ? host || f.context ? home)) (heldAt f);
        in map (d: { f = here; inherit d; }) (placed
          ++ filter (d: !(f ? initial) && !(d.payload ? scopeTarget) && !(d.payload ? cut) && !(own && here.local d)) f.fired
          ++ lib.optional lift upward);
    in {
      scopes = builtins.tail branch.nodes;
      guests = concatMap guestAt (filter isGuest branch.nodes);
      effects = concatMap effectsAt branch.nodes;
    };
}
