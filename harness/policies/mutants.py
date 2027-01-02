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
    'names-policy': ('kernel.nix', "if ref.__isPolicy or false then elements.nodeOf ref else (callCut", "if ref.__isPolicy or false then null else (callCut"),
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
    'said': ('effects.nix', "said = repeated && up != null", "said = false && up != null"),
    # what is read beside an entity is not told whom it contains
    'contained': ('kernel.nix', "relate (treesOf p) { ${slot} = p; }", "relate { } { ${slot} = p; }"),
    # no cut is settled while a name is missing
    'settled': ('decide.nix', "in if t.success then t.value else null;", "in null;"),
    # whom one who asks for a name would take away is not asked
    'would': ('decide.nix', "wouldCut = s: if !s.careful", "wouldCut = s: if true || !s.careful"),
    # what a function of a user excludes is excluded at the host
    'aimed': ('decide.nix', "cutsOf = s: filter (c: aimOf s c.policy == { }) (cutsSaid s);", "cutsOf = cutsSaid;"),
    # who is unheard is taken to reach no giver, or every one
    'reached': ('decide.nix', "filter (v: !reached && v.ctor", "filter (v: v.ctor"),
    'supplied': ('decide.nix', "filter (v: !reached && v.ctor", "filter (v: false && v.ctor"),
    # the closed place does not ask for itself
    'closed-asks': ('decide.nix', "then at s.closing else at s;", "then at s else at s;"),
    # two things without a declaration are the same
    'missing': ('decide.nix', "at != null && is == at", "is == at"),
    # a copy of a policy does not say what it wraps
    'wraps': ('policy-origin.nix', "w != null && wraps w", "false"),
    # a name is enough for a policy
    'name': ('policy-origin.nix', "(origin != null || ref == v)", "(origin != null || ref.name == v.name)"),
    # whatever a policy brings is taken to hold no policy
    'closed': ('decide.nix', "all (d: isClosed d.payload.includes) (filter own (saidBy s))", "true"),
    # whatever is excluded is taken to lead to no policy
    'inert': ('decide.nix', "inert = all (c: isInert c.ref);", "inert = _: true;"),
    # an exclude that finds nothing says nothing
    'dropped': ('decide.nix', "refusals = dropped ++ map", "refusals = map"),
    # a name at the top of the tree is read as the key it also is
    'tree': ('kernel.nix', "if at.tree or false then", "if false then"),
    'open': ('effects.nix', "doubt = row.doubt ++ up.doubtful ++", "doubt = row.doubt ++"),
}
if len(sys.argv) < 3 or sys.argv[2] not in M: print(' '.join(M)); sys.exit(0 if len(sys.argv) > 2 and sys.argv[2] == 'none' else 2)
f, a, b = M[sys.argv[2]]; p = f'{sys.argv[1]}/{f}'; s = open(p).read()
if s.count(a) != 1: sys.exit(f'{sys.argv[2]}: its text stands {s.count(a)} times in {f}')
open(p, 'w').write(s.replace(a, b)); print('seeded', sys.argv[2], f)
