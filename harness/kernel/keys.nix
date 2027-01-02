# What a configuration reads of its aspects: a function it wrote is one it can call, and a key it reserves (`den.reservedKeys`) is its own.
# A host igloo (tux), light, through the entry. keys/*.nix are the programs, one value each: { mod; ask; }. keys/answers.json has for each
# answer what Den 9b466200 gives (`den`) and, where the core gives another on purpose, that (`core`). `arm-*`: one seeded defect.
{ h }:
let
  np = h.np; x = "x86_64-linux"; t = np.types;
  free.config._module.freeformType = t.lazyAttrsOf t.anything;
  mk = np.mkOption { type = t.listOf t.str; default = [ ]; };
  home.options.marks = mk;
  os.options = { marks = mk; home-manager = np.mkOption { type = t.submodule { imports = [ free ]; options.users = np.mkOption { type = t.lazyAttrsOf (t.submodule { imports = [ free home ]; }); default = { }; }; }; default = { }; }; };
  nixpkgs = { lib = np // { nixosSystem = a: np.evalModules { specialArgs = a.specialArgs or { }; modules = a.modules ++ [ free os ]; }; }; outPath = h.nixpkgsPath; legacyPackages.${x} = { }; };
  sorted = xs: np.concatStringsSep " " (builtins.sort builtins.lessThan xs);
  evaluate = kernelPath: body: let
      api = import (h.root + "/entry.nix") { gen.lib.roster = h.r; inherit nixpkgs kernelPath; };
      cfg = (np.evalModules { specialArgs.inputs = { inherit nixpkgs; den = api; self = { }; home-manager.nixosModules.home-manager = { }; }; modules = [ api.flakeModule ({ den, config, ... }: {
        imports = np.toList (body { inherit api; }).mod;
        den.hosts.${x}.igloo.users.tux.classes = [ "homeManager" ];
        den.aspects.tux.homeManager.marks = [ "own" ];
        # what a user writes for his host reaches it, but where a program is about that
        den.schema.host.includes = np.optionals ((body { inherit api; }).accepting or true) [ den.batteries.user-aspects den.batteries.mutual-provider ];
      }) ]; }).config;
      out = cfg.flake.nixosConfigurations.igloo.config;
      ask = (body { inherit api; }).ask or ({ host, tux, ... }: { h = host; t = tux; });
    in ask { inherit cfg out; inherit (cfg) den; A = cfg.den.aspects; lib = np; host = sorted out.marks; tux = sorted out.home-manager.users.tux.marks; };
  answers = np.importJSON ./keys/answers.json;
  programs = np.genAttrs [ "called" "called-beside" "reserved" "settings" "provided" "mixed" "meetings" "classes" "calls" "namespaces" "lists" "guards" "again" "occurrences" "aside" "asked" "above" "unlike" "accepts" ] (f: import (./keys + "/${f}.nix") { lib = np; });
  cells = kernelPath: np.concatMapAttrs (f: np.mapAttrs' (n: a:
    let at = np.splitString "@" n; in
    np.nameValuePair "${f}-${n}" { expr = (evaluate kernelPath programs.${f}.${builtins.head at}).${np.last at}; expected = a.core or a.den; })) answers;
  arm = file: cell: from: to: (cells (h.seedTree "kernel-keys-${np.strings.sanitizeDerivationName cell}" (h.root + "/core") file from to)).${cell};
in
cells (h.root + "/core/kernel.nix")
// {
  arm-called-partly = arm "callable.nix" "called-beside-top-partly@h" "else lib.setFunctionArgs (rest: and (f (rest // known))) missing;" "else f;";
  arm-called-below = arm "callable.nix" "called-beside-top-deep@h" "if n == \"includes\" then given args x" "if n == \"includes\" then x";
  arm-called-root = arm "callable.nix" "called-beside-top-class-arg-entity@h" "if one && !root then" "if one then";
  arm-several = arm "reserved-keys.nix" "reserved-two@v" "else if own at then lib.last values" "else if own at then builtins.head values";
  arm-withheld = arm "kernel.nix" "reserved-class@host" "withheld = builtins.filter (n: classes ? \${n} || attributesDeclared ? \${n}) reservedNames;" "withheld = [ ];";
  arm-settings = arm "kernel.nix" "reserved-settings-scalar@v" "++ lib.optional (statedWords.free && !(v ? settings) && writes here \"settings\") \"settings\"" "";
  # what stands under `settings` is no aspect there; has no declaration; is opened; counts for no exclude; a place there has no name
  arm-settings-name = arm "kernel.nix" "reserved-settings-excluded@host" "!(builtins.any says (lib.subtractLists parts names)) then own" "true then own";
  arm-settings-unread = arm "kernel.nix" "aside-unread-value@names" "++ lib.optional (!top && at.words.free) \"settings\"" "";
  arm-settings-inert = arm "kernel.nix" "aside-policy-cut@h" "builtins.isAttrs a && a ? settings) (writtenAt" "false) (writtenAt";
  arm-settings-place = arm "occurrence.nix" "aside-place-cut@h" "else if child == null then null" "else if true then null";
  arm-mixed = arm "kernel.nix" "occurrences-settings-above@h" "pathKey place}\"; aside = true;" "pathKey [ \"zz\" ]}\"; aside = true;";
  arm-structural = arm "kernel.nix" "reserved-structural@den" "|| structure ? \${k} || reserved ? \${k};" "|| structure ? \${k};";
  arm-provided = arm "kernel.nix" "provided-bundle@host" "!(isStructuralKey n || classesOf ? \${n}) && (isAspect x || builtins.isAttrs x && x ? meta.denOf)) own)" "false) own)";
  arm-classes = arm "kernel.nix" "classes-routed@host" "then statedClasses else classesFrom" "then statedClasses else builtins.seq classesFrom statedClasses; unused = classesFrom";
  arm-classes-under = arm "kernel.nix" "classes-under@host" "|| classesOf ? \${n}) && (isAspect x" ") && (isAspect x";
  arm-classes-meta = arm "kernel.nix" "classes-policy-nested@host" "metaAt = at: v: if at ? place then" "metaAt = at: v: if false then";
  arm-collision = arm "kernel.nix" "classes-collision@sys" "else { _module.check = lib.mkIf (lib.foldr lib.warn false found) true; }" "else { }";
  arm-calls = arm "callable.nix" "calls-prov-two@h" "if one && !root then result made args (fn args) else" "if one && !root then fn args else";
  arm-calls-aspect = arm "occurrence.nix" "calls-prov-maker@h" "c.of == o.of || lib.hasPrefix" "c.of == o.of && !(o ? id) || lib.hasPrefix";
  arm-calls-arguments = arm "occurrence.nix" "calls-prov-two@h" "(n: if n == \"aspect\" then of else inert fields.\${n})" "(n: if n == \"aspect\" then of else \"\")";
  arm-calls-has = arm "membership.nix" "calls-has-named@h" "who.takes [ (who.named ref) ] i.entry" "false";
  arm-calls-brought = arm "decide.nix" "calls-policy-two-maker@h" "else item.entry ? meta.denOf)" "else false)";
  # what the tree hands out tells its place; an equal call is a second thing; a changed one is equal; a name given afterwards is nothing; the
  # identity of a call that stands alone is asked; a class function is the same whoever it is given
  arm-occurrence-door = arm "kernel.nix" "occurrences-settings-users@h" "unplaced = builtins.mapAttrs (_: x: x);" "unplaced = x: x;";
  arm-occurrence-once = arm "claims.nix" "occurrences-call-data@h" "builtins.length (builtins.filter (isCall node) ks) > 1" "false";
  arm-occurrence-changed = arm "occurrence.nix" "occurrences-call-two-changed@h" "once = written" "once = true || null == written";
  arm-occurrence-copy = arm "occurrence.nix" "occurrences-copy-named-itself@h" "rootOf + (if renamed &&" "rootOf + (if false &&";
  arm-occurrence-alone = arm "kernel.nix" "occurrences-unread-one@h" ".\${of} or 0 > 1;" ".\${of} or 0 > 0;";
  arm-occurrence-read = arm "decide.nix" "occurrences-brings-itself@h" "if unheld x then throw" "if false then throw";
  arm-occurrence-given-by = arm "occurrence.nix" "occurrences-given-jobs@h" "|| by == null && !(v ? id_hash)" "";
  arm-occurrence-undeclared = arm "decide.nix" "occurrences-call-excludes-undeclared@h" "item: key != null && who.takes" "item: who.takes";
  arm-occurrence-float = arm "occurrence.nix" "occurrences-unlike-float@h" "{ \"den:float\" = v; }" "v";
  arm-occurrence-path = arm "occurrence.nix" "occurrences-path-after-text@s" "++ lib.optional (o.paths or null != null) o.paths" "";
  arm-occurrence-unread-place = arm "decide.nix" "occurrences-aside-placed@h" "unheld = x: last ? graph && (" "unheld = x: (";
  arm-occurrence-sealed = arm "cuts.nix" "occurrences-sealed-beside@h" "if c == null then m else throw (untold c)" "m";
  arm-occurrence-sealed-beside = arm "occurrence.nix" "occurrences-sealed-beside@b" "telling = builtins.filter (c: !(c ? id && c.id == null));" "telling = cut: cut;";
  arm-occurrence-given = arm "effects.nix" "occurrences-call-users-own@h" "x.shared.name != null && !(who.isApplied content)" "x.shared.name != null";
  arm-namespace = arm "reserved-keys.nix" "namespaces-aspect-same@r" "join ([ { } ] ++ apart.right)" "{ }";
  arm-namespace-delivered = arm "reserved-keys.nix" "namespaces-aspect-reused@h" "lib.concatMap lib.toList v._file.definitions" "lib.take 1 v._file.definitions";
  arm-lists = arm "kernel.nix" "lists-top-list@h" "then lib.mkMerge all else" "then { imports = all; } else";
  arm-guards = arm "forward-item.nix" "guards-flat-wrapped@h" "if lib.isFunction answer then under n done" "if false then under n done";
  arm-again = arm "decide.nix" "again-fn@t" "!(s.listings.\${id}.x.content or false)" "true";
  # an untouched exclude is doubted; it holds though nobody gives a name it needs; a host's listing takes its user's name, what it brings does
  arm-asked-says = arm "decide.nix" "asked-header@h" "says = filter (ref: ref != null) refs;" "says = [ ];";
  arm-asked-needs = arm "decide.nix" "above-nobody@h" "giversOf s x.id n != [ ]) x.lacks" "true) x.lacks";
  arm-above = arm "decide.nix" "above-policy@h" "(takable x || isOwn s x.id)" "true";
  arm-above-brings = arm "decide.nix" "above-brings@h" "isOwn = s: id: aboveIds == { } ||" "isOwn = s: id: true ||";
  # what a host takes: a policy's exclude is not heard there; a policy brings it unsaid
  arm-accepts-cut = arm "kernel.nix" "accepts-cut-policy@h" "acceptedStill = lib.genAttrs hostsOfUsers (acceptedIn projected.contentGraph);" "acceptedStill = accepted;";
  arm-accepts-brought = arm "effects.nix" "accepts-wrong-brought@h" "(a: builtins.elem a rows.\${k}.accepted)" "(a: true)";
  arm-battery = arm "batteries.nix" "called-beside-positional-battery@h" "(lib.removePrefix prefix n) read.\${n}) (" "(lib.removePrefix prefix n) aspects.\${n}) (";
}
