# § 6.1 of the page: a rule WITHOUT A NAME, written inside the result of a function. Neutral words, Gen at the pins.
# The loader's wrapper of a registered function (what the core has today, `lowerRegistrations`) writes each such rule as `{ late, ... }: late.stand
# <key> <rule>`; the key is the registration it stands in, the identities of what that was given, and its position. The scope's `late` says what the
# rule brings, and hands the rule itself out beside it (`held`), so the reader finds it where the WALK finds it and nowhere else.
{ only ? null, raw ? false, whole ? true }:
let
  b = builtins; g = (b.getFlake (toString ../../..)).inputs.gen.lib.roster;
  D = g.aspects; M = g.merge; id = k: "x:${b.hashString "sha256" k}"; imap = g.prelude.imap0; uniq = g.prelude.unique;
  m = n: { made.marks = [ n ]; }; bring = x: { brings = x; }; strike = n: { strikes = n; }; rule = fn: { __rule = true; fn = [ fn ]; }; element = D.mkIncludeElement cnf0 "rule"; told = n: b.trace "APPLIED ${n}";
  isRule = x: b.isAttrs x && x.__rule or false;
  kinds = [ "desk" "hand" "late" ];
  cnf0 = { nodeKinds = kinds; moduleArgs = { config = true; lib = true; options = true; }; elementSemantics.rule = { }; keySemantics = { made.category = "class"; without.category = "cut"; held.category = "channel"; }; aspectModules = [ (g.rules.lambdasMount "lambdas") ]; };
  idsOf = b.mapAttrs (n: v: if b.isAttrs v then v.id or n else v);
  stand = key: r: { late, ... }: late.stand key r;
  # what a function gave: each rule in its list, unnamed parts included, is one that stands there
  given = key: v: if b.isAttrs v && v ? includes then v // { includes = imap (i: x: if isRule x then stand (b.toJSON (key ++ [ i ])) x else given (key ++ [ i ]) x) v.includes; } else v;
  lower = b.mapAttrs (site: b.mapAttrs (reg: r: if !(r ? fn) then r else r // { fn = written [ site reg ] r.fn; }));
  written = key: fn: { __functionArgs = b.functionArgs fn; __functor = _: a: given (key ++ [ (idsOf (removeAttrs a [ "late" ])) ]) (fn a); };
  # a function inside a function's result comes to the door as `captured`: the same is done to what it gives, its header stays
  inside = door: c: door (if (c.captured or null) == null then c else c // { captured = written [ c.id ] c.captured; });
  desks = { d = [ "ann" "bob" ]; e = [ "cat" ]; };
  run = { blind ? false, tree, members ? { d = [ "top" ]; e = [ "top" ]; }, ... }: let
      loaded = (M.evalModuleTree { } [ ((D.mkAspectSchema cnf0).mkAspectModule { }) { options.lambdas = g.rules.lambdas; }
        (g.rules.defunctionalize { cnf = cnf0; declared = kinds; key = "k"; lambdasPath = [ "lambdas" ]; aspectPaths = [ [ "aspects" ] ]; } { aspects = tree; }) ]).config;
      cnf = cnf0 // { ref = inside (g.rules.mkApply { cnf = cnf0; declared = kinds; nodeKinds = null; lambdas = lower loaded.lambdas; }); };
      facts = D.graphFacts cnf loaded.aspects; node = a: facts.nodeIdOf.${a};
      reading = late: cuts: let
          instances = D.instancesFor cnf loaded.aspects {
            suppliers = b.listToAttrs (b.concatMap (h: [ { name = id h; value.desk = { name = h; id = h; }; } { name = id "late/${h}"; value.late.stand = late h; } ] ++ map (u: { name = id u; value.hand = { name = u; } // (if blind then { } else { id = u; }); }) desks.${h}) (b.attrNames desks));
            containment = b.mapAttrs (h: _: { parent = null; key = "desk"; identity = id h; marked = false; bindings = { }; }) desks // b.listToAttrs (b.concatMap (h: map (u: { name = u; value = { parent = h; key = "hand"; identity = id u; marked = false; bindings = { }; }; }) desks.${h}) (b.attrNames desks));
            inherit cuts; } (b.mapAttrs (h: _: { members = map node members.${h}; sources = { desk = id h; late = id "late/${h}"; }; }) desks);
        in g.delivery.project { selectNodes = v: v.desks; handledElements.rule = true; inherit instances; } cnf (loaded // { desks = b.mapAttrs (h: _: { aspects = members.${h}; }) desks; });
      # the rules a scope holds, each with the places it is listed at, read off the walk alone
      found = p: h: let gr = p.membershipGraph.${h}; ks = b.attrNames gr.items;
          placeOf = k: let x = gr.items.${k}; in if b.isString x.oid && b.match ".*/includes/[0-9]+" x.oid != null then x.oid else x.eid.id or x.eid;
        in b.groupBy (x: x.key) (b.concatMap (k: map (r: r // { at = map placeOf (b.filter (q: b.elem k gr.items.${q}.successors) ks) ++ (if b.elem k gr.roots then [ "" ] else [ ]); }) (let e = gr.items.${k}.entry; in if (e.held or null) == null then [ ] else [ { of = gr.items.${k}.eid; key = e.held; fn = b.head (b.head (b.filter (x: x.__includeElement or false) e.includes)).payload.fn; } ])) ks);
      bare = key: r: { held = key; includes = [ (element r) ]; };
      first = reading (_: bare) (b.mapAttrs (_: _: { }) desks);
      effects = h: b.mapAttrs (key: xs: if b.length (uniq (map (x: x.of) xs)) > 1 then throw "two rules without a name stand in one place of `${h}`: ${key}" else { at = uniq (b.concatMap (x: x.at) xs); out = (b.head xs).fn { desk = { name = h; id = h; }; }; }) (found first h);
      brought = h: b.mapAttrs (_: x: b.concatMap (e: e.brings or [ ]) x.out) (effects h);
      cutsAt = h: b.mapAttrs (_: map (x: node x.t)) (b.groupBy (x: x.at) (b.concatMap (x: b.concatMap (e: if e ? strikes then map (at: { inherit at; t = e.strikes; }) x.at else [ ]) x.out) (b.attrValues (effects h))));
      last = reading (h: key: r: bare key r // { includes = [ (element r) ] ++ (brought h).${key} or [ ]; }) (b.mapAttrs (h: _: cutsAt h) desks);
      marks = x: if b.isList x then b.concatMap marks x else if !(b.isAttrs x) then [ ] else (x.marks or [ ]) ++ marks (x.imports or [ ]);
      sorted = xs: b.concatStringsSep " " (b.sort b.lessThan xs); try = x: let t = b.tryEval (b.deepSeq x x); in if raw then x else if t.success then t.value else "REFUSED";
      built = h: if whole then try (sorted (b.concatMap marks last.nodes.${h}.classes.made)) else asked h; asked = h: try (sorted (b.concatMap (i: marks (i.entry.made or null)) (b.attrValues last.membershipGraph.${h}.items)));
    in b.mapAttrs (h: _: if built h == asked h then built h else "built ${built h}, asked ${asked h}") desks;
  base = { pin = m "pin"; thread = m "thread"; of-d = m "of-d"; of-e = m "of-e"; of-ann = m "of-ann"; of-bob = m "of-bob"; of-cat = m "of-cat"; };
  helper = n: { desk, ... }: { includes = [ (rule (_: [ (bring [ n ]) ])) ]; };
  programs = {
    below-a-cut = { right = { d = "thread"; e = "thread"; }; tree = base // { top = { without = [ "pin" ]; includes = [ "f" ]; }; f = { desk, ... }: { includes = [ (rule ({ desk, ... }: [ (bring [ "pin" ]) ])) "thread" ]; }; }; };
    without-the-cut = { right = { d = "pin thread"; e = "pin thread"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ (rule ({ desk, ... }: [ (bring [ "pin" ]) ])) "thread" ]; }; }; };
    each-desk-its-own = { right = { d = "of-d"; e = "of-e"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ (rule (_: [ (bring [ "of-${desk.name}" ]) ])) ]; }; }; };
    each-hand-its-own = { right = { d = "of-ann of-bob"; e = "of-cat"; }; tree = base // { top.includes = [ "f" ]; f = { desk, hand, ... }: { includes = [ (rule (_: [ (bring [ "of-${hand.name}" ]) ])) ]; }; }; };
    takes-from-beside = { right = { d = "pin thread"; e = "thread"; }; members = { d = [ "top" "pin" ]; e = [ "top" ]; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ (rule (_: [ (strike "pin") ])) "pin" "thread" ]; }; }; };
    one-hand-takes = { right = { d = "of-bob pin"; e = "of-cat pin"; }; tree = base // { top.includes = [ "f" ]; f = { desk, hand, ... }: { includes = [ (rule (_: if hand.name == "ann" then [ (strike "of-ann") ] else [ ])) "of-${hand.name}" "pin" ]; }; }; };
    in-an-unnamed-part = { right = { d = "pin thread"; e = "pin thread"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ { includes = [ (rule (_: [ (strike "pin") ])) "pin" "thread" ]; } "pin" ]; }; }; };
    two-in-one-list = { right = { d = "of-ann of-bob"; e = "of-ann of-bob"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = map (n: rule (_: [ (bring [ n ]) ])) [ "of-ann" "of-bob" ]; }; }; };
    # one text, two values: told apart by the registration they stand in
    one-helper-twice = { right = { d = "pin thread"; e = "pin thread"; }; tree = base // { top.includes = [ "a" "c" ]; a = helper "pin"; c = helper "thread"; }; };
    # what stands in the list of a plain aspect, and one function under two holders of which one cuts
    function-in-a-plain-list = { right = { d = "of-d"; e = "of-e"; }; tree = base // { top.includes = [ ({ desk, ... }: { includes = [ (rule (_: [ (bring [ "of-${desk.name}" ]) ])) ]; }) ]; }; };
    listed-by-two-one-cuts = { right = { d = "pin thread"; e = "pin thread"; }; tree = base // { top.includes = [ "one" "two" ]; one = { without = [ "pin" ]; includes = [ "f" ]; }; two.includes = [ "f" ]; f = { desk, ... }: { includes = [ (rule (_: [ (bring [ "pin" ]) ])) "thread" ]; }; }; };
    function-in-a-function = { right = { d = "of-ann of-bob"; e = "of-cat"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ ({ hand, ... }: { includes = [ (rule (_: [ (bring [ "of-${hand.name}" ]) ])) ]; }) ]; }; }; };
    three-deep = { right = { d = "of-ann of-bob pin"; e = "of-cat pin"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ ({ hand, ... }: { includes = [ ({ desk, ... }: { includes = [ (rule (_: [ (bring [ "of-${hand.name}" "pin" ]) ])) ]; }) ]; }) ]; }; }; };
    nested-hand-takes = { right = { d = "of-bob pin"; e = "of-cat pin"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ "pin" ({ hand, ... }: { includes = [ (rule (_: if hand.name == "ann" then [ (strike "of-ann") ] else [ ])) "of-${hand.name}" ]; }) ]; }; }; };
    # what tells the two apart is known to nobody: refused, and only where it is so
    not-told-apart = { right = { d = "REFUSED"; e = "of-cat"; }; tree = base // { top.includes = [ "f" ]; f = { desk, hand, ... }: { includes = [ (rule (_: [ (bring [ "of-${hand.name}" ]) ])) ]; }; }; blind = true; };
    behind-a-cut-unread = { right = { d = "thread"; e = "thread"; }; tree = base // { top = { without = [ "f" ]; includes = [ "f" "thread" ]; }; f = { desk, ... }: { includes = [ (rule (_: { }.missing)) ]; }; }; };
    a-peer-breaks = { right = { d = "of-d"; e = "REFUSED"; }; tree = base // { top.includes = [ "f" ]; f = { desk, ... }: { includes = [ (rule (_: if desk.name == "e" then throw "e is broken" else [ (bring [ "of-d" ]) ])) ]; }; }; };
  };
in b.mapAttrs (_: p: let got = run p; in { inherit (p) right; inherit got; ok = got == p.right; }) (if only == null then programs else { ${only} = programs.${only}; })
