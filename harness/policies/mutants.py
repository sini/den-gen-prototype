# mutants.py <core dir> <mutant>: takes one duty away from Gen, or one rule from the place, in a COPY of core/. Every mutant must turn
# cells of witnesses.tsv red; `none` lists them. The text it replaces must stand there exactly once.
import sys
M = {
    # gen-program's model is not asked: whatever fired stands
    'model': ('decide.nix', "let a = m.resolve v.head; in", "let a = { included = true; flag = null; }; in"),
    # gen-program is not told which names are read only where they are supplied
    'supplies': ('decide.nix', 'supplies = [ "context" ];', "supplies = [ ];"),
    # gen-aspects is asked with no cut at any place
    'cuts': ('decide.nix', "cuts = at (c: c.ids); calls", "cuts = { }; calls"),
    # an exclude acts on the whole place, wherever it is said
    'position': ('decide.nix', "places = lib.unique (concatMap (key: placesOf", 'places = if true then [ "" ] else lib.unique (concatMap (key: placesOf'),
    # every question is answered by the first reading
    'walk': ('late.nix', "answer = i: (nth n.answers i)", "answer = i: (nth n.answers 0)"),
    # every scope of a lot is given what the first of them was told
    'lots': ('late.nix', "answer = i: (nth n.answers i).${slot name path};", "answer = i: (nth n.answers i).${slot name (map (j: if j == 0 then 0 else builtins.head (lot (lotOf j))) path)};"),
    # opened scopes stand in the relation of the fleet, which reads what each of them holds
    'apart': ('kernel.nix', "if isEntity p then together else relate (treesOf p) { ${slot} = p; }", "if isEntity p then together else relate containment places"),
    # what is delivered no longer follows the last reading
    'delivery': ('kernel.nix', "readAt = node: if nodes ? ${node} then effects.readAt node else null;", "readAt = _: null;"),
    # nobody tells a policy that takes its whole context
    'whole': ('decide.nix', "whole = p.formals ? self ||", "whole = false; told = p.formals ? self ||"),
    # of several requests for one target Gen is given the first alone
    'support': ('targets.nix', "s.sources)) supports);", "s.sources)) (lib.take 1 supports));"),
    # who asks for a host from below it brings nothing to the host's own build
    'below': ('kernel.nix', "realized = realizedBy askedFrom terminals;", "realized = realizedBy (_: [ ]) terminals;"),
    # an entity that is asked for again is built again
    'again': ('kernel.nix', "value = if s.isOwn then builtAt s.entity else", "value = if false then builtAt s.entity else"),
    # what was merged into a builder or a `pkgs` is not told
    'merged': ('kernel.nix', "if written x == written self then key else null", "key"),
    # parts are not folded by their types: the first stands
    'folded': ('targets.nix', "folded ([ \"flake\" ] ++ path)", "(_: (head own).value) (own ++ map (c: c // { inherit (head own) type; }) inside) #"),
    # Gen's one delivery is not asked: who builds is given what the first place holds
    'delivery-call': ('targets.nix', "in (gen.delivery.realize { } terminals", "in if true then terminal (head every).modules else (gen.delivery.realize { } terminals"),
    # what a policy says more of an entity it hands over is not heard
    'handed': ('kernel.nix', "known f.label (f.handed or [ ]);", "known f.label [ ];"),
    # of two policies that say one field the first is heard
    'disagree': ('handed.nix', "else if builtins.all (x: x.record.${n} == first) (lib.drop 1 by) then first", "else if true then first"),
    # who takes the whole scope is applied at each place
    'whole-scope': ('kernel.nix', "if d.whole then root.place else null", "if d.whole then of.place else null"),
    # an output inside another is put into it
    'inside': ('targets.nix', "above = path: lib.findFirst (p: at ? ${toJSON p}) null", "above = path: lib.findFirst (_: false) null"),
    # what is open above is unknown below
    # an exclude that names a policy, written in what a policy brings, is not read
    'names-policy': ('kernel.nix', "if ref.__isPolicy or false then elements.nodeOf ref else who.declared (who.named ref)", "if ref.__isPolicy or false then null else who.declared (who.named ref)"),
    # a function that gives effects says its exclude inside what it gave
    'hoisted': ('decide.nix', "if el.payload.hoisted or false then", "if false then"),
    # a neighbour's refusal is met by who asks what its lists keep
    'plain': ('cuts.nix', "if plain == null then graph else cutAll plain", "graph"),
    # an exclude spares what is nested in the aspect it names
    'nested': ('kernel.nix', "[ key ] ++ nestedIn.${key} or [ ]", "[ key ]"),
    # what has no node (a call, another flake's aspect, a copy of a policy) is left where it is
    'calls': ('decide.nix', "lib.optional (!(any (m: m.hits (g.itemAt key)) cut))", "lib.optional true"),
    # whatever an item was applied to beside an entity says it is another's
    'whose': ('kernel.nix', "!(kinds ? ${k} && own ? ${k}) || own.${k} == vertex", "k == \"denLate\" || own.${k} or null == vertex"),
    # what a function lists is brought by it, as by a policy
    'nearer': ('decide.nix', "if by == null || el != null && el.payload.hoisted or false then", "if by == null then"),
    # of the ways to a listing the first alone counts
    'ways': ('decide.nix', "ways = map (x: x.by) (filter (x: x ? by) (upFrom x.key));", "ways = [ x.by ];"),
    # nobody is heard before he is cut away for want of a name
    'careful': ('decide.nix', "asksMissing = x: any (n: !(given ? ${n})) (attrNames x.pattern.formals);", "asksMissing = _: false;"),
    # what may be excluded above is not known apart below
    'doubted': ('decide.nix', "cutOf ref // { id = builtins.toJSON [ f.key \"doubt\" i ]; }", "cutOf ref"),
    # what a host's function was given for one of its users is that user's
    'lister': ('kernel.nix', "!(kinds ? ${k} && own ? ${k}) || own.${k} ==", "!(kinds ? ${k}) || own.${k} or null =="),
    # an unnamed policy written for one user asks for every one
    'written-for': ('decide.nix', "only = if l.x.origin != null then { } else", "only = if true then { } else"),
    # who read a place is in the name of what is written there
    'place-only': ('kernel.nix', "(placeOnly args.id)", "args.id"),
    # the host hears a user say again what it was given itself
    'said': ('effects.nix', "said = repeated &&", "said = false &&"),
    # what is read beside an entity is not told whom it contains
    'contained': ('kernel.nix', "relate (treesOf p) { ${slot} = p; }", "relate { } { ${slot} = p; }"),
    # no cut is settled while a name is missing
    'settled': ('decide.nix', "caught = v: let r = builtins.tryEval v; in if r.success then r.value else null;", "caught = v: null;"),
    # whom one who asks for a name would take away is not asked
    'would': ('decide.nix', "wouldCut = s: if !s.careful", "wouldCut = s: if true || !s.careful"),
    # what a function of a user excludes is excluded at the host
    'aimed': ('decide.nix', "cutsOf = s: filter (c: aimOf s c.policy == { }) (cutsSaid s);", "cutsOf = cutsSaid;"),
    # who is unheard is taken to reach no giver, or every one
    'reached': ('decide.nix', "filter (v: !reached && v.ctor", "filter (v: v.ctor"),
    'supplied': ('decide.nix', "filter (v: !reached && v.ctor", "filter (v: false && v.ctor"),
    # the closed place does not ask for itself
    'closed-asks': ('decide.nix', "then at s.closing else at s;", "then at s else at s;"),
    # a copy of a policy does not say what it wraps
    'wraps': ('policy-origin.nix', "++ kin (wrapped v)", ""),
    # a name is enough for a policy
    'name': ('policy-origin.nix', "c.ref == y.value", "c.ref.name == y.value.name"),
    # whatever a policy brings is taken to hold no policy
    'closed': ('decide.nix', "all (d: isClosed d.payload.includes) (filter own (saidBy s))", "true"),
    # whatever is excluded is taken to lead to no policy
    'inert': ('decide.nix', "inert = all (c: isInert c.ref);", "inert = _: true;"),
    # an exclude that finds nothing says nothing
    'dropped': ('decide.nix', "refusals = dropped ++ map", "refusals = map"),
    # a name at the top of the tree is read as the key it also is
    'tree': ('kernel.nix', "if at.tree or false then", "if false then"),
    'open': ('effects.nix', "doubt = row.doubt ++ up.doubtful ++", "doubt = row.doubt ++"),
    # every graph merges what the configuration declares again (harness/fleet/cost.py)
    'tree-again': ('kernel.nix', "declaredTree = if scoped then selected.declaredTree else", "declaredTree ="),
    # every host is asked in a graph of its own (harness/fleet/cost.py)
    'graphs': ('kernel.nix', "whole.builtFor (_: true)", "lib.concatMap (h: (view { inherit kinds attributeValues rooted builtOf declaredTree statedTree; systems = systemsAbove; hosts = standing; frames = createdFrames; inherit settledPlace listBefore; }).builtFor (k: k == h)) (builtins.attrNames standing)"),
    # what all policies of a place said is gathered again for each of them (harness/fleet/cost.py)
    'gathered': ('decide.nix', "(said.${id} or [ ])", "((effectsOf (s // { flags = _: \"T\"; }) surely).${id} or [ ])"),
    # the walk for the scopes is asked whether any policy wants an output: it does not hear all (harness/fleet/programs.nix, further-everywhere)
    'heard': ('kernel.nix', "else whole.builtFor (_: true);", "else let asks = f: builtins.any (d: d.ctor == \"realize\") f.direct || builtins.any asks f.children; in whole.builtFor (h: !(standing ? ${h}) || asks standing.${h});"),
    # whom an exclude takes (harness/fleet/taken.nix): nobody by his declaration
    'undeclared': ('policy-origin.nix', "if c.origin != null then byOrigin.${c.origin} or [ ]", "if c.origin != null then [ ]"),
    # whoever bears the name of what is declared
    'namesake': ('policy-origin.nix', "byOrigin.${c.origin} or [ ]", "builtins.filter (x: x.origin or null != null && (builtins.fromJSON x.origin).name or null == (builtins.fromJSON c.origin).name or null) xs"),
    # a renamed copy is what it was made of
    'renamed': ('policy-origin.nix', "byOrigin.${c.origin} or [ ]", "builtins.filter (x: x ? value && signature (builtins.head x.value).fn == signature c.ref.fn) xs"),
    # nobody who has no declaration, as what is written in place
    'valueless': ('policy-origin.nix', "map (k: k.x) (builtins.filter (k: builtins.any (y: y.origin == null && c.ref == y.value) k.kin) known)", "[ ]"),
    # of two who exclude, the first alone is heard
    'first-says': ('decide.nix', "(filter (c: elem (if c.would or false then \"U\" else s.flags c.head) cuts) (sayers s))", "(filter (c: elem (if c.would or false then \"U\" else s.flags c.head) cuts) (lib.take 1 (sayers s)))"),
    # where each who excludes is listed is read from a table made for him alone (harness/fleet/cost.py, bytes)
    'table': ('decide.nix', "(read.${id}.spots or [ ]); in", "((if elem \"U\" cuts then s.lows // mapAttrs (i: l: l // { spots = l.spots ++ s.lows.${i}.spots or [ ]; }) s.highs else s.lows).${id}.spots or [ ]); in"),
    # the nodes that are cut at a place, each once, are a list made longer one by one (harness/fleet/cost.py, cut-each, bytes)
    'one-by-one': ('decide.nix', "attrNames (setOf (concatMap (p: of p.c) ps))", "lib.unique (concatMap (p: of p.c) ps)"),
    # each exclude of a policy goes through all that are listed (harness/fleet/cost.py)
    'through-all': ('decide.nix', "namedIn (map (l: l.x // { inherit (l) spots; }) (attrValues s.listings)); in c:", "(c: concatMap (l: map (x: x // { inherit (l) spots; }) (namedIn [ l.x ] c)) (attrValues s.listings)); in c:"),
    # what policies include is listed for all places at once (harness/fleet/cost.py)
    'emitted': ('effects.nix', 'at (overAny place) "emitted" place', '(builtins.groupBy (x: x.node) (concatMap (h: concatMap emitting h.everything) (attrValues ofHost))).${place} or [ ]'),
    # the walk reads a placed host by itself, with a part of its list (harness/fleet/programs.nix, heard-*)
    'part': ('kernel.nix', "then effects.startAt key else null;", "then null else null;"),
    # a placed host is read with the record that the registry has (the same, placed-*)
    'as-registered': ('kernel.nix', "keys) (k: asPlaced.${k} or nodes.${k});", "keys) (k: nodes.${k});"),
    # and with what the registry's says beside what is listed for it there (placed-includes)
    'listed-twice': ('kernel.nix', "statesAspects n && n.lists or [ ] == [ ]", "statesAspects nodes.${key}"),
    # one entity is asked while the walk runs, by way of the graph of all (heard-gives-asking-unnamed)
    'asked-of-all': ('kernel.nix', "settledPlace = _: null; listBefore = _: null;", "inherit settledPlace listBefore;"),
    # what is built of a host that stands under no parent of its kind knows the scopes above it (Den's suite, mainmodule-ancestor-kind)
    'by-itself': ('kernel.nix', "!(underParent walkedStanding.${at});", "false;"),
    # a function that is applied to a placed host while its users are found reads the registry's record (told-*)
    'untold': ('kernel.nix', "if value ? denAsSaid then value else value //", "if true then value else value //"),
    # a scope below the host that was given another record of it reads the host's own (told-below)
    'told-below': ('kernel.nix', "{ inherit (own) denKey; denAsSaid = true; }", "{ inherit (own) denKey; }"),
    # who was applied to a user whose record a policy changed is taken over as he read it (told-of-a-user)
    'user-untold': ('kernel.nix', "given && asksWhom && changed || given", "given"),
    # a place is taken over though a policy handed somebody over with excludes (handed-excludes*)
    'taken-otherwise': ('kernel.nix', "landing == null && excluded.conditions == selected.excluded.conditions;", "landing == null;"),
    # who reads a host that cannot be read is built without its part (broken-is-read)
    'broken-silent': ('effects.nix', "(attrNames hosts)) null);\n      bindings = local;", "[ ]) null);\n      bindings = local;"),
    # what is no aspect is asked of the settled graph, which recurses while a list is read (asked-for-a-string)
    'string-late': ('kernel.nix', "if builtins.isAttrs ref then settled ref else value.hasAspect ref", "settled ref"),
    # of the questions two alone are handed on (asked-for-all)
    'two-questions': ('kernel.nix', "forClass forAnyClass aspects allAspects aspectsForClass;", "forClass forAnyClass;"),
    # a name that is bound again at a declared user is not seen there (heard-gives-rebound)
    'bound-above': ('effects.nix', "== start.bound.sources.${n} or null) (attrNames x.pattern.formals));\n          entry", "== current.sources.${n} or null) (attrNames x.pattern.formals));\n          entry"),
    # one that cannot be read is taken over all the same, and stops who lists the outputs (one-placed-includes-nothing)
    'unreadable': ('kernel.nix', "if place != null && (builtins.tryEval (given && asksWhom && changed)).success then", "if place != null then"),
    # a function that a policy brings reads the registry's record (the same, brought)
    'brought-untold': ('kernel.nix', "(if scoped then a else builtins.mapAttrs (_: v: if v ? denKey then told v else v) a)", "a"),
    # a placed home that is asked in the settled graph has no answer (the same, home-excludes-*-asks)
    'home-unasked': ('kernel.nix', "selected.hosts.${value.denKey}.context.${allNodes.${value.denKey}.kind}.hasAspect", "selected.hosts.${value.denKey}.context.host.hasAspect"),
    # a user whom a policy gives at the host is given below a declared one again (heard-gives-once)
    'given-again': ('effects.nix', "&& !(builtins.all (s: saidAbove (s.creator or \"\")) f.supports)", ""),
    # one host whose users cannot be told stops all (one-placed-includes-nothing)
    'one-stops-all': ('kernel.nix', "if (builtins.tryEval told).success then f else", "if true then f else"),
    # a host's function of the scope it was placed in is not applied while its users are found (heard-in-the-scope)
    'scope-above': ('kernel.nix', "if at == null then { } else lib.listToAttrs (map (f:", "if true then { } else lib.listToAttrs (map (f:"),
    # content is left with what was known of an entity while policies were decided: cp-for-one-user
    'early': ('kernel.nix', "if v ? denSettled then v.denSettled null", "if false then v"),
    # what a policy writes for a class asks the host as it was while policies were decided (content-asks-brought)
    'content-early': ('effect-rows.nix', "(n: _: w.${n}) (builtins.intersectAttrs contentNames v)", "(n: _: v.${n}) (builtins.intersectAttrs contentNames v)"),
    # A host's place is taken over although what stands there may ask for the users it gave (given-in-the-list, -in-what-is-brought, -in-a-question)
    'given-listed': ('kernel.nix', "if given && asksWhom then lib.genAttrs (effectRows.listedIn key) (_: null) else null", "null"),
    'given-brought': ('kernel.nix', "&& isClosed (d.payload.includes or [ ]);", ";"),
    'given-asked': ('kernel.nix', "!(d.payload ? refusal) && ", ""),
    # a user who is given too late is lost in silence (given-too-late)
    'late-silent': ('effects.nix', "(u: u.key == f.key) rows.${k}", "(u: true) rows.${k}"),
    # what a function of the list wrote for such a user is taken for cut, as the place was read without him (given-writes)
    'given-written': ('effects.nix', "then asked.graph else start.graph", "then start.graph else start.graph"),
    # a place is taken over though nobody answered what it asks (placed-excludes-*)
    'unanswered': ('effects.nix', "answeredAt = key: if active && hostFired", "answeredAt = key: if hostFired"),
    # a host that cannot be read is asked all the same whether it gives a user (one-other-list, one-other-scope)
    'broken-too': ('effects.nix', "!requests.${key}.failed && givesUser", "givesUser"),
    # what was applied where the place was read asks the graph it was read in (applied-to-the-host, applied-to-a-user)
    'asks-there': ('kernel.nix', "value // { hasAspect =", "value // lib.optionalAttrs false { hasAspect ="),
    # what a host lists is read in both graphs, for whoever reads all (harness/fleet/cost.py)
    'listed-again': ('kernel.nix', "listedBefore = key: if sameTree then", "listedBefore = key: if false then"),
    # the settled graph reads every placed host again; and it reads the rows of all entities for one (both: harness/fleet/cost.py)
    'read-again': ('effects.nix', "if up == null then row.settledBefore else null", "null"),
    'all-rows': ('kernel.nix', "if b == null then relation.byNode.${node} else b.row;", "relation;"),
    # a class function that takes no more than it names is handed all there is (harness/fleet/programs.nix)
    'all-handed': ('kernel.nix', "if closed then builtins.intersectAttrs formals args else args", "args"),
    # what stands in an aspect that is a module is the last tree's (harness/fleet/programs.nix)
    'tables': ('kernel.nix', "declaredTree.lambdas.${at} // table", "table"),
}
if len(sys.argv) < 3 or sys.argv[2] not in M: print(' '.join(M)); sys.exit(0 if len(sys.argv) > 2 and sys.argv[2] == 'none' else 2)
f, a, b = M[sys.argv[2]]; p = f'{sys.argv[1]}/{f}'; s = open(p).read()
if s.count(a) != 1: sys.exit(f'{sys.argv[2]}: its text stands {s.count(a)} times in {f}')
open(p, 'w').write(s.replace(a, b)); print('seeded', sys.argv[2], f)
