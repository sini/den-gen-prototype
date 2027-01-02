# Den's scope and delivery projection. Registration and system terminals stay in the core.
{
  policy = {
    instantiate = target: {
      ctor = "realize";
      inherit target;
    };
    include = {
      __functor = _: aspect: {
        ctor = "deliver";
        payload = {
          includes = [ aspect ];
        };
      };
      at = receiver: aspect: {
        ctor = "deliver";
        payload = {
          inherit receiver;
          includes = [ aspect ];
        };
      };
      atClass = class: receiver: aspect: {
        ctor = "deliver";
        payload = {
          inherit receiver class;
          includes = [ aspect ];
        };
      };
    };
    provide = payload: {
      ctor = "deliver";
      inherit payload;
    };
    # Den's other effects, by their own names: one that reaches a scope is refused there by name (`project`)
    exclude = payload: {
      ctor = "exclude";
      inherit payload;
    };
    route = payload: {
      ctor = "route";
      inherit payload;
    };
    spawn = payload: {
      ctor = "spawn";
      inherit payload;
    };
    pipe =
      builtins.mapAttrs
        (stage: _: argument: {
          __pipeStage = stage;
          inherit argument;
        })
        {
          filter = null;
          transform = null;
          append = null;
          for = null;
          to = null;
          as = null;
          broadcast = null;
          collect = null;
          collectAll = null;
        }
      // {
        fold = fn: init: {
          __pipeStage = "fold";
          argument = { inherit fn init; };
        };
        withProvenance.__pipeStage = "withProvenance";
        expose.__pipeStage = "expose";
        from = attribute: stages: {
          ctor = "pipe";
          payload = { inherit attribute stages; };
        };
      };
    resolve = {
      __functor = _: payload: {
        ctor = "member";
        kind = "context";
        inherit payload;
      };
      to = {
        __functor = _: kind: payload: {
          ctor = "resolve.to";
          inherit kind payload;
        };
        withIncludes = kind: includes: payload: {
          ctor = "resolve.to";
          inherit kind includes payload;
        };
      };
      withIncludes = includes: value: {
        ctor = "deliver";
        payload = { inherit includes value; };
      };
    };
  };

  project =
    {
      lib,
      H,
      rows,
      aspectKey,
      active,
      expand,
      discovery,
      keyed,
      denMod,
      policyClass,
      # what an item of a reading is: { key; origin; unnamed; }
      describe,
      # the classes an aspect's content is read by
      classNames,
      same,
      # { source; node; written; } -> module -> the module, reading its attributes where it stands and not where it lands. Null where
      # no attribute is declared: nothing here is asked for then
      readingAt,
      # position -> name -> the key of what a declaration brings there
      placedKey,
      # whether a scope is an entity of its own, or lets nothing out, so that what is built above it does not hold it
      isApart,
    }:
    let
      inherit (builtins)
        attrNames
        attrValues
        concatMap
        filter
        mapAttrs
        ;
      cuts = import ./call-cut.nix { inherit lib aspectKey; };
      receivers = lib.listToAttrs (lib.concatMap (k:
        let row = rows.${k}; in map (id: lib.nameValuePair id row.host)
          ([ row.id ] ++ lib.optional (row.ownHash or null != null) row.ownHash)
      ) (attrNames rows));
      hosts = lib.filterAttrs (_: r: r.id == r.receiver && !r.created) rows;
      members = lib.filterAttrs (_: r: r.id != r.receiver && !r.created) rows;
      # the scopes policies created: what their policies return stays there, where nothing is built from them
      createdRows = lib.filterAttrs (_: r: r.created) rows;
      createdFired = if !active then { } else mapAttrs (k: r: fire k r null) createdRows;
      createdPass = settle (concatMap (r: r.dispatched) (attrValues createdFired));
      contentAt =
        key: class:
        concatMap (
          a:
          let
            inherit (a) row d;
            spec = d.payload or { };
            prepare = x:
              let module = policyClass row.context (x.value.meta or null) x.value.${class}; in
              if readingAt == null then module else readingAt { source = placeOf a; node = null; written = writtenIn x; } module;
          in
          if a.key != key || d.ctor == "realize" || spec ? pipe then
            [ ]
          else if d.ctor == "deliver" && spec ? includes && !(spec ? receiver) then
            concatMap (p: lib.optional (builtins.isAttrs p.value && p.value ? ${class}) (prepare p)) a.positions
          else if d.ctor == "deliver" && spec ? module && (spec.receiver.id_hash or row.id) == row.id && (spec.path or [ ]) == [ ] then
            lib.optional (spec.class == class) (if readingAt == null then spec.module else readingAt { source = placeOf a; node = null; written = null; } spec.module)
          else
            throw "den: policy `${(row.site a.p).display}` at ${row.scopeName}, a scope a policy created: only `include`, `provide` and pipes are supported there yet"
        ) createdPass.reached;
      forMember = a:
        a.row.kind == "host" && a.d.ctor == "deliver" && a.d.payload ? includes
        && (a.d.payload.value or { }) ? user
        && (a.row.context.host.users or { }) ? ${a.d.payload.value.user.name or ""};
      # Where an effect stands: at the row that fired it, or in a scope a policy opened below that.
      scopeKey = f: "scope/${f.key}";
      placeOf = a: if !(a.row ? childScope) || a.row.childScope.key == a.row.id then a.key else scopeKey a.row.childScope;
      # the declaration a part is written in, by which a pipe finds an unnamed one
      writtenIn = x: if x == null then null else if x.included.origin != null then x.included.origin else writtenIn x.above;
      # Whether nobody named what is included at `x`: it says no name, and stands in no policy's own words. A list or a condition round
      # it is none of its writing.
      unnamedAt = a: x:
        let direct = x: x.above == null || (builtins.isList x.above.value || x.above.value._type or null == "if") && direct x.above;
        in x.included.unnamed && !(direct x && !(a.site.content or false) && !(lib.hasPrefix "<" a.site.display));
      # What a row opened below itself, once it is settled.
      openedAt =
        { row, direct, start }:
        let opens = builtins.any (a: a.d.ctor == "member" || a.d.payload ? scopeTarget && row.kind != "flake-parts" && (row.focus == null || a.d.payload.scopeTarget != "user")) direct; in
        if !opens || row.focus == null && row.kind == "host" && builtins.any (a: a.d.declaredUser or false) direct then unopened
        else discovery.below row (if row.focus == null then start else start // { children = filter (f: f.kind != "user") start.children; });
      unopened = { scopes = [ ]; effects = [ ]; guests = [ ]; };
      # What stands at an entity: the place decides (core/decide.nix), and each effect it gives gets its receiver here.
      # `up`: the finished place of the host above, or null.
      fire =
        key: row: up:
        let
          attached = lib.optionals (up != null && row.kind == "user") (filter (a: forMember a && a.d.payload.value.user.name == row.context.user.name) passes.${row.host});
          # an entity is itself here, whatever a policy above called by its kind
          given = removeAttrs up.gives (map (k: rows.${k}.kind) row.chain);
          current = row // lib.optionalAttrs (up != null) {
            context = row.context // given;
            sources = row.sources // mapAttrs (n: _: up.bound.sources.${n}) given;
            cut = row.cut ++ up.excluded;
            doubt = row.doubt ++ up.doubtful;
            before = row.before // up.opened.before;
          } // {
            waiting = row.waiting ++ filter (x: builtins.all (k: !(builtins.elem k x.needs or [ ]) || row.sources.${k} or x.only.${k} == x.only.${k}) (attrNames x.only or { })) (if up != null then up.pending else row.pending);
            upper = if up == null then null else up.asks;
            ofScope = key;
            attached = map (a: { inherit (a.d.payload) includes; }) attached;
            receives = d: !(forMember { inherit row d; }) && builtins.elem (d.payload.receiver.id_hash or row.id) ([ row.id ] ++ lib.optional (row.ownHash != null) row.ownHash);
            offered = concatMap (found: concatMap offersOf (walk found));
          };
          start = discovery.start (current // lib.optionalAttrs (!row.lists && current.cut == [ ]) { listed = { roots = [ ]; }; }) [ ];
          # The items below some of a reading, each with what it is written in. `stands`: where the policy `name` is listed: what it brings at each
          # of them is one, known by the policy and not by the listing.
          walk = { graph, roots, stands ? [ ], name ? "" }: map (x: x // { subtree = [ x ] ++ lib.optionals ((import ./decide.nix { inherit lib; }).elementOf x.item == null) (walk { inherit graph stands name; roots = x.item.successors; }); }) (expand {
            roots = map (at stands name graph null) roots;
            key = x: x.site;
            # what a policy listed here brings is that policy's
            edges = x: if (import ./decide.nix { inherit lib; }).elementOf x.item != null then [ ] else map (at stands name graph x) x.item.successors;
          }).nodes;
          at = stands: name: graph: above: k: let
            item = graph.itemAt k; included = describe graph item; id = item.eid.id or (if item.eid == null then "${item.oid}:${k}" else item.eid);
            stand = if builtins.length stands < 2 then null else lib.findFirst (s: lib.hasPrefix "${s}/includes/" id) null stands;
          in {
            at = k; inherit item above included; inherit (included) origin key; offer = false;
            value = (import ./decide.nix { inherit lib; }).valueOf item;
            site = if stand == null then id else name + lib.removePrefix stand id;
          };
          # what an aspect at a user gives its host
          offersOf = x: lib.optionals (row.offers && builtins.isAttrs x.value) (let of = x.value.provides or null; in
            map (n: { key = "offer/${x.site}/${n}"; includes = [ of.${n} ]; }) (filter (n: builtins.isAttrs of && of ? ${n}) [ "to-hosts" (row.context.host.name or "") ]));
          positionsOf = f: d: if !(d ? found) then [ ] else let here = walk d.found; in
            here ++ concatMap (o: map (x: x // { offer = true; }) (walk (f.aside o.key))) (concatMap offersOf here);
          # The site of a policy that stands in what another brought is the other's.
          standsWith = id: seen: let at = row.site id; by = (lib.findFirst (s: s.by != null) { by = null; } (start.regs.${id}.spots or [ ])).by; in
            if at ? provided || by == null || builtins.elem by seen then { provided = at.provided or false; hostSide = row.registeredAtHost id; } else standsWith by (seen ++ [ id ]);
          entry =
            f: d:
            let
              id = d.support.creator or null;
              p = if id == null then d.support.policy else id;
              registrant = rows.${row.registrant p};
              held = standsWith p [ ];
              repeated = current.before ? ${p} && f.key == start.key;
              part = d.payload or { };
              aimed = d.ctor == "deliver" && (part ? module || part ? route) && (part.receiver or null) == null && !(part.appendToParent or false)
                && registrant.id == registrant.receiver && part.class == registrant.class;
              d' = if aimed then d // { payload = part // { receiver = registrant.context.${registrant.kind}; }; } else d;
              site = { display = d.support.policy; origin = d.support.origin or null; content = d.support.content or false; };
              requested = d'.payload.receiver or null;
              receiver = lib.findFirst (k: rows.${k}.id == (requested.id_hash or null)
                || (rows.${k}.ownHash or null) != null && rows.${k}.ownHash == (requested.id_hash or null)
              ) null row.chain;
              invalid = requested != null && (part ? module || part ? route) && receiver == null;
              refusal =
                let
                  name = requested.name or "<unnamed>";
                  same = lib.findFirst (k: rows.${k}.context.${rows.${k}.kind}.name or null == name) null row.chain;
                in if !builtins.isAttrs requested then
                  throw "den: delivery receiver at scope '${row.scopeName}' is not an entity record"
                else if !(requested ? id_hash) && same != null then
                  throw "den: two `${rows.${same}.kind}` records, ${name} (id_hash ${rows.${same}.id}) and ${name}, share a name but only one carries an id_hash, so den cannot tell whether they are one entity; give both an id_hash, or neither"
                else throw "den: delivery receiver '${name}' is not an entity on the chain of scope '${row.scopeName}' — `receiver` must name the source entity or one of its ancestors";
              destination =
                if invalid then d' // { payload = {
                  refusedAt = lib.unique ([ row.host ] ++ lib.optional
                    (builtins.isString (requested.id_hash or null) && receivers ? ${requested.id_hash})
                    receivers.${requested.id_hash});
                  inherit refusal;
                }; }
                else if requested != null && (part ? module || part ? route) then d' // {
                  payload = d'.payload // { receiver = requested // { id_hash = rows.${receiver}.id; }; };
                }
                else d';
              admitted =
                if receiver == null || !(part ? module || part ? route || (part ? includes && receiver != key)) then
                  true
                else
                  let
                    layers = rows.${receiver}.admits;
                    matches = ref: site.origin != null && ref.__isPolicy or false && (import ./policy-origin.nix).path ref == site.origin && row.checkOrigin site.origin == site.origin;
                    listed = field: builtins.any (l: builtins.any matches (l.${field} or [ ])) layers;
                    targetName = rows.${receiver}.context.${rows.${receiver}.kind}.name;
                  in
                  if listed "deny" then
                    false
                  else if builtins.any (l: l.default or null == "deny") layers && !(listed "allow") then
                    throw "den: delivery of `${site.display}` from ${row.context.${row.kind}.name} denied on ${targetName}: `admits.default = \"deny\"`; to admit it, add the policy `${site.display}` to `admits.allow`${lib.optionalString (site.origin == null) ". Declare the policy under den.policies and allow that declaration."}"
                  else
                    true;
              fields = {
                registration = builtins.toJSON [ "policies" f.key p ];
                source = row.id;
                receiver = destination.payload.receiver.id_hash or (if d.payload ? value then row.receiver else row.id);
                item = toString d.support.item;
              };
            in
            {
              id = H "den-effect" (attrNames fields) (l: fields.${l});
              inherit admitted key p site repeated;
              # What a function gave for one entity, and reads nothing new here, says what it said above, and the host has its part.
              said = repeated && up != null && (let x = start.regs.${p}; in (x.only or { }) ? ${row.kind} && !x.pattern.whole && builtins.all (n: up.bound.sources.${n} or null == current.sources.${n} or null) (attrNames x.pattern.formals));
              # what stands in a scope opened below reads that scope; a module is read when all is settled, and then asks the finished entity
              row = if f.key == start.key then row // { inherit (f.bound) context sources; } else row // {
                inherit (f.bound) context sources;
                settled = row.settled // removeAttrs f.bound.context (filter (n: f.bound.sources.${n} == row.sources.${n} or null) (attrNames row.settled));
                childScope = f;
              };
              d = destination;
              inherit (held) provided;
              # the host's own firing brought the host what is the host's
              hostSide = !repeated && held.hostSide;
              fn = d.support.fn or null;
              inherit (fields) receiver item;
              # whether its author said who receives it
              addressed = (part.receiver or null) != null;
              positions = positionsOf f d;
            };
          # Given the same at the host, it fires here as well: the user has not had what it includes. What it provides or binds stands where the
          # host's firing put it, unless a receiver is named. What it asks to be built is one request with the host's where the policy could
          # read the same (`once`, core/kernel.nix).
          kept = a: !a.repeated || a.d.ctor == "realize" || a.d.payload or { } ? receiver && !a.said || a.d.payload or { } ? route || a.d.ctor == "deliver" && !(a.d.payload ? module);
          direct = lib.imap0 (i: a: a // {
            inherit key row; repeated = false;
            d = a.d // { payload = removeAttrs a.d.payload [ "value" ]; };
            id = H "den-attached" [ "source" "member" ] (l: { source = a.id; member = row.id; }.${l});
            receiver = row.id; hostSide = true; attached = true; positions = positionsOf start { found = start.held i; };
          }) attached ++ filter kept (map (entry start) start.direct);
          creates = a: a.d.payload ? scopeTarget && row.kind != "flake-parts";
          later = a: (creates a || a.d ? chained || a.d.ctor == "member") && row.kind == "user" && row.registeredAtHost a.p && row.registrant a.p != key;
          # what was opened below
          opened = openedAt { inherit row direct start; };
          here = map ({ f, d }: entry f d) opened.effects;
          dispatched =
            if builtins.any later direct then
              throw "den: policy '${(lib.findFirst later null direct).site.display}' returned a resolve effect at scope '${row.scopeName}' through late dispatch; use den.schema.${row.kind}.includes"
            else if row.kind == "host" && row.focus == null && builtins.any (a: a.d.declaredUser or false) direct then
              map (a: if !(a.d.declaredUser or false) then a else a // { userFrame = start; }) (filter (a: !creates a || a.d.declaredUser or false) direct)
            else
              filter (a: !(creates a)) direct ++ here;
        in {
          inherit dispatched start row opened;
          # what guests hold
          guests = map ({ f, d }: entry f d) opened.guests;
        };
      # The effects that stand, each once by its identity, in the order they were written. Whether they stand the places have decided.
      settle = firings: { reached = map (x: x.a) (builtins.genericClosure { startSet = map (a: { key = "${a.d.ctor}:${a.id}"; inherit a; }) firings; operator = _: [ ]; }); };
      hostFired = mapAttrs (key: row: fire key row null) hosts;
      # what a host's own policies, or a place above it, exclude there
      excludedFirst = k: if hosts ? ${k} then aspectsOf hostFired.${k}.start.excluded else [ ];
      aspectsOf = refs: map cuts.target (filter (ref: !(ref.__isPolicy or false)) refs);
      requests = mapAttrs (key: row:
        let
          result = hostFired.${key};
          fired = result.dispatched;
          targets = filter (a: a.d.ctor == "realize") fired;
          paths = map (a: a.d.target.intoAttr) targets;
          valid = builtins.tryEval (builtins.deepSeq paths true);
        in if row.kind != "host" || valid.success then {
          inherit fired;
          inherit result;
          inherit (result) start;
          failed = false;
        } else {
          fired = [];
          failed = true;
          original = builtins.deepSeq paths (throw "den: refused policy output at ${key}");
        }) hosts;
      placeAt = key: placesFired.${key};
      placesFired = if !active then { } else mapAttrs (_: r: r.start) (hostFired // memberFired // createdFired);
      # of a host that refuses nothing is known: it says so in its own build
      settledHost = k: active && hostFired ? ${k} && !(requests.${k}.failed or false);
      # What stands at each entity, by itself. A host is built from its own and its users', and no other host is asked for it: `ofHost`. Whoever
      # lists the outputs of the flake, or the positions of an attribute, asks for all.
      passes = if !active then { } else mapAttrs (_: r: (settle r.fired).reached) requests // mapAttrs (_: r: (settle r.dispatched).reached) memberFired // mapAttrs (_: r: (settle r.dispatched).reached) createdFired;
      hostPass.reached = concatMap (k: passes.${k} or [ ]) (attrNames hosts);
      heldBy = builtins.groupBy (k: rows.${k}.host) (attrNames members ++ attrNames createdRows);
      ofHost = lib.genAttrs (lib.unique (attrNames hosts ++ attrNames heldBy)) (h: let
          here = [ h ] ++ lib.remove h (heldBy.${h} or [ ]); everything = concatMap (k: passes.${k} or [ ]) here; reached = filter (a: !a.row.created) everything; stood = concatMap contributed reached; by = of: builtins.groupBy of;
        in {
          inherit reached everything;
          brought = by (c: c.node) (filter (c: c.node != null) stood);
          standing = by (c: c.stands) (filter (c: c.stands != null) (stood ++ concatMap contributed (concatMap (k: (openingAt k).guests or [ ]) here)));
          routes = filter (a: a.d.ctor == "deliver" && a.d.payload ? route) reached;
          occurrences = by (x: x.node) (concatMap occurring everything);
        });
      # the host of a node, and of what stands beside it
      over = node: ofHost.${rows.${lib.removePrefix "provided-" node}.host or ""} or null;
      at = host: field: place: if host == null then [ ] else host.${field}.${place} or [ ];
      # the same of a scope a policy opened, where nobody says whose it is: that is known from all
      scopeRows = lib.listToAttrs (map (s: lib.nameValuePair s.key s.row) scopes);
      overAny = place: if rows ? ${lib.removePrefix "provided-" place} then over place else if scopeRows ? ${place} then over scopeRows.${place} else null;
      outputRequests = if !active then [] else
        let
          # one of a host contained that cannot be read hides no other's outputs either
          unread = lib.filterAttrs (_: r: !(builtins.tryEval (builtins.deepSeq (map (a: a.d.target.intoAttr) (filter (a: a.d.ctor == "realize") r.dispatched)) true)).success) memberFired;
          contained = if unread == { } then memberPass else settle (concatMap (r: r.dispatched) (attrValues (removeAttrs memberFired (attrNames unread))));
          failures = lib.filterAttrs (_: r: r.failed) requests // unread;
          targets = filter (a: a.d.ctor == "realize") (hostPass.reached ++ contained.reached);
        in lib.foldr (k: lib.warn "den: policy failed at ${k}; outputs it may add elsewhere are missing")
          targets (attrNames failures);
      # A request to build, as the one that asks: `application`, which policy, what it could read, and which of its effects it is;
      # `place` and what is above it; `label`, for a message.
      requestOf = a:
        let
          f = a.row.childScope or null;
          opened = f != null && f.key != a.row.id;
          within = a.row.chain ++ [ "system/${a.row.context.system or ""}" "flake" ];
        in {
          application = applicationOf a.site.origin a.p a.d;
          place = placeOf a;
          at = if opened then orderedBy f else a.row.scopeName;
          above = if opened then map scopeKey (builtins.tail f.above) ++ within else builtins.tail within;
          label = "policy `${a.site.display}` at ${if opened then f.label else a.row.scopeName}";
        };
      # The name Den puts a scope's requests in order by: every entity it stands under, by kind.
      orderedBy = f:
        let system = f.context.host.system or (f.context.home.system or (f.context.system or null)); in
        builtins.concatStringsSep "," (lib.mapAttrsToList (k: v: "${k}=${v}") (
          mapAttrs (_: v: v.name) (lib.filterAttrs (_: v: builtins.isAttrs v && v ? name) (removeAttrs f.context [ "self" ]))
          // lib.optionalAttrs (system != null) { inherit system; }
        ));
      # Whether what stands at a place stands at its entity as well: not out of an isolated scope, nor out of an entity with a class.
      liftsOut = place:
        let f = lib.findFirst (f: scopeKey f == place) null (concatMap (o: o.opened.scopes) openings); in
        f == null || !(f.hidden or false || builtins.any (g: g ? bindings && (g.context.${g.kind} or null) ? class) (f.above ++ [ f ]));
      applicationOf = origin: name: d: builtins.toJSON [ (if origin != null then [ origin ] else d.support.creator or name) d.view d.written ];
      # what a host's place bound, for its own modules
      local = mapAttrs (k: r: lib.optionalAttrs (settledHost k) (mapAttrs (_: v: builtins.seq r.served v) hostFired.${k}.start.gives)) hosts;
      memberFired = if !active then { } else mapAttrs (k: r: fire k r (if settledHost r.host then hostFired.${r.host}.start else null)) members;
      memberPass.reached = concatMap (k: passes.${k} or [ ]) (attrNames members);
      # The scopes policies opened below a node that are no nodes of the fleet's graph: positions of the attributes all the same.
      # Read by the attributes alone.
      openings = lib.mapAttrsToList (key: r: { inherit key r; inherit (r) opened; }) (lib.filterAttrs (_: r: r != { }) (mapAttrs (k: _: openingAt k) rows));
      openingAt = k: if !active then { } else if requests ? ${k} then (if requests.${k}.failed then { } else requests.${k}.result) else memberFired.${k} or createdFired.${k};
      scopes = concatMap ({ key, r, opened }: map (f: {
        key = scopeKey f;
        inherit (f) kind name;
        row = key;
        parent = if f.parent == r.start.key then key else "scope/${f.parent}";
        apart = isApart f;
        id = f.context.${f.kind}.id_hash or null;
        # what it holds that the row does not
        own = removeAttrs (lib.filterAttrs (n: _: f.bound.sources.${n} or null != r.row.sources.${n} or null) f.bound.context) [ "self" ];
      }) opened.scopes) openings;
      # What each reached effect brings, by where it stands: { node; class; modules; }, `modules` read only where the class is. The kernel joins it with what the
      # aspects' graph projects there, before any route is read, so a built entity and `resolve` read one thing.
      #   an included aspect   every class it has, at the entity the policy acts for. What of a user's the host takes stands
      #                        in the node beside the user, as what its aspects provide does
      #   a provided module    its class alone, and `kept` where Den leaves it there: what Den's own policies carry on (`os`
      #                        content to the host) they carry of an aspect, not of a module
      contributed =
        a:
        let
          inherit (a) row d;
          spec = d.payload;
          target = row.context.host or { };
          class = row.class or target.class;
          self = (spec.receiver.id_hash or row.id) == row.id;
          # an isolated scope lets nothing out but what is named to a receiver
          held = heldIn a;
          own = !(spec ? value) && row.kind == "user" && self;
          node = if own then a.key else row.host;
          provided = H "den-contribution" [ "effect" ] (_: a.id);
          # the place it stands at: where it was given, unless it is named to another
          stands = node: if !a.addressed && node == (if row.kind == "user" then a.key else row.host) then placeOf a else node;
          # what the host takes of it as well stands where it was given all the same
          again = c: c // { stands = null; };
          # `source`: the position the module reads at, where it is one that may stand at others too
          at = node: class: name: source: given: module: {
            inherit class;
            node = if held then null else node;
            stands = stands node;
            inherit (a) repeated;
            modules = lib.optional given (keyed (key: if readingAt == null || source == null then key else placedKey source key) class name (builtins.seq row.served (denMod module)));
          };
          included =
            position:
            let
              aspect = position.value;
              source = if self then placeOf a else row.host;
              prepare = node: class: module:
                if readingAt == null then policyClass (row.settled or row.context) (aspect.meta or null) module
                else readingAt { inherit node source; written = writtenIn position; key = { name = "den:${class}@${position.site}"; at = ":anon-1"; }; } (policyClass (row.settled or row.context) (aspect.meta or null) module);
              has = filter (c: aspect ? ${c}) classNames;
              everything = node: map (c: at node c position.site source (aspect.${c} != null) (prepare node c aspect.${c})) (
                # what a battery sets on the host goes there from the user itself
                filter (c: node == a.key || node == row.host || c != "den:to-host") has
              );
            in
            if
              aspect.__isPolicy or false
              || aspect.__includeElement or false
              || lib.isFunction aspect
              || builtins.isList aspect
              || aspect ? _type
              || aspect == { }
            then
              [ ]
            else if row.kind == "user" && position.offer then
              everything "provided-${a.key}"
            else if self then
              everything node
              ++ lib.optionals (own && !(a.said or false) && (a.hostSide || a.provided || row.accepts class)) (map again (everything "provided-${a.key}"))
            else
              # named to one receiver: its own class alone
              let
                dest = spec.class or class;
              in
              lib.optional (aspect.${dest} or null != null) (at row.host dest position.site source true (prepare row.host dest aspect.${dest}));
        in
        if d.ctor == "realize" || a ? userFrame then
          [ ]
        else if spec ? refusedHere then
          # the host refuses, and so does whatever is built from the place it concerns, in any class
          [ { node = row.host; inherit (rows.${row.host}) class; modules = [ spec.refusal ]; stands = null; } { node = null; class = null; modules = [ spec.refusal ]; stands = placeOf a; } ]
        else if spec ? refusedAt then
          map (k: {
            node = k;
            inherit (rows.${k}) class;
            modules = [ spec.refusal ];
            stands = k;
          }) spec.refusedAt
        else if forMember a || ((spec ? module || spec ? includes) && !a.admitted) then
          [ ]
        # a binding is read where it was made, by the position (core/decide.nix)
        else if d.ctor == "member" then
          [ ]
        else if spec ? scopeTarget then
          if row.kind == "flake-parts" && spec.scopeTarget == "host" then
            [ ]
          else
            throw "den: resolve.to ${spec.scopeTarget} needs a child scope"
        else if spec ? route || spec ? pipe || spec ? spawn || spec ? cut then
          [ ]
        else if d.ctor != "deliver" then
          throw "den: unsupported ${d.ctor} at ${a.key}"
        else if
          spec ? includes
          && spec ? receiver
          && !(builtins.elem (spec.receiver.id_hash or null) (attrValues row.sources))
        then
          throw "den: include.at names ${
            spec.receiver.name or "<unknown>"
          }, which is not one of this policy instance's relata"
        else if spec ? includes && spec ? receiver && builtins.any (k: rows.${k}.created && rows.${k}.id == spec.receiver.id_hash) row.chain then
          throw "den: include.at names ${spec.receiver.name}, which ${
            if spec.receiver ? class then "a policy created; content for it from below is not supported yet" else "has no class"
          }"
        else if spec ? includes then
          concatMap included a.positions
        else if spec ? receiver && !(builtins.isAttrs spec.receiver) then
          throw "den: provide receiver is not an entity record"
        else if spec ? receiver && !own && (spec.receiver.id_hash or null) != row.receiver then
          throw "den: provide receiver is not the containing host at ${a.key}"
        else if !(builtins.elem (spec.class or class) classNames) then
          throw "den: provide to ${spec.class} at ${a.key}: `${spec.class}` is not a declared class (den.classes)"
        else
          let
            dest = spec.class or (if own then "homeManager" else class);
            module = node:
              let read = if readingAt == null then spec.module else readingAt { inherit node; source = if self then placeOf a else row.host; written = null; } spec.module;
              in if (spec.path or [ ]) == [ ] then read else lib.setAttrByPath spec.path read;
          in
          [ (at node dest provided null true (module node) // { kept = dest == "os"; }) ]
          ++ lib.optional (own && dest != "os" && (a.hostSide || row.accepts dest)) (again (at "provided-${a.key}" dest provided null true (module "provided-${a.key}")));
      heldIn = a: a.row.childScope.hidden or false && !a.addressed;
      guestsHold = concatMap ({ r, ... }: r.guests) openings;
      # What is built from a place holds what policies gave there and at the scopes opened below it, as far as the next entity.
      openedUnder = builtins.groupBy (s: s.parent) (filter (s: !s.apart) scopes);
      within = place: map (x: x.key) (builtins.genericClosure {
        startSet = [ { key = place; } ];
        operator = x: map (s: { inherit (s) key; }) (openedUnder.${x.key} or [ ]);
      });
      # the admitted positions, even where an aspect has no class content
      occurring = a:
        let spec = a.d.payload or {}; self = (spec.receiver.id_hash or a.row.id) == a.row.id; in
        if !(spec ? includes) || !a.admitted || forMember a then []
        else map (x: x // { node = if x.offer then "provided-${a.key}" else if self then a.key else a.row.host; }) (filter (x: x.origin != null) a.positions);
      # Who is named as a receiver where he cannot be one, and by whom. He refuses as well as the sender, for what was meant for him is missing.
      # Nothing is asked of the others but what their policies decided; one whose decisions throw says so in its own build.
      misnamed = builtins.groupBy (x: x.to) (concatMap (k:
        let
          named = a: let spec = a.d.payload or { }; id = spec.receiver.id_hash or null; in
            spec.refusedAt or (if spec ? includes && spec ? receiver && !(builtins.elem id (attrValues a.row.sources)) && builtins.isString id && receivers ? ${id} then [ receivers.${id} ] else [ ]);
          sent = builtins.tryEval (let xs = concatMap (a: map (to: { inherit to a; }) (lib.remove a.row.host (named a))) passes.${k}; in builtins.deepSeq (map (x: x.to) xs) xs);
        in if sent.success then sent.value else [ ]) (attrNames passes));
      given = host: place: class: concatMap (c: lib.optionals (c.class == class || c.class == null) c.modules) (at host "standing" place);
    in
    {
      inherit outputRequests excludedFirst requestOf applicationOf liftsOut orderedBy contentAt scopeKey placeOf within;
      # place -> class -> its modules of what policies gave there, and the routes that stand there
      standingAt = place: given (overAny place) place;
      # the same of a place below the host of `row`
      standingBelow = row: given (over row);
      # the same without what a policy listed above gave there already
      ownAt = place: class: concatMap (c: lib.optionals ((c.class == class || c.class == null) && !(c.repeated or false)) c.modules) (at (overAny place) "standing" place);
      routedAt = place: let host = overAny place; in if host == null then [ ] else filter (a: placeOf a == place) host.routes;
      # of one host: its policies' effects, the routes among them, and what they bring to a node
      reachedOf = h: ofHost.${h}.reached or [ ];
      routesOf = h: ofHost.${h}.routes or [ ];
      broughtAt = node: at (over node) "brought" node;
      frameAt = key:
        let item = lib.findFirst (a: a ? userFrame) null (requests.${key}.fired or []);
        in if item == null then null else item.userFrame;
      userFrames = lib.listToAttrs (map (a: lib.nameValuePair a.key a.userFrame) (filter (a: a ? userFrame) hostPass.reached));
      spawnsAt = k: if !(members ? ${k}) then [ ] else filter (a: a.d.ctor == "deliver" && a.d.payload ? spawn) (passes.${k} or [ ]);
      inherit scopes;
      pipes = builtins.groupBy placeOf (
        filter (a: a.d.ctor == "deliver" && a.d.payload ? pipe) (hostPass.reached ++ memberPass.reached ++ createdPass.reached)
      );
      bindings = local;
      pending = mapAttrs (_: r: if r.failed then r.original else lib.unique (map (x: { inherit (x) name needs; }) r.start.pending)) requests;
      # Inspection reads only surviving cuts. No discarded policy is invoked for its explanation.
      policyCuts = builtins.groupBy (x: x.key) (concatMap (a:
        map (ref: { inherit (a) key; by = a.site.display; target = ref.name; })
          (filter (ref: ref.__isPolicy or false) (a.d.payload.cut or []))
      ) (hostPass.reached ++ memberPass.reached ++ createdPass.reached));
      # entity -> what is excluded there, battery calls among it, which are no aspects of the graph
      cutAt = key: if !active || !(rows ? ${key}) then [ ] else filter (t: t != null) (aspectsOf (placeAt key).excluded);
      # the scopes opened at an entity
      childrenAt = key: if active && placesFired ? ${key} then (placeAt key).children else [ ];
      # entity -> the reading it was decided by, or null where nothing was brought or excluded there
      readAt = key: if !active || !(rows ? ${key}) || !(settledHost rows.${key}.host || rows.${key}.created) then null else (placeAt key).graph;
      # What policies include emits attributes where it stands, as what is included by hand does.
      emitted = builtins.groupBy (x: x.node) (concatMap (a:
        if !(a.d.payload ? includes) || !a.admitted || forMember a then [ ]
        else map (x: { node = if (a.d.payload.receiver.id_hash or a.row.id) == a.row.id then placeOf a else a.row.host; oid = x.site; label = "a part ${if a.site.display == "scope-content" || a.site.display == "include" then "of a kind's includes" else "that policy `${a.site.display}` includes"}"; unnamed = unnamedAt a x; entry = x.value; })
          (filter (x: !x.offer && builtins.isAttrs x.value) a.positions)
      ) (hostPass.reached ++ memberPass.reached ++ createdPass.reached ++ guestsHold));
      occurrencesAt = node: at (over node) "occurrences" node;
      occurrences = concatMap (h: attrValues h.occurrences) (attrValues ofHost);
      # what each entity asks of the walk while its policies are decided
      askedAt = key: if !active || !(placesFired ? ${key}) then null else placesFired.${key}.asked;
      checkSettlement = key: if active && requests.${key}.failed or false then requests.${key}.original
        else if !active then true else if requests ? ${key} then requests.${key}.start.settledHere else if memberFired ? ${key} then memberFired.${key}.start.settledHere else true;
      # what a host's own policies add to it beside content: why it is refused, and the names bound there
      modulesAt = k: if !active || !(hosts ? ${k}) then [ ] else lib.optional requests.${k}.failed requests.${k}.original
        ++ map (x: throw "den: policy `${x.a.site.display}` at ${x.a.row.scopeName} names ${rows.${k}.scopeName} as the receiver of what it sends, and that is no entity it fires for; a receiver is the source entity or one of its ancestors. Built all the same, it would lack what was sent") (misnamed.${k} or [ ])
        ++ lib.optional (local.${k} != { }) { _module.args = local.${k}; };
    };
}
