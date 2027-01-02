# The policy door and rows for the native kernel's declared kinds.
{
  gen,
  discovery,
  currentScope,
  # entity -> its place, where another graph settled it
  placeBefore,
  # system -> its scope, where a policy of the flake or of a system could bind or exclude something
  systemOver,
  # whether no policy placed an entity, and no system's scope could hold anything for one
  nothingAbove,
  registryRecords,
  usersAt,
  lib,
  cnf,
  nodes,
  builds,
  marked,
  ancestorsOf,
  sourceId,
  entityKinds,
  kinds,
  policiesDecl,
  policyAt,
  policyBindsDecl,
  policyValues,
  itemsAt,
  # entity -> the aspects it is configured by
  # entity -> where the walk answers what is asked for it
  askAt,
  takenByHost,
  attributes,
  checkSource,
  policyClass,
  memberAt,
  positiveAt,
  # the same with the excludes of the hosts' own policies applied
  survivesAt,
  scopeName,
  admissionAt,
  checkOrigin,
  acceptsOffer,
  acceptedAt,
  stillGiven,
  classNames,
  same,
  # entity -> the policies the kinds of the scopes above it exclude
  policyCuts,
  readingAt,
  placedKey,
  callsMeet,
  rootOnly,
  # entity -> its reading where nothing is brought or cut
  listedAt,
  # entity -> the battery calls that what configures it excludes
  callsAt,
  goneFrom,
  # what an item of a reading is: { key; origin; unnamed; }
  describe,
}:
let
  R = gen.rules;
  M = gen.merge;
  P = gen.program;
  declared = lib.unique (
    entityKinds ++ [ "system" "self" ] ++ lib.concatLists (builtins.attrValues policyBindsDecl)
  );
  contract = {
    emits = [
      "delivery"
      "context"
      "instantiate"
    ];
    terminals = [
      {
        ctor = "realize";
        at = [
          "target"
          "instantiate"
        ];
      }
    ];
    binds = null;
    suppresses = [ ];
  };
  register = R.defunctionalize {
    inherit cnf;
    key = "den:policies";
    lambdasPath = [ "lambdas" ];
    rulePaths = [
      {
        path = [ "policies" ];
        inherit contract;
      }
    ];
  };
  # The site comes from the reached occurrence, including an applied aspect's result.
  sites = lib.mapAttrs (
    key: _:
    lib.concatMap (
      item:
      lib.concatLists (
        lib.imap0 (
          i: x:
          lib.optional (x.__includeElement or false && x.payload ? at) {
            # A declaration reached again on a child keeps its registration. The body is always the included value's.
            inherit item;
            name = decide.idOf x x.payload.at;
            value = builtins.head x.payload.fn;
            origin = x.payload.origin or null;
            display = x.payload.name;
            provided = item.provided or false && stillGiven key item.oid;
          }
        ) (item.entry.includes or [ ])
      )
    ) (itemsAt key)
  ) nodes;
  # entity -> registration -> the sites that list it there
  decide = import ./decide.nix { inherit lib gen same; };
  bySite = builtins.mapAttrs (_: builtins.groupBy (s: s.name)) sites;
  sitesOf = n: p: bySite.${n}.${p} or [ ];
  # Keep the door's own argument selection. Translate effects on the result of
  # the registered call, before its codomain is judged.
  lowerTable =
    table:
    let
      inherit (import ./policy-api.nix { inherit lib attributes; registered = registryRecords.internal; }) lower;
      wrap =
        _: recd:
        recd // { fn = lib.setFunctionArgs (args: map lower (lib.toList (recd.fn args))) (lib.functionArgs recd.fn); };
    in
    builtins.mapAttrs (_: builtins.mapAttrs wrap) table.lambdas;
  # The door reads a header itself, one published by hand too. What names nothing gets all the scope holds.
  loadAs =
    input:
    (M.evalModuleTree { } [
      {
        options.lambdas = R.lambdas;
        options.policies = M.mkOption { type = M.types.lazyAttrsOf M.types.raw; };
      }
      (register {
        policies = builtins.mapAttrs (_: fn: if !(builtins.isFunction fn) && lib.functionArgs fn == { } || builtins.isFunction fn && (gen.prelude.patternOf fn).wholeArgumentBound then ctx: fn ctx else fn) input;
      })
    ]).config;
  # a door and the clauses it knows
  doorOf = bodies: let table = loadAs bodies; in { inherit (table) policies; door = R.mkApply { inherit cnf; lambdas = lowerTable table; }; };
  # the policies an entity's list holds, each with where it is listed
  listedIn = key: map (s: "${s.name} ${s.item.key}") sites.${key};
  # the policies of `den.policies` are loaded once for the fleet; one that is written elsewhere, by itself where it stands
  origins = import ./policy-origin.nix;
  declaredAt = builtins.mapAttrs (_: origins.path) policyValues;
  ofAll = doorOf (builtins.mapAttrs (n: p: origins.bodyOf declaredAt.${n} p.fn) policyValues);
  knownDoor = x: if x.origin != null && declaredAt.${x.name} or null == x.origin then ofAll else doorOf { ${x.name} = x.fn; };
  # A policy, as gen-program applies it. The door adds to each effect which one it is, and to one that asks for an output how that is made
  # and what the policy could read.
  admit = names: name: clause: P.admit { inherit name; declared = declared ++ names; clauses = [ clause ]; };
  # a declared policy is admitted once for the fleet, where the scope holds no name of its own
  admitted = lib.mapAttrs' (n: clause: lib.nameValuePair (toString declaredAt.${n}) (admit [ ] (same.policy declaredAt.${n} null null) clause)) (lib.filterAttrs (n: _: declaredAt.${n} or null != null) ofAll.policies);
  doorAt = f: x: context: sources:
    let
      names = lib.subtractLists declared (builtins.attrNames (x.pattern.formals // context));
      inherit (knownDoor x) policies door;
      early = builtins.mapAttrs (kind: value: (import ./early-binding.nix).supply value (ref:
        if value ? hasAspect && value.hasAspect ref then true
        else throw "den: pending hasAspect for ${kind} while ${x.name} is deciding child scopes; ${(import ./early-binding.nix).instead}")) context;
    in {
      body = admitted.${if names == [ ] then toString x.origin else ""} or (admit names x.id policies.${x.name});
      context = early;
      inherit sources;
      # What throws has nothing to give here. It is thrown again where its content is read, if it stands. What aborts stops the host, and says who was asked.
      door = call: let out = door call; spine = builtins.addErrorContext "while asking policy `${x.name}` at ${f.label} what it gives. One that is excluded is asked too where its exclusion hangs on a name that nobody gave, since it may give it; an exclude written in `excludes` hangs on none" (builtins.tryEval (!(out ? right) || builtins.all (d: builtins.seq (d.payload.cut or null) (d.ctor != "member" || builtins.isList (builtins.attrNames d.payload))) out.right.output)); in
        if !spine.success then { right = { output = [ { ctor = "deliver"; payload = { refusal = builtins.seq (builtins.deepSeq (map (d: d.ctor) out.right.output) null) (throw "den: what ${x.name} gives cannot be read"); refusedHere = true; }; index = 0; } ]; scope = { }; }; }
        else if !(out ? right) || !(builtins.isList out.right.output) then out else {
        right = out.right // { output = let
            effectsOf = o: onceEach (f.before or { } ? ${x.id}) (together f o.right.output);
            # the same policy applied to the entities as they are when all is settled: nothing is decided by it, and who reads no content asks for none
            later = effectsOf (door (call // builtins.intersectAttrs call { args = finished f (call.args or { }); context = finished f (call.context or { }); }));
          in lib.imap0 (index: d: (if d.ctor == "deliver" && d.payload ? includes then d // { payload = d.payload // { includes = contentOf d.payload.includes (builtins.elemAt later index).payload.includes; }; } else d) // { index = d.written or index; } // lib.optionalAttrs (d.ctor == "realize") {
          view = viewOf x.fn sources;
          whole = takesWhole x.fn;
          registration = if x.origin != null then x.origin else if x ? value then origins.registration (builtins.head x.value) else null;
          invoke = args: let made = door { inherit (d.target.instantiate) id; inherit args; inherit (call) context sources; captured = out.right.scope.${d.target.instantiate.id}; };
            in if made ? left then throw "den: ${made.left.code}: ${made.left.witness.message}" else made.right.output;
        }) (effectsOf out); };
      };
    };
  # What a policy is handed answers early, or refuses. What it writes for a class is read when all is settled, and asks the finished entity, as a class
  # function does. The lists are the early ones: who stands is decided by them.
  finished = f: builtins.mapAttrs (n: v: if n == "self" then finished f v else if builtins.isAttrs v && v ? hasAspect && f.settled or { } ? ${n} then v // { inherit (f.settled.${n}) hasAspect; } else v);
  who = import ./occurrence.nix { inherit lib gen; };
  contentNames = lib.genAttrs (classNames ++ builtins.attrNames attributes) (_: null);
  contentOf = v: w:
    if builtins.isList v then lib.imap0 (i: x: contentOf x (builtins.elemAt w i)) v
    else if !(builtins.isAttrs v) || lib.isFunction v || v ? key || v ? _type || v ? __includeElement || v.__isPolicy or false || v ? meta.guard then v
    # who it is was said by who wrote it, and not by what is written into it here
    else who.settled v // builtins.mapAttrs (n: _: w.${n}) (builtins.intersectAttrs contentNames v) // lib.optionalAttrs (v ? includes) { includes = contentOf v.includes w.includes; };
  # Of what one policy binds twice the last stands, and what it bound above already it does not bind again.
  onceEach = repeated: ds: let binds = d: d.ctor == "member"; last = builtins.foldl' (acc: x: if binds x.d then acc // builtins.mapAttrs (_: _: x.i) x.d.payload else acc) { } (lib.imap0 (i: d: { inherit i d; }) ds); in
    lib.concatLists (lib.imap0 (i: d: if !(binds d) then [ d ] else lib.optional (!repeated) (d // { payload = lib.filterAttrs (n: _: last.${n} == i) d.payload; })) ds);
  # the effects of one application, as Den reads them together
  together = f: out:
    let
      row = f;
      # An untargeted include accompanies each addressed resolve in this firing alone.
      addressed =
        d:
        let
          bindings = if d.ctor == "member" then d.payload else d.payload.value or { };
          relay =
            d.payload.scopeTarget or null != null
            && !(kinds.${d.payload.scopeTarget}.isEntity or false)
            && builtins.attrNames d.payload.bindings == [ "user" ];
        in
        if relay then
          d
          // {
            payload = d.payload // {
              scopeTarget = "user";
              scopeIncludes =
                (kinds.${d.payload.scopeTarget}.includes or [ ]) ++ (d.payload.scopeIncludes or [ ]);
            };
          }
        else if
          builtins.isAttrs bindings
          && builtins.attrNames bindings == [ "user" ]
          && bindings.user ? id_hash
          && (row.context.host.users.${bindings.user.name or ""}.id_hash or null) == bindings.user.id_hash
        then
          d // {
            ctor = "deliver";
            payload = {
              scopeTarget = "user";
              inherit bindings;
              scopeIncludes = d.payload.includes or [ ];
            };
          }
        else
          d;
      # What a policy has built asks for no payload: it says nothing of a scope, so it stands beside whatever else is returned.
      # `written`: which of the policy's effects it is
      effects = lib.imap0 (written: d: if d ? payload then d else d // { inherit written; payload = { }; }) out;
      # a user of this host beside other names is placed as a user, and the other names stay here
      apart = d: if d.ctor != "member" || !(d.payload ? user) || builtins.length (builtins.attrNames d.payload) < 2 || !(d.payload.user ? id_hash) then [ d ]
        else [ (d // { payload = { inherit (d.payload) user; }; }) (d // { payload = removeAttrs d.payload [ "user" ]; }) ];
      normalized = if row.context ? host && !(row.context ? user) then map addressed (lib.concatMap apart effects) else effects;
      beside = d: d ? payload.includes && !(d.payload ? receiver || d.payload ? value);
      placed =
        if
          !(row.context ? host)
          || row.context ? user
          || !(builtins.any (d: d.payload ? scopeTarget) normalized)
        then
          normalized
        else
          map (
            d:
            if !(d ? payload.scopeTarget) then
              d
            else
              d
              // {
                payload = d.payload // {
                  scopeIncludes =
                    d.payload.scopeIncludes or [ ]
                    ++ lib.concatMap (x: x.payload.includes) (builtins.filter beside normalized);
                };
              }
          ) (builtins.filter (d: !(beside d)) normalized);
    in
    placed;
  # The names a policy's header takes, as where each comes from: with the policy it is one application of it, wherever that is reached. One that
  # takes its scope whole (`c:`, `args@`, `self`) says no more by that, and is applied once in the highest scope it asks from (`requests`, kernel.nix).
  viewOf = fn: sources: builtins.intersectAttrs (removeAttrs (lib.functionArgs fn) [ "self" ]) sources;
  takesWhole = fn: (import ./policy-origin.nix).readsScope fn || lib.functionArgs fn ? self;
  # What was bound and excluded above an entity holds for it: above it stands the scope a policy placed it in, or its system.
  over = if nothingAbove then _: nothing else key: overs.${key};
  overs = builtins.mapAttrs (key: _:
    let
      chain = ancestorsOf key;
      placed = lib.findFirst (k: currentScope k != null) null chain;
      f = if placed == null then systemOver nodes.${lib.last chain}.system or null else currentScope placed;
      left = attrs: removeAttrs attrs ([ "self" "system" ] ++ map (k: nodes.${k}.kind) chain);
    in
    if f == null then nothing
    else if placed == null then { context = left f.bound.context; sources = left f.bound.sources; cut = f.excluded; doubt = f.doubtful; waiting = f.pending; inherit (f.opened) before; }
    else if f.above == [ ] then nothing
    else { context = left f.context; sources = left f.sources; inherit (f) cut doubt waiting before; }) nodes;
  nothing = { context = { }; sources = { }; cut = [ ]; doubt = [ ]; waiting = [ ]; before = { }; };
  # A standalone home can read its host, but that host is outside the receiving chain.
  homeContext = key:
    let node = nodes.${key}; in lib.optionalAttrs (node.kind == "home") (
      { inherit (node.record) user; } // lib.optionalAttrs (node.record.host != null) { inherit (node.record) host; }
    );
  homeSources = key: builtins.mapAttrs (k: _: sourceId "home-${key}/${k}") (homeContext key);
  row =
    key: node:
    let
      early = import ./early-binding.nix;
      chain = ancestorsOf key;
      # what is listed for it here and in no aspect
      holds = node.lists or [ ];
      listed = if holds == [ ] then listedAt key else null;
      host = lib.findFirst (k: builds ? ${k}) key chain;
      ids = lib.listToAttrs (map (k: lib.nameValuePair nodes.${k}.kind k) chain);
      sources = (over key).sources // builtins.mapAttrs (_: sourceId) ids // homeSources key
        // { self = sourceId key; }
        // lib.optionalAttrs (node.system or null != null) {system = sourceId "system/${node.system}";};
    in
    {
      inherit host sources chain listed;
      ownHash = node.record.id_hash or null;
      focus = currentScope key;
      ask = askAt key;
      # asked once more only where its list holds a policy for one of the users it was given
      settledBefore = let p = if node.created or false then null else placeBefore key; in
        if p == null || p.listed != null && !(builtins.all (x: p.listed ? ${x}) (listedIn key)) then null else p;
      inherit (over key) doubt before;
      cut = (over key).cut ++ policyCuts key ++ node.cuts or [ ]
        ++ map (c: { meta.denOf = c; }) (lib.unique (lib.concatMap callsAt chain));
      # What is listed here in the tree, and what is not: the policies of the kind by name, those that stand with what another gives the
      # entity, and those from above that wait for it, unless what lists one of them is excluded here.
      inherit holds;
      lists = sites.${key} != [ ] || listed == null;
      written = goneFrom key;
      waiting =
        map (p: { id = p; name = p; fn = policiesDecl.${p}; binds = policyBindsDecl.${p} or [ ]; }) (policyAt.${node.kind} or [ ])
        ++ map (site: { id = site.name; name = site.display; fn = site.value; inherit (site) origin; }) (builtins.filter (site: site.item.foreign or false) sites.${key});
      # what waits at the scope above, for an entity that stands in no host
      pending = (over key).waiting;
      # a scope a policy created: no host, and nothing is built from it
      created = node.created or false;
      registeredAtHost = p: builtins.any (n: builtins.any (site: !(builtins.elem site.display rootOnly)) (sitesOf n p)) (
        builtins.filter (n: n == host || nodes.${n}.created or false) chain
      );
      registrant = p: lib.findFirst (n: sitesOf n p != [ ]) key chain;
      inherit (node) kind;
      id = sourceId key;
      receiver = sourceId host;
      accepts = takenByHost key;
      accepted = acceptedAt key;
      offers = acceptsOffer false key;
      offersStill = acceptsOffer true key;
      admits = admissionAt key;
      inherit checkOrigin;
      site =
        p:
        lib.findFirst (_: true) {
          display = p;
          origin = null;
        } (sitesOf key p);
      survives = builtins.mapAttrs (_: k: survivesAt k) ids;
      served = checkSource key host;
      scopeName = scopeName key;
      context = let ctx = (over key).context // builtins.mapAttrs (n: k: nodes.${k}.record // marked k nodes.${k}.record // {
        id_hash = sources.${n};
        hasAspect = early.asking (ref:
          if positiveAt k ref then true else
            throw "den: pending hasAspect at ${scopeName k} while a policy is deciding child scopes; ${early.instead}");
      } // lib.optionalAttrs (n == "host") { users = usersAt k; }) ids // homeContext key
        // lib.optionalAttrs (node.system or null != null) { inherit (node) system; };
      in ctx // { self = ctx; };
      settled = builtins.mapAttrs (n: k: nodes.${k}.record // {
        id_hash = sources.${n};
        hasAspect = memberAt k;
      }) ids // homeContext key;
      class = if builds ? ${host} then builds.${host}.class else null;
    };
  # `at`: the key as it stands at a position
  keyed = at: class: name: m: {
    key = at "den:${class}@${name}";
    _file = "<den-policy>";
    imports = [ m ];
  };
in
{

  inherit doorAt listedIn;

  result = (import ./effects.nix).project {
    inherit
      lib
      discovery
      keyed
      ;
    # A closure can decide what it emits only when it fires. No registration means no firing.
    active = builtins.any (xs: xs != []) (builtins.attrValues sites) || !nothingAbove && builtins.any (key: (over key).cut != [ ] || (over key).doubt != [ ] || (over key).waiting != [ ]) (builtins.attrNames nodes)
      || builtins.any (n: n != "system" && policyAt.${n} != []) (builtins.attrNames policyAt);
    expand = gen.graph.expandPreorder { };
    inherit who;
    H = gen.identity.hashIdentity;
    rows = builtins.mapAttrs row nodes;
    inherit policyClass describe classNames same readingAt placedKey callsMeet;
    isApart = f: kinds.${f.kind}.isolated or false || f.context.${f.kind} or null ? id_hash;
    denMod = lib.id;
  };
}
