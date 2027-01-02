# ONE PLACE: which policies stand here, and which value each name has. gen-aspects' walk says where a policy is listed and what is cut there,
# gen-program fires each for every view of the names given here and decides, gen-scope's `ascend` drives. What is written here is Den's part:
#
#   a listing    a policy is an aspect of the tree (core/policy-elements.nix), so it stands where the walk reaches it
#   it brings    what it includes, as the content of that aspect, below every cut at the listing
#   it excludes  a cut at the place it is listed at: the aspect, the unnamed part, what a function gave; "" for the place itself
#   a name       has the value its nearest place gives it. Two unequal ones are refused where the name is taken
#   the rest     what two readings leave open is the model's third value: refused by name, by what depends on it
#
# THE LAST READING. Everything that fired is taken to stand, with every exclude it says, and the place is read once. Where that agrees, it is
# what stands. Else nothing is known, and two readings close in: what surely stands, under every cut that may hold, and what may, under those
# that surely do. The model's answers give the next pair, until nothing moves. Whoever may be listed is handed on, the nearest listing first,
# so a policy behind a cut is not applied, and a name is not absent while one who was not heard may still give it.
#
# A WHOLE CONTEXT (`args:`, `args@{ ... }`) is one application, to the closed place. If what it returns changes a name there, the scope it was
# given was not the closed one: refused by name.
{
  lib,
  gen ? null,
  same ? null,
  # whether an entity opens and closes a policy as a whole: one of Den's own
  isChannel ? _: false,
  isClosed ? _: false,
  isInert ? _: false,
}:
let
  inherit (builtins)
    all
    any
    attrNames
    attrValues
    concatMap
    concatStringsSep
    elem
    filter
    groupBy
    head
    length
    mapAttrs
    ;
  P = gen.program;
  terms = (gen.algebra.term gen.identity.hashIdentity).term;
  inherit (terms) has not;
  origins = import ./policy-origin.nix;
  inherit (import ./call-cut.nix { inherit lib gen; }) without unfound;
  who = import ./occurrence.nix { inherit lib gen; };
  setOf = xs: lib.genAttrs xs (_: true);
  address = origin: if origin == null then null else origins.address origin;
  quoted = xs: concatStringsSep " and " (map (n: "policy `${n}`") (lib.unique xs));
  # Whether an exclude of a policy names this one. One made strict is its lister's: what is excluded above does not reach it.
  namedIn = xs: let taken = origins.taken xs; in c: filter (x: !(c.isAbove or false && x.strict or false)) (taken c);
  names = c: x: namedIn [ x ] c != [ ];
  cutOf = ref: { inherit ref; policy = ref.__isPolicy or false; origin = origins.path ref; key = who.named ref; };
  register = { id, name, fn, origin ? null, ... }@x: x // { inherit origin; fn = origins.bodyOf origin fn; pattern = headerOf { inherit origin; policy.fn = fn; }; };
  # What a header asks for. `whole`: it is given all there is, by a binder, by `self`, or because nobody can read what it takes (a primop).
  # `less`: a header published by hand names fewer than the function under it takes.
  headerOf = x: let
      fn = origins.bodyOf (x.origin or null) x.policy.fn; p = gen.prelude.patternOf fn; published = fn ? __functionArgs && p.formals != { };
      under = if fn ? __functor then lib.functionArgs (fn.__functor fn) else { };
    in {
      formals = removeAttrs p.formals [ "self" ];
      whole = p.formals ? self || p.kind == "primop" || p.wholeArgumentBound && !published;
      less = published && attrNames (removeAttrs under (attrNames p.formals)) != [ ];
    };
  elementOf = item: if builtins.isAttrs item.entry then lib.findFirst (x: x.__includeElement or false && x.payload ? at) null (let xs = item.entry.includes or [ ]; in if builtins.isList xs then xs else [ ]) else null;
  idAt = item: item.eid.id or item.eid;
  # what an item says it excludes: a list of the tree by itself, and what a policy brought as the data it carries first
  saidIn = item: let own = item.entry.excludes or [ ]; xs = item.entry.includes or [ ]; in (if builtins.isList own then lib.flatten own else [ ])
    ++ lib.optionals (builtins.isList xs && xs != [ ] && (head xs).__includeElement or false) (head xs).payload.data.excludes or [ ];
  # what an item of a reading says, with what it could only carry as data
  valueOf = item: if item.entry == null then { } else if !(builtins.isAttrs item.entry) then item.entry else item.entry // lib.foldl' (acc: x: acc // x.payload.data or { }) { } (filter (x: x.__includeElement or false) (let xs = item.entry.includes or [ ]; in if builtins.isList xs then xs else [ ]));
  # What an exclude names without a node of the tree, as what the walk can know it by: a policy by its listing (a copy, one behind a condition and
  # one written in place have no node), a battery call and an aspect of another flake by their names, one of another evaluation by its declaration.
  hitsOf = ref: let key = who.named ref; in
    if ref.__isPolicy or false then item: let el = elementOf item; in el != null && el.tag == "policy" && !(el.payload.channel or false) && names (cutOf ref) el.payload
    else item: key != null && who.takes [ key ] (valueOf item);
  # whether it says any, asked of every item
  excludes = item: item.entry.excludes or [ ] != [ ] || (let xs = item.entry.includes or [ ]; in builtins.isList xs && xs != [ ] && (head xs).payload.data.excludes or [ ] != [ ]);
  indexOf = x: lib.lists.findFirstIndex (y: y == x) 0;
  # verdicts of the model that count as standing
  surely = [ "T" ];
  perhaps = [ "T" "U" ];
  # the items of a reading, each once
  itemsOf = g: (gen.graph.expandPreorder { } { roots = map (key: { inherit key; }) g.roots; key = x: x.key; edges = x: map (key: { inherit key; }) (g.itemAt x.key).successors; }).nodes;
  # one policy is one registration, wherever it is listed
  idOf = el: at: if el.payload.channel or false then "den:channel:${el.payload.name}" else if el.payload.origin or null == null then at else same.policy el.payload.origin null null;
in
rec {
  inherit names headerOf register elementOf idOf valueOf;
  # the items below some of a reading that are not a listed policy's
  below = { graph, roots, ... }: map (x: graph.itemAt x.key) (gen.graph.expandPreorder { } { roots = map (key: { inherit key; }) roots; key = x: x.key; edges = x: let item = graph.itemAt x.key; in lib.optionals (elementOf item == null) (map (key: { inherit key; }) item.successors); }).nodes;
  # policies as a reading has them where they are listed and nothing else is: one that is listed twice stands once
  listOf = ps: let items = lib.imap0 (i: { p, ... }: rec { eid = "list/${toString i}"; successors = [ ]; entry.includes = [ { __includeElement = true; tag = "policy"; payload = p // { at = eid; }; } ]; }) (builtins.genericClosure { startSet = map (p: { key = idOf { payload = p; } null; inherit p; }) ps; operator = _: [ ]; }); in
    { roots = map (x: x.eid) items; itemAt = let at = lib.listToAttrs (map (x: lib.nameValuePair x.eid x) items); in k: at.${k} or null; nodeOf = _: null; aboveIs = _: false; givenTo = _: { }; };
  # f: the place: { key; kind; label; context; sources; ask; self; includes; waiting; before; cut; doubt; }, with what stands above it.
  # listed: what the tree lists here where nothing is brought or cut, or null where only the walk can say. rootsOf: a reading -> the items
  # that are the place itself. aspectIds: an aspect's key -> the nodes an exclude of it names. door: registration, context, sources -> its
  # application for gen-program. normal: what the effects of a policy come to at this place.
  settle =
    {
      f,
      listed ? null,
      rootsOf,
      aspectIds,
      rounds,
      door,
      normal,
    }:
    let
      given = removeAttrs f.context [ "self" ];
      # what is excluded above, and what the place's own kind excludes
      above = lib.imap0 (i: ref: cutOf ref // { id = builtins.toJSON [ f.key "above" i ]; isAbove = i < length f.cut; }) (f.cut ++ f.own or [ ]);
      # whether an exclude names something that the walk of Gen cannot leave out
      nodeless = ref: let key = who.named ref; in if ref.__isPolicy or false then true else key != null && (who.declared key == null || aspectIds ref == [ ]);
      late = attrValues (mapAttrs (_: head) (groupBy (x: x.id) (map (x: register x // { sure = !(x.open or false); }) (filter (x: !(any (c: c.policy && names c x) above)) f.waiting))));
      aboveIds = setOf (map (x: x.id) late);
      inert = all (c: isInert c.ref);
      # a list of policies and nothing else: there is no content to read
      plain = listed != null && !(f.holds or false);
      # what stands is known without the reading, and whoever builds from this place reads it: the same listings in the same order, each where it is then
      unread = s: let known = s // { flags = if any (v: v.ctor == "member") (firingsOf s) then modelOf s else (_: "T"); }; s' = ask known [ (question known surely surely) ]; low = answer s' 0; read = listingsIn s' low; in
        s' // { graph = low; rooted = _: false; told = s.listings; listings = mapAttrs (id: l: l // { spots = lib.imap0 (i: p: p // mapAttrs (n: _: (builtins.elemAt read.${id}.spots i).${n}) { at = 1; key = 1; node = 1; stand = 1; }) l.spots; }) s.listings; };

      # ── a reading, and the listings in it: registration -> { x; depth; spots = [ { at; node; place; } ] } ──
      # `s`: the state it was asked in, for whose words stand at the root
      layout =
        s: g:
        let
          bringers = concatMap (id: map (_: id) (s.parts.${id} or [ ])) (attrNames aboveIds);
          nodes = (gen.graph.expandPreorder { } {
            roots = map (key: { inherit key; depth = 0; by = null; }) g.roots;
            key = x: x.key;
            edges = x: map (key: { inherit key; depth = x.depth + 1; by = bringerOf x.key key x.by; }) (g.itemAt x.key).successors;
          }).nodes;
          # the policy that brings what stands at `key` in the list of `from`, or what is said of `from` itself
          bringerOf = from: key: by: let item = g.itemAt from; el = elementOf item; in
            if g.aboveIs (idAt item) then builtins.elemAt bringers (lib.toInt (lib.last (lib.splitString "/" (idAt (g.itemAt key)))))
            else if el == null || el.tag != "policy" then by else idOf el el.payload.at;
          holders = groupBy (x: x.to) (concatMap (x: map (to: { inherit to; from = x.key; }) (g.itemAt x.key).successors) nodes);
          # content written in place is known by where it stands in the list it is written in
          placeOf = key: let item = g.itemAt key; id = idAt item; from = (head holders.${key}).from; at = if id == null then null else builtins.match ".*/includes/(.*)" id; in
            if id != null && (at == null || g.instantiates ? ${id}) then id
            else "${placeOf from}/includes/${if at != null && builtins.match "[0-9]+" (head at) != null then head at else toString (lib.lists.findFirstIndex (x: builtins.isAttrs x && x.key or null == item.entry.key or "") 0 (g.itemAt from).entry.includes)}";
        in { inherit nodes holders placeOf bringerOf; };
      # What an exclude names and has no node of the tree, a battery call and an aspect of another flake, no walk of Gen can leave out: it is left
      # out of the reading here, below the place it is said at. MISSING IN GEN: a cut that names a part by what it is, not by a node. With it this goes. `says`: the items that exclude something, and by whose word they are there.
      seen = s: q: g: let
          here = layout s g; spots = removeAttrs calls [ "" ]; says = filter (x: excludes (g.itemAt x.key)) here.nodes;
          # A policy has its node, and an aspect; a copy of it has none, nor has what a call of an aspect gives: that is looked for where one stands.
          copies = filter (item: let el = elementOf item; in if el != null then el.tag == "policy" && !(lib.hasPrefix "den:policy:" (toString (g.nodeOf item))) else item.entry ? meta.denOf) (map (x: g.itemAt x.key) here.nodes);
          stand = filter (m: !(m.ref.__isPolicy or false) && nodeless m.ref || any m.hits copies);
          marksIn = key: stand (lib.imap0 (i: ref: { id = builtins.toJSON [ key i ]; inherit ref; hits = hitsOf ref; }) (saidIn (g.itemAt key)));
          calls = lib.filterAttrs (_: ms: ms != [ ]) (mapAttrs (_: stand) q.calls);
          enter = cut: key: lib.optional (!(any (m: m.hits (g.itemAt key)) cut)) (cut ++ marksIn key ++ lib.optionals (spots != { }) spots.${here.placeOf key} or [ ]);
          left = without gen { covered = calls."" or [ ]; inherit enter; } g;
        in g // (if calls == { } && all (x: marksIn x.key == [ ]) says then { layout = here; inherit says; }
          else { inherit (left) roots items; itemAt = k: left.items.${k}; says = filter (x: left.items ? ${x.key}) says; });
      listingsIn =
        s: g:
        let
          inherit (g.layout or (layout s g)) nodes holders placeOf bringerOf;
          roots = setOf (rootsOf g);
          # What a policy brings stands where the policy is listed, so what stands in its list says what it says there. What comes from above
          # stands at the place itself.
          standAt = lib.listToAttrs (concatMap (x: lib.optional (elementOf (g.itemAt x.key) != null) (lib.nameValuePair (idAt (g.itemAt x.key)) x.key)) nodes);
          placesOf = seen: key: if seen ? ${key} then [ ] else concatMap (from: if roots ? ${from} then [ "" ] else
            # a function of another flake is carried by a part that has its name
            if (g.itemAt from).entry.meta.__denFul or false then placesOf seen from else
            let place = placeOf from; part = builtins.match "(.*)/includes/[0-9]+" place; in
            if part == null then [ place ] else if g.aboveIs (head part) then [ "" ] else if standAt ? ${head part} then placesOf (seen // { ${key} = true; }) standAt.${head part} else [ place ]) (lib.unique (map (h: h.from) holders.${key} or [ ]));
          # Who leads here, on every way there is: a policy that brings it, or null for the place's own lists. What a function lists stands where the function does.
          upFrom = key: builtins.genericClosure { startSet = [ { inherit key; } ]; operator = x: lib.optionals (!(x ? by)) (lib.optional (roots ? ${x.key}) { key = "own"; by = null; }
            ++ map (h: let by = bringerOf h.from x.key null; el = elementOf (g.itemAt h.from); in if by == null || el != null && el.payload.hoisted or false then { key = h.from; } else { key = "by/${by}"; inherit by; }) holders.${x.key} or [ ]); };
          spots = lib.imap0 (rank: x: x // { inherit rank; }) (concatMap (x: let item = g.itemAt x.key; el = elementOf item; in lib.optional (el != null && el.tag == "policy") {
            inherit (x) depth by key; inherit el; ways = map (x: x.by) (filter (x: x ? by) (upFrom x.key));
            # the entities that the function it is written in was applied to; what a declared aspect lists is written in none
            givenTo = (lib.foldl' (acc: x: if acc.end || x ? by then acc else let item = g.itemAt x.key; to = g.givenTo item; in { inherit to; end = to != { } || elementOf item == null && g.nodeOf item != null; }) { end = false; to = { }; } (upFrom x.key)).to; inherit (el.payload) at; id = idOf el el.payload.at; node = g.nodeOf item; stand = idAt item; places = lib.unique (concatMap (key: placesOf { } key ++ lib.optional (elem key g.roots) "") (if el.payload.hoisted or false then map (h: h.from) holders.${x.key} or [ ] else [ x.key ]));
          }) nodes);
        in
        mapAttrs (id: xs: {
          inherit (head xs) depth rank; spots = xs;
          x = register ((head xs).el.payload // { inherit id; fn = head (head xs).el.payload.fn; });
        }) (groupBy (x: x.id) spots);



      # ── firing ──
      withSelf = xs: xs // { self = xs; };
      apply = names: sources: x: door x (if x.pattern.whole then withSelf names else names) (if x.pattern.whole then mapAttrs (n: _: sources.${n} or (f.sourceOf n)) names // { self = f.key; } else sources) // { at = "here"; when = has "listed:${x.id}"; };
      bridge = prior: P.instanceDeclarations {
        fact = v: { head = "fires:${v.firing}"; relata = [ ]; };
        abnormal = { policy, at }: { head = "struck:${policy}"; relata = [ ]; };
        supplies = [ "context" ];
        inherit prior;
      };
      drive = { bottom, advance, settledBy }: let r = gen.scope.ascend { members = [ "s" ]; bottomOf = _: bottom; advance = v: { s = advance v.s; }; settledBy = _: settledBy; bound = lib.range 1 rounds; }; in { inherit (r) settled; value = r.values.s; };
      fire = prior: apps: let
          rounds = drive { bottom = bridge prior apps; advance = v: bridge v [ ]; settledBy = _: r: r.settled or false || r ? left; }; r = rounds.value;
        in if r ? left || r.refused or false then throw "den: a policy at ${f.label} cannot be applied: ${r.left.witness.message or (r.message or (builtins.toJSON (r.code or r.left.code)))}" else if rounds.settled then r
        else throw "den: the names at ${f.label} do not settle: ${quoted (map (v: nameOf v.policy) (attrValues r.firings))} still give each other new values";
      nameOf = id: state'.regs.${id}.name or id;
      state' = last;

      # what each firing says, by what it may be: brought content, cuts
      firingsOf = s: if s.r == null then [ ] else attrValues s.r.firings;
      # An exclude that a function of an entity below says, or an unnamed policy written there, is for that entity: it cuts nothing here (`aimed`).
      aimOf = s: id: let l = s.listings.${id} or { }; in if l.x.origin or null != null then { } else removeAttrs (lib.mergeAttrsList (map (p: p.givenTo) l.spots or [ ])) (attrNames f.sources);
      cutsOf = s: filter (c: aimOf s c.policy == { }) (cutsSaid s);
      cutsSaid = s: concatMap (v: lib.imap0 (i: ref: cutOf ref // { inherit (v) head policy; id = builtins.toJSON [ f.key v.head i ]; }) (v.payload.cut or [ ])) (firingsOf s);
      own = d: d.ctor == "deliver" && d.payload ? includes && f.receives d;
      effectsOf = s: want: mapAttrs (_: vs: normal (builtins.sort (a: b: a.index < b.index) vs)) (groupBy (v: v.policy) (filter (v: elem (s.flags v.head) want) (firingsOf s)));
      saidBy = s: let said = effectsOf (s // { flags = _: "T"; }) surely; in concatMap (id: map (d: d // { policy = id; }) (said.${id} or [ ])) (attrNames s.regs);
      # whether nothing that was brought can hold a policy
      bringsClosed = s: all (d: isClosed d.payload.includes) (filter own (saidBy s));
      # at a stand: the policy itself, and each of its effects as a part of its own
      # each in its place among all that the policy ever said, so a place inside one is the same in every reading
      # A policy from above that is listed here too brings it where it is listed, once.
      # `atRoot`: whose words stand at the root of a reading, and not where it is listed.
      partsOf = atRoot: brought: s: above: id: map (head: { includes = if above != atRoot id then [ ] else concatMap (d: lib.optionals (d.head == head) d.payload.includes) (filter own (brought.${id} or [ ])); }) (s.parts.${id} or [ ]);
      content = atTop: here: probe: partsOf: at: el: if el.payload.here or false then { includes = f.includes; } else if el.payload.aside or false then { includes = here; } else if el.payload.above or false then { includes = concatMap (partsOf true) atTop; } else { includes = [ (el // { payload = el.payload // { inherit at; }; }) ] ++ partsOf false (idOf el at) ++ lib.optional (probe != [ ]) { includes = probe; }; };
      atRoot = s: id: aboveIds ? ${id} && !(s.sure ? ${id});
      question = s: brought: cuts: {
        inherit (f) entity context sources;
        above = late != [ ];
        here = f.includes != [ ];
        aside = false;
        late = content (attrNames aboveIds) [ ] [ ] (partsOf (atRoot s) (effectsOf s brought) s);
        inherit (byPlace (excluding s brought cuts)) cuts calls;
      };
      byPlace = xs: let at = of: lib.filterAttrs (_: xs: xs != [ ]) (mapAttrs (_: ps: attrNames (setOf (concatMap (p: of p.c) ps))) (groupBy (p: p.place) xs)); in {
        cuts = at (c: c.ids); calls = lib.filterAttrs (_: ms: ms != [ ]) (mapAttrs (place: ps: map (p: { inherit (p.c) id ref; hits = hitsOf p.c.ref; }) (filter (p: !(p.c.policy && place == "")) ps)) (groupBy (p: p.place) xs)); };
      # every exclude in force, with each place it is said at
      excluding = s: brought: cuts: let idsOf = idsIn s; holds = heldIn s brought; read = if elem "U" cuts then s.lows // mapAttrs (i: l: l // { spots = l.spots ++ s.lows.${i}.spots or [ ]; }) s.highs else s.lows;
          spotsOf = id: if aboveIds ? ${id} then [ "" ] else concatMap (x: x.places) (read.${id}.spots or [ ]); in
          concatMap (c: let c' = c // { ids = idsOf c; }; in map (place: { inherit place; c = c'; }) (filter holds (spotsOf c.policyOf))) (filter (c: elem (if c.would or false then "U" else s.flags c.head) cuts) (sayers s))
            ++ map (c: { place = ""; c = c // { ids = idsOf c; }; }) (above ++ lib.optionals (elem "U" cuts) (lib.imap0 (i: ref: cutOf ref // { id = builtins.toJSON [ f.key "doubt" i ]; }) f.doubt));
      # a place inside what a policy brings is there only while that is brought
      heldIn = s: brought: let
          ids = groupBy (x: x.stand) (concatMap (l: map (x: { inherit (x) stand; inherit (l.x) id; }) l.spots) (attrValues s.listings));
          step = "/includes/"; from = before: rest: if rest == [ ] then true else
            (let m = builtins.match "([0-9]+)/.*" (concatStringsSep step rest); in m == null || all (x: elem (s.flags (builtins.elemAt s.parts.${x.id} (lib.toInt (head m) - 1))) brought) ids.${before} or [ ])
            && from "${before}${step}${head rest}" (builtins.tail rest);
        in place: let path = lib.splitString step place; in from (head path) (builtins.tail path);
      sayers = s: map (c: c // { policyOf = c.policy; policy = c.ref.__isPolicy or false; }) (cutsOf s ++ standsSaying s ++ wouldCut s);
      # A CUT IS SETTLED unless it rests on a missing name: who says it reads the name as absent, or another who asks for the name would take him away if it
      # were there. A settled one is obeyed, and what it takes is never fired for want of a name. What one who asks would exclude he is asked himself, with
      # a throw for the name; where his answer hangs on the name's value, or he brings what may hold a policy, he may take anybody (`takes` null).
      # An exclude that came out without the name does not hang on it, whatever the header says: he says it with the
      # name and without it (`says`), so it holds as surely as he stands and has the names he cannot do without (`standsSaying`).
      wouldSay = x: let
          inherit (x) lacks; caught = v: let r = builtins.tryEval v; in if r.success then r.value else null;
          firings = caught (let vs = attrValues (bridge null [ (apply (given // lib.genAttrs lacks (n: throw "den: `${n}` is not known yet")) (removeAttrs f.sources [ "self" ] // lib.genAttrs lacks (n: f.sourceOf "${n}/unknown")) x) ]).firings; in builtins.seq (length vs) vs);
          cuts = map (v: caught (let refs = v.payload.cut or [ ]; in builtins.seq (length refs) refs)) (if firings == null then [ ] else firings);
          refs = map (ref: caught (let c = cutOf ref; in builtins.deepSeq [ c.policy c.origin c.key ] ref)) (concatMap (c: if c == null then [ null ] else c) cuts);
          known = caught (all (d: !(d.payload ? refusal) && (!(d.payload ? includes) || isClosed d.payload.includes)) (normal firings));
        in { takes = if firings == null || elem null refs || known != true then null else refs; says = filter (ref: ref != null) refs; };
      askers = s: filter (x: !x.pattern.whole && any (n: !(given ? ${n} || (if s.r == null then { } else s.r.supplied.here or { }) ? ${n})) (attrNames x.pattern.formals)) (attrValues s.regs);
      someUnheard = s: !s.heard && (s.doubted or false || fresh (waits s true s.may) != [ ]);
      wouldCut = s: if !s.careful || !(someUnheard s) then [ ] else concatMap (x: lib.imap0 (i: ref: cutOf ref // { head = "would:${x.id}"; policy = x.id; id = builtins.toJSON [ f.key "would:${x.id}" i ]; would = true; }) (if x.would.takes == null || aimOf s x.id != { } then [ ] else x.would.takes)) (askers s);
      standsSaying = s: concatMap (x: lib.imap0 (i: ref: cutOf ref // { head = "says:${x.id}"; policy = x.id; id = builtins.toJSON [ f.key "says:${x.id}" i ]; }) (if aimOf s x.id != { } then [ ] else x.would.says)) (filter (x: x.lacks != [ ] && !x.pattern.whole && all (n: x.pattern.formals.${n} || giversOf s x.id n != [ ]) x.lacks) (attrValues s.regs));
      giversOf = s: id: n: filter (v: v.ctor == "member" && v.policy != id && v.payload ? ${n}) (firingsOf s);
      lastIds = idsIn last;
      # an exclude said at the place itself, and so for all of it
      forAll = s: c: aboveIds ? ${c.policyOf} || any (x: elem "" x.places) (s.listings.${c.policyOf}.spots or [ ]);
      # the nodes an exclude names: a policy's own, and where it is none every listing of one that it names
      idsIn = s: let named = namedIn (map (l: l.x // { inherit (l) spots; }) (attrValues s.listings)); in c:
        if c.ref.__isPolicy or false then lib.unique (aspectIds c.ref ++ concatMap (x: filter (n: n != null) (map (p: p.node) x.spots)) (named c)) else aspectIds c.ref;

      # ── the states, each made from the one before; the n-th question is known when those before it are answered ──
      undecided = _: "U";
      ask = s: qs: s // { asks = qs; from = s.from + length s.asks; };
      answer = s: i: seen s (builtins.elemAt s.asks i) (f.ask.answer (s.from + i)) // { brought = setOf (concatMap (l: map (x: x.at) l.spots) (attrValues s.listings)); };
      # Everything that fired is first taken to stand, with every exclude it says. Where the reading under those agrees, and each exclude is still
      # said at the same places, all of it is reached from the place's own lists under every cut there can be: that reading is the last one.
      # Else nothing is known, and the two readings close in on what is: one holds what surely stands, one what may.
      guess = s: pair (s // (if f.doubt == [ ] then { flags = _: "T"; guesses = 2; } else { flags = undecided; guesses = 0; doubted = true; }));
      # THE RULE FOR A MISSING NAME: what rests on its absence is final only if nobody who could give it was cut by something that rests on that
      # same absence, however he is listed, held or brought, and whether the name is read as absent or waited for. So while somebody asks for a missing
      # name, nobody is cut away unheard (`careful`). Where that leaves something open, the place is read without the rule, and each open giver is taken
      # to stand where that answer has him not, and the other way round (`assumed`): is he cut or holds only himself up, or is he surely listed, all the same,
      # then no model has him so, and the answer is the only one. Else there are two, and the place is open.
      asksMissing = x: any (n: !(given ? ${n})) (attrNames x.pattern.formals);
      openGivers = s: lib.unique (map (v: v.policy) (filter (v: v.ctor == "member" && any (n: !(given ? ${n}) && any (x: x.pattern.formals ? ${n}) (attrValues s.regs)) (attrNames v.payload)) (undecidedIn s)));
      # who is listed without leaning on himself: in the place's own lists or brought by such a one, and every name he needs given by one
      supported = s: lib.converge (sure: sure // setOf (filter (id: any (p: any (w: w == null || sure ? ${w}) p.ways) s.may.${id}.spots
        && all (n: s.regs.${id}.pattern.formals.${n} || given ? ${n} || any (v: v.ctor == "member" && v.payload ? ${n} && sure ? ${v.policy} && s.flags v.head != "F") (firingsOf s)) (attrNames s.regs.${id}.pattern.formals)) (filter (id: s.regs ? ${id}) (attrNames s.may)))) { };
      decided = s: let
          more = mode: start ({ careful = true; assumed = null; left = [ ]; open = null; read = null; from = s.from + length s.asks; inherit (s) pairs; } // mode);
          stands = s: id: any (v: v.policy == id && s.flags v.head == "T") (firingsOf s);
          suspects = if s.assumed != null then s.left else map (id: { inherit id; here = !(stands s id); }) (openGivers s.open); read = if s.assumed != null then s.read else s;
        in
        if s.careful && s.assumed == null then (if undecidedIn s == [ ] && (s.wide or null == null || head (cutsNow s) == lib.last (cutsNow s)) then s // { wide = null; } else more { careful = false; open = s; })
        else if s.assumed == null && undecidedIn s != [ ] then s
        else if s.assumed != null && (if s.assumed.here then supported s else removeAttrs s.regs (attrNames s.sure)) ? ${s.assumed.id} then s.open // { inherit (s) asks from pairs; }
        else if suspects == [ ] then read // { inherit (s) asks from pairs; } else more { assumed = head suspects; left = builtins.tail suspects; inherit (s) open; inherit read; };
      first = start { careful = true; assumed = null; left = [ ]; open = null; read = null; from = 0; pairs = 0; };
      start = mode: let laid = listed // { layout = layout s listed; }; s = { regs = { }; listings = { }; lows = { }; highs = { }; r = null; flags = undecided; asks = [ ]; handed = { }; heard = false; sure = { }; may = { }; closing = null; parts = { }; waitsSure = _: true; waitsMay = _: true; } // mode; in
        if listed != null && inert above && f.doubt == [ ] && !(any (x: excludes (listed.itemAt x.key)) laid.layout.nodes) && !(f.written or [ ] != [ ] && any (x: x.deep or false) late) then let ls = listingsIn s laid; in hand ((if plain && above == [ ] then (x: x) else unread) (s // { listings = ls; lows = ls; highs = ls; sure = ls; may = ls; })) else guess s;
      undecidedIn = s: filter (v: s.flags v.head == "U") (firingsOf s);
      # who says an exclude may be settled, and where he is listed not yet
      cutsNow = s: map (want: let now = byPlace (excluding s surely want); in now // { calls = lib.concatMap (place: map (m: [ place m.id ]) (filter (m: nodeless m.ref) now.calls.${place})) (attrNames now.calls); }) [ perhaps surely ];
      pair = s: let
          two = f.doubt != [ ] || undecidedIn s != [ ] || s.guesses == 0 && cutsOf s != [ ] && head (cutsNow s) != lib.last (cutsNow s);
          s' = ask s ([ (question s surely (if two then perhaps else surely)) ] ++ lib.optional two (question s perhaps surely));
          low = answer s' 0; high = if two then answer s' 1 else low; lows = listingsIn s low; highs = if two then listingsIn s high else lows;
          next = s' // { doubted = false; inherit lows highs; rooted = atRoot s; sure = lows; may = highs; listings = s.listings // highs // lows; graph = low; wide = if two then high else null; pairs = s.pairs + 1; waitsSure = stays 0; waitsMay = stays 1; flags = modelOf next; };
          # What stands above in an aspect that is excluded here does not wait for this place: the place above is asked once more, with that cut.
          here = want: let now = byPlace (excluding s surely want); in { cuts = now.cuts."" or [ ] ++ f.written or [ ]; calls = now.calls."" or [ ]; }; asks = f.upper or null != null && any (x: x.deep or false) late && here perhaps != { cuts = [ ]; calls = [ ]; };
          upperQ = lib.optionals asks (map (want: f.upper // mapAttrs (n: more: f.upper.${n} // lib.optionalAttrs (more != [ ]) { "" = f.upper.${n}."" or [ ] ++ more; }) (here want)) [ perhaps surely ]);
          left = i: listingsIn { parts = { }; } (seen { parts = { }; } (builtins.elemAt upperQ i) ((f.ask.kid 0).answer (1 + 2 * s.pairs + i)) // { brought = { }; }); stays = i: if !asks then (_: true) else let l = left i; in x: !(x.deep or false) || l ? ${x.id};
          # nobody may rest on what he himself brought: all are in the place's own lists, or none takes a name that another gives
          listedRegs = filter (x: !(isCutAway x.id)) (attrValues s.regs);
          founded = !(any asksMissing listedRegs)
            || all (x: any (p: elem null p.ways) lows.${x.id}.spots or [ ]) listedRegs && !(any (v: aboveIds ? ${v.policy} && own v) (firingsOf s));
          as = is: all (v: next.flags v.head == s.flags v.head || is v.policy && next.flags v.head == "F") (firingsOf s); agrees = as (_: false);
          # Who is cut under every exclude there can be, by those who stand under them all, is gone, and the reading holds nothing that he brought.
          # Not one who gives a name, or brings what may hold one who does: another may stand, and cut him, for want of it.
          givers = setOf (map (v: v.policy) (filter (v: v.ctor == "member") (firingsOf s) ++ filter (d: own d && !(isClosed d.payload.includes)) (saidBy s)));
          isCutAway = id: s.guesses > 0 && !(highs ? ${id} || aboveIds ? ${id} || givers ? ${id}); still = cutsOf s == [ ] && !(any (c: c.policy) above) || cutsNow next == cutsNow s;
          # whether the cuts took nobody away unheard: none that the tree lists, and none that may be in what was brought or given
          allHeard = !s.careful || !(any asksMissing (attrValues s.regs)) || all (id: s.handed ? ${id} || highs ? ${id}) (attrNames s.listings)
            && (inert (cutsOf s) || bringsClosed s && (listed != null || isClosed f.includes));
        in s' // { kind = "pair"; inherit upperQ; next = if as isCutAway && still && (s.guesses == 0 || founded && allHeard) then (if s.heard || undecidedIn next == [ ] || fresh (waits next true highs) != [ ] then hand next else pair (next // { heard = true; })) else if s.guesses == 0 then pair next else if s.guesses > 1 && agrees then pair (next // { guesses = 1; })
          else pair (s // { inherit (s') asks from; inherit (next) pairs; flags = undecided; guesses = 0; doubted = true; }); };
      # whoever is listed and has not fired
      # A policy that fired above and is only brought here by another is not fired again. A function in an aspect's list is content: it is applied
      # wherever the aspect is, like all that stands beside it.
      again = s: id: f.before or { } ? ${id} && !(s.listings.${id}.x.content or false) && !(aboveIds ? ${id}) && !(any (p: elem null p.ways) s.listings.${id}.spots);
      fresh = filter (x: !x.pattern.whole);
      # What is listed above, and what that brings, is that place's: it is applied here with what the place was opened with, and not for a name that is
      # given here alone.
      takable = x: all (n: x.pattern.formals.${n} || given ? ${n}) (attrNames x.pattern.formals);
      isOwn = s: id: aboveIds == { } || (let led = by: map (key: { inherit key; }) (filter (id: any (p: elem by p.ways) s.listings.${id}.spots) (attrNames s.listings)); in any (x: x.key == id) (builtins.genericClosure { startSet = led null; operator = x: led x.key; }));
      waits = s: open: want: filter (x: !(s.handed ? ${x.id}) && !x.pattern.less && !(again s x.id) && (takable x || isOwn s x.id)) (map (id: s.listings.${id}.x) (attrNames (removeAttrs want (attrNames aboveIds))) ++ map (x: if want ? ${x.id} then s.listings.${x.id}.x // { inherit (x) sure; } else x) (filter (x: (x.sure || open) && s.waitsMay x) late));
      hand = s: let
          nearest = xs: let d = x: s.listings.${x.id}.depth or 0; low = lib.foldl' lib.min 9999 (map d xs); in filter (x: d x == low) xs;
          sure = fresh (waits s false s.sure); open = fresh (waits s true s.may); wholes = filter (x: x.pattern.whole && all (n: x.pattern.formals.${n} || given ? ${n} || end.names ? ${n}) (attrNames x.pattern.formals)) (waits s false s.sure);
          go = xs: more: let r = fire s.r (map (apply (more.names or given) (more.sources or (removeAttrs f.sources [ "self" ]))) xs); in
            settled (s // { inherit r; was = s.r; regs = s.regs // lib.listToAttrs (map (x: lib.nameValuePair x.id (let x' = x // { lacks = filter (n: !(given ? ${n})) (attrNames x.pattern.formals); }; in x' // { would = wouldSay x'; })) xs); handed = s.handed // setOf (map (x: x.id) xs); heard = false; } // removeAttrs more [ "names" "sources" ]);
          end = endOf s;
        in if sure != [ ] then go (nearest sure) { } else if open != [ ] then go (nearest open) { }
          else if wholes != [ ] then let closed = if s.closing != null then s.closing else s // { inherit end; }; in go wholes { closing = closed; names = given // closed.end.names; sources = removeAttrs f.sources [ "self" ] // closed.end.ids; }
          else decided (s // { kind = "done"; inherit end; });
      # after a firing
      settled = s0: let
          s = removeAttrs s0 [ "told" ] // { listings = s0.told or s0.listings; parts = s0.parts // mapAttrs (id: vs: let had = s0.parts.${id} or [ ]; in had ++ filter (h: !(elem h had)) (map (v: v.head) (builtins.sort (a: b: a.index < b.index) vs))) (groupBy (v: v.policy) (filter own (saidBy s0))); };
        # where nobody excludes anything every listing stands, so the others that wait need no question
          # where nothing excluded and nothing brought can hold a policy, the tree's own list says who stands
          told = listed != null && inert (above ++ cutsOf s) && f.doubt == [ ] && late == [ ] && bringsClosed s;
        in if told && fresh (waits s false s.sure) != [ ] || cutsOf s == [ ] && f.doubt == [ ] && above == [ ] && (listed != null || s ? graph) && fresh (waits s false s.sure) != [ ] then hand s else if told then hand (unread s) else if any own (saidBy s) || cutsOf s != [ ] || !(plain || s ? graph) then guess s
        else hand (s // { flags = modelOf s; });
      # whether one is listed, by the last pair: surely, perhaps or not
      listedIn = s: x: if s.assumed != null && s.assumed.id == x.id then (if s.assumed.here then "T" else "F") else let open = s.may ? ${x.id} || aboveIds ? ${x.id} && s.waitsMay x; in if s.sure ? ${x.id} || open && aboveIds ? ${x.id} && x.sure && s.waitsSure x then "T" else if open then "U" else "F";
      modelOf =
        s:
        if s.r == null then
          undecided
        else
          let
            fact = head: when: { inherit head when; relata = [ ]; };
            struck = let named = namedIn (filter (x: aboveIds ? ${x.id} || any (p: p.node == null) s.listings.${x.id}.spots or [ ]) (attrValues s.regs)); in concatMap (c: map (x: fact "struck:${x.id}" (has c.head)) (named c)) (filter (c: c.policy && forAll s c) (sayers s));
            gone = map (x: { head = "struck:${x.id}"; relata = [ ]; }) (filter (x: !(aboveIds ? ${x.id}) && any (p: p.node == null) s.listings.${x.id}.spots or [ ] && any (c: c.policy && names c x) above) (attrValues s.regs));
            # the same policy of an aspect, as another evaluation holds it: the one listed here hides the one from above
            hides = concatMap (x: let at = address x.origin; in concatMap (y: lib.optional (at != null && y.id != x.id && address y.origin == at) (fact "struck:${x.id}" (terms.all [ (has "listed:${y.id}") (not (has "struck:${y.id}")) ]))) (filter (y: !(aboveIds ? ${y.id})) (attrValues s.regs))) (filter (x: aboveIds ? ${x.id}) (attrValues s.regs));
            facts = concatMap (x: let l = listedIn s x; in lib.optional (l != "F") ({ head = "listed:${x.id}"; relata = [ ]; } // lib.optionalAttrs (l == "U") { when = has "open"; })) (attrValues s.regs);
            # A name is not known to be there or absent while one who was not heard may be listed: who asks for it stays open, and whom he would take away;
            # all do where nobody can say whom.
            # A name is there for sure where one who gives it stands in the place's own lists, and nobody unheard could take him away: an exclude acts by
            # position, so he who stands inside an aspect reaches only what stands there. One may stand in several places: all that may be count for who is unheard.
            stoodAt = reading: id: let l = reading.${id} or s.listings.${id} or null; in l == null || any (p: elem "" p.places) l.spots;
            reached = s.doubted or false || any (x: stoodAt s.highs x.id) (fresh (waits s true s.may));
            notGiven = notGivenOf (_: true);
            notGivenOf = of: x: map (n: fact "struck:${x.id}" (terms.all ([ (has "open") ] ++ map (v: not (has v.head)) (filter (v: !reached && v.ctor == "member" && v.policy != x.id && v.payload ? ${n} && stoodAt s.lows v.policy) (firingsOf s)))))
              (filter (n: !(given ? ${n}) && of x.pattern.formals.${n}) (attrNames x.pattern.formals));
            unheard = if !(someUnheard s) then [ ] else map (c: fact c.head (has "open")) (wouldCut s) ++ (if s.careful && !(any (x: x.would.takes == null) (askers s)) then concatMap notGiven (attrValues s.regs) else map (x: fact "struck:${x.id}" (has "open"))
              (if s.careful then attrValues s.regs else filter (x: any (n: x.pattern.formals.${n} && !(given ? ${n})) (attrNames x.pattern.formals)) (attrValues s.regs)));
            # Who says an exclude without the name stands as surely as he is listed and nobody takes him away. What he himself may do with the name is no doubt of it.
            saying = let says = lib.unique (map (c: c.policy) (standsSaying s)); byOther = id: any (x: x.id != id && x.would.takes == null) (askers s); in concatMap (id:
              map (needed: fact "says:${id}" (terms.all ([ (has "listed:${id}") (not (has "gone:${id}")) ] ++ needed))) (lib.foldl' (ways: n: concatMap (way: map (v: way ++ [ (has v.head) ]) (giversOf s id n)) ways) [ [ ] ]
                (filter (n: !s.regs.${id}.pattern.formals.${n}) s.regs.${id}.lacks))
              # the names he needs are given for sure, or not, as for who waits for them
              ++ map (x: x // { head = "gone:${id}"; }) (filter (x: x.head == "struck:${id}") (struck ++ gone ++ hides) 
                ++ (if !(someUnheard s) then [ ] else if s.careful && !(byOther id) then notGivenOf (mayLack: !mayLack) s.regs.${id} else lib.optional (s.careful || any (n: !s.regs.${id}.pattern.formals.${n}) s.regs.${id}.lacks) (fact "" (has "open"))))) says;
            m = P.model { program = P.program [ ] (facts ++ struck ++ gone ++ hides ++ unheard ++ saying ++ s.r.declarations); prior = null; complete = true; interpretation = [ { atom = "open"; verdict = "undefined"; } ]; };
            answers = mapAttrs (_: v: let a = m.resolve v.head; in if a.flag == "U" then "U" else if a.included then "T" else "F") (lib.listToAttrs (map (v: lib.nameValuePair v.head v) (firingsOf s ++ standsSaying s)));
          in
          h: answers.${h} or "F";

      # ── an end: the names, each with its value or why it has none ──
      endOf = s: let
          supplied = mapAttrs (_: map (e: e // { flag = let fs = map (g: s.flags g.head) e.givers; in if elem "T" fs then "T" else if elem "U" fs then "U" else "F"; })) (if s.r == null then { } else s.r.supplied.here or { });
          there = lib.filterAttrs (_: es: any (e: e.flag != "F") es) supplied; givers = es: map (g: nameOf' s s.r.firings.${g.firing}.policy) (concatMap (e: e.givers) es);
        in {
          undecided = attrNames (lib.filterAttrs (_: es: !(any (e: e.flag == "T") es) || any (e: e.flag == "U") es) there);
          names = mapAttrs (n: es: let sure = filter (e: e.flag == "T") es; in
            if sure == [ ] || any (e: e.flag == "U") es then throw "den: whether `${n}` is bound at ${f.label} depends on itself, through ${quoted (givers (filter (e: e.flag != "F") es))}"
            else if length sure > 1 then throw "den: `${n}` is bound more than once at ${f.label}, by ${quoted (givers sure)}; only equal values count as one. Bind it once, or under two names"
            else (head sure).value) there;
          ids = mapAttrs (_: es: (head (filter (e: e.flag != "F") es)).id) there;
          givenBy = mapAttrs (_: es: lib.sort lib.lessThan (map (e: "${e.id}:${e.flag}") (filter (e: e.flag != "F") es))) there;
        };
      nameOf' = s: id: s.regs.${id}.name or id;

      walked = drive { bottom = first; advance = s: s.next; settledBy = _: s: s.kind == "done"; };
      finished = if first.kind == "done" then first else if walked.settled then walked.value else throw "den: what stands at ${f.label} did not settle; ${quoted (map (v: nameOf' walked.value v.policy) (undecidedIn walked.value))} are still open";
      # one that was handed the closed place and changed it was handed another one: refused, and the place is what it was without them
      moved = finished.closing != null && finished.end.givenBy != finished.closing.end.givenBy;
      last = if moved then finished.closing // { kind = "done"; } else finished;
      takers = if moved then filter (x: x.pattern.whole) (attrValues finished.regs) else [ ];
      bound = x: concatMap (v: lib.optionals (v.ctor == "member" && v.policy == x.id) (attrNames v.payload)) (firingsOf finished);
      whole = x: if x.pattern.whole && bound x != [ ] then "den: policy `${x.name}` takes its whole context at ${f.label} and binds `${concatStringsSep "`, `" (bound x)}` there, so the context it was given was not the closed one; name what it reads in its header, or write `{ ... }:` if it reads nothing"
        else "den: policy `${x.name}` takes its whole context at ${f.label} and changes who gives a name there, itself or through late dispatch, so the context it was given was not the closed one; name what it reads in its header, or write `{ ... }:` if it reads nothing";
      poisoned = lib.foldl' (acc: x: acc // lib.genAttrs (bound x) (_: throw (whole x))) { } takers;
      end = last.end // { names = last.end.names // poisoned; };
      ring = "den: self-dependent policy cut at ${f.label} through ${concatStringsSep ", " (lib.unique (map (v: nameOf' last v.policy) (undecidedIn last)))}";
      missing = x: filter (n: !x.pattern.formals.${n} && !(given ? ${n} || end.names ? ${n})) (attrNames x.pattern.formals);
      listing = listedIn last;
      known = lib.listToAttrs (map (x: lib.nameValuePair x.id x) (late ++ map (l: l.x // {
        # An unnamed one, written in what a function gave for one entity, asks for that one alone. A declared one is the place's, whoever lists it.
        only = if l.x.origin != null then { } else lib.mergeAttrsList (map (p: p.givenTo) l.spots); }) (attrValues last.listings)));
      here = lib.filterAttrs (_: x: listing x != "F") known;
      sureCuts = want: filter (c: elem (last.flags c.head) want && forAll last c) (sayers last);
      struckHere = want: x: any (c: c.policy && names c x) (above ++ sureCuts want);
      under = g: key: oid: let item = g.itemAt key; in concatMap (k: (g.itemAt k).successors) (filter (k: idAt (g.itemAt k) == oid) item.successors);
      standing = builtins.sort (a: b: last.listings.${a.id}.rank or (-1) < last.listings.${b.id}.rank or (-1)) (filter (x: fired ? ${x.id}) (attrValues last.regs));
      ours = x: filter own fired.${x.id};
      isTorn = x: any (y: y.id == x.id) torn;
      # where a listing of a policy holds what its effect `d` brings
      partOf = id: d: p: "${p.stand}/includes/${toString (1 + indexOf d.head last.parts.${id})}";
      # What was listed in an earlier reading and has no node in the last one: what it brings is not read there. Said by name, for it would be lost
      # A place that no reading was made for lists policies and nothing else, and nothing is excluded there by anybody: whatever is excluded, or brought to the
      # place itself, makes a reading. What is included for somebody else from there is read aside (`asideRead`), so there is nothing to miss.
      unheld = x: last ? graph && (if last.rooted x.id then last.graph.itemAt (last.graph.rootOf "above") == null else any (p: last.graph.itemAt p.key == null) (last.listings.${x.id}.spots or [ ]));
      foundOf = x: d: if unheld x then throw "den: what policy `${x.name}` brings at ${f.label} cannot be read there: a policy brings itself again, or the aspect that lists it. That is not supported yet; let it bring the content alone"
        else if !(own d) || isTorn x then { graph = asideRead; roots = asideRoots "${x.id}/${toString d.index}"; } else {
        inherit (last) graph; name = x.id; stands = map (p: p.stand) (last.listings.${x.id}.spots or [ ]); roots = if last.rooted x.id then rootsIn last.graph "above" (indexOf d.head (concatMap (id: last.parts.${id} or [ ]) (attrNames aboveIds))) else concatMap (p: under last.graph p.key (partOf x.id d p)) last.listings.${x.id}.spots; };
      # the roots of what the place's own node `part` holds as its i-th
      rootsIn = g: part: i: let root = g.rootOf part; in under g root "${(g.itemAt root).eid}/includes/${toString i}";
      # what is included for somebody else, or offered to one: read with what stands here, and no part of it
      away = concatMap (x: map (d: { key = "${x.id}/${toString d.index}"; inherit (d.payload) includes; }) (filter (d: d.payload ? includes && (!(own d) || isTorn x)) fired.${x.id})) standing ++ f.offered (concatMap (x: map (foundOf x) (ours x)) (filter (x: !(isTorn x)) standing));
      # what is excluded inside the place, and not for all of it: whether it is out of reach below a policy that stands there is asked of the walk
      inside = filter (c: elem (last.flags c.head) surely && !(forAll last c)) (sayers last);
      asideAsked = question last surely surely // { late = content (attrNames aboveIds) (map (a: { inherit (a) includes; }) away) (lib.unique (concatMap (lastIds) inside)) (partsOf (atRoot last) (effectsOf last surely) last); aside = true; };
      asideRead = seen last asideAsked ((f.ask.kid 0).answer 0);
      asideRoots = key: rootsIn asideRead "aside" (indexOf key (map (a: a.key) away));
      refusals = dropped ++ map whole takers ++ map (x: "den: policy `${x.name}` at ${f.label} has a published header that names fewer arguments than the function takes (${concatStringsSep ", " (attrNames x.pattern.formals)}); what it does not name it would not be given. Name them all") (filter (x: x.pattern.less && missing x == [ ]) (attrValues here));
      # No exclude is dropped without a word: what the last reading could not look for is refused or told (core/call-cut.nix `unfound`), and a channel
      # is refused where a policy says it, or what one brings, since an entity opens and closes it as a whole (core/kernel.nix `enabled`).
      dropped = let lost = by: ref: if isChannel ref then lib.optional (by != null && namedIn (attrValues known) (cutOf ref) == [ ]) "den: an exclude at ${f.label} names the channel `${ref.name}`, which is no policy listed there; a kind opens and closes it: write `den.schema.host.excludes` or `den.schema.user.excludes`"
          else lib.optionals (!(ref.__isPolicy or false) && who.named ref == null) (unfound f.label ref); in
        lib.unique (concatMap (c: lost null c.ref) above ++ concatMap (c: lost c.policyOf c.ref) (filter (c: elem (last.flags c.head) surely) (sayers last)) ++ concatMap (x: concatMap (lost x.by) (saidIn (last.graph.itemAt x.key))) (if last ? told then [ ] else last.graph.says or [ ]));
      # whoever took a name that has two values says so, and nothing else
      two = x: filter (n: length (filter (lib.hasSuffix ":T") (last.end.givenBy.${n} or [ ])) > 1) (attrNames x.pattern.formals);
      torn = filter (x: said ? ${x.id} && two x != [ ]) (attrValues last.regs);
      said = effectsOf last surely;
      # Who never reads the name is served: applied once more, with the refusal in its place.
      fired = said // lib.listToAttrs (map (x: lib.nameValuePair x.id (let
          again = bridge null [ (apply (given // last.end.names) (removeAttrs f.sources [ "self" ] // mapAttrs (n: id: f.sourceOf "${n}/${id}") last.end.ids) x) ];
        in map (d: if d.payload ? refusal then d // { payload = d.payload // { refusal = last.end.names.${head (two x)}; }; } else d) (normal (builtins.sort (a: b: a.index < b.index) (attrValues again.firings))))) torn);
      # what may stand here and may not, though who says so surely fires: an exclude whose own place hangs on another
      halfThere = let ids = g: setOf (map (x: toString (idAt (g.itemAt x.key))) (itemsOf g)); in (last.wide or null) != null && removeAttrs (ids last.wide) (attrNames (ids last.graph)) != { };
      isOpen = halfThere || any (v: v.ctor != "member") (undecidedIn last);
    in
    rec {
      regs = mapAttrs (id: x: x // { spots = last.listings.${id}.spots or [ ]; }) known;
      # what stands, in the order it is listed: { x; spots; effects; }, and with each effect where in a reading that is what it includes
      effects = map (x: { inherit x; inherit (last.listings.${x.id} or { spots = [ ]; }) spots; effects = map (d: if d.payload ? includes then d // { found = foundOf x d; } else d) fired.${x.id}; }) standing;
      # the reading everything here is delivered from, or null where nothing had to be asked
      graph = last.graph or null;
      isRead = last ? graph;
      context = withSelf (given // end.names);
      sources = removeAttrs f.sources [ "self" ] // mapAttrs (n: _: f.sourceOf "${n}/${end.ids.${n} or ""}") end.names // { self = f.key; };
      # the names given here
      gives = end.names;
      # A function waits below for an entity alone, as it is applied for each in Den; a policy for any name.
      pending = map (x: x // { needs = missing x; open = listing x == "U" || struckHere [ "U" ] x; deep = aboveIds ? ${x.id} && x.deep or false || any (p: p.places != [ "" ]) (last.listings.${x.id}.spots or [ ]); }) (filter (x: missing x != [ ] && !(struckHere surely x) && (!(x.content or false) || any f.isKind (missing x))) (attrValues here));
      # the functions that take a name nobody gives here, each with those names
      unmet = map (x: x // { needs = missing x; }) (filter (x: x.content or false && missing x != [ ] && !(any f.isKind (missing x))) (attrValues here));
      # what fired here or above: brought again below, it is not fired again
      before = f.before or { } // setOf (map (x: x.id) (filter (x: listing x == "T" && missing x == [ ]) (attrValues last.regs)));
      # what the place itself excludes, for all that stands below it, and what it may
      doubtful = f.doubt ++ map (c: c.ref) (sureCuts [ "U" ] ++ lib.optionals ((last.wide or null) != null) inside);
      # the question this place ends with, for one below that excludes what stands here
      asks = question last surely surely // { of = f.ofScope or null; };
      decided = if refusals != [ ] then throw (head refusals) else if isOpen then throw ring else true;
      open = let failed = filter (d: d.payload ? refusal) (concatMap (x: fired.${x.id}) standing); in if failed != [ ] then (head failed).payload.refusal else decided;
      refused = refusals ++ lib.optional isOpen ring;
      # The place as it was closed stands again where one that takes its whole context changed it, and it asks for itself.
      asked = { question = n: let s = stateWhere (s: n < s.from + length s.asks); at = s: if s == null || n < s.from then null else builtins.elemAt s.asks (n - s.from); in
          if s != null && n < s.from && s.closing or null != null && n < s.closing.from + length s.closing.asks then at s.closing else at s;
        kids = _: { question = n: if n > 0 then (let s = stateWhere (s: s.kind == "pair" && s.pairs == (n - 1) / 2); in if s == null || s.upperQ == [ ] then null else builtins.elemAt s.upperQ (lib.mod (n - 1) 2)) else if away == [ ] && inside == [ ] then null else asideAsked; kids = _: null; }; };
      stateWhere = is: let go = s: if is s then s else if s.kind == "done" then null else go s.next; in go first;
      # the excludes in force at every one of the policies `ids`, for a scope they open
      excludedBelow = ids: excluded ++ map (c: c.ref) (filter (c: let nodes = lastIds c; in nodes != [ ] && all (id: aboveIds ? ${id} == false && all (p: !(any (k: elem (asideRead.aspectOf (asideRead.itemAt k)) nodes) (below p.stand))) last.listings.${id}.spots) ids
        || nodeless c.ref && (!c.policy || nodes == [ ]) && all (id: aboveIds ? ${id} == false && all (p: let on = last.graph.items.${p.key}.cuts or [ ]; in on != [ ] && all (any (m: m.id == c.id)) on) last.listings.${id}.spots) ids) inside);
      # what is excluded for one entity below alone, surely or perhaps
      aimed = filter (c: c.only != { } && c.flag != "F") (map (c: { inherit (c) ref; only = aimOf last c.policy; flag = last.flags c.head; }) (cutsSaid last));
      excluded = f.cut ++ f.own or [ ] ++ map (c: c.ref) (sureCuts surely);
      below = stand: let
          keys = map (x: x.key) (itemsOf asideRead);
          parts = filter (k: lib.hasPrefix "${stand}/includes/" (toString (idAt (asideRead.itemAt k)))) keys; n = part: lib.toInt (head (builtins.match ".*/includes/([0-9]+)" (idAt (asideRead.itemAt part))));
          last' = lib.foldl' (acc: k: if acc == null || n k > n acc then k else acc) null parts;
        in if last' == null then [ ] else (asideRead.itemAt last').successors;
      aside = key: { graph = asideRead; roots = asideRoots key; };
      # what the place was given to hold beside its policies, one by one
      held = i: { inherit (last) graph; roots = rootsIn last.graph "here" i; };
      # all that
      lists = let g = last.graph; root = g.rootOf "here"; in { graph = g; roots = if root == null then [ ] else (g.itemAt root).successors; };
    };
}
