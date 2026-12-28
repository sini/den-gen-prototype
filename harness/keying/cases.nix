# keying cases: the `to`/keying fixture. One host igloo with TWO members, tux and alice, run through a core INSTRUMENTED
# with one `__probe` export (harness/lib.nix `instrument`), on Gen from the flake inputs.
# lowering: "A" = no battery (a member's homeManager and `user` classes reach igloo by forward routes from its own node)
#           "B" = igloo includes den:batteries:user-aspects (the member's host-class content enters as vertex instances
#                 at igloo).
# case: one output per evaluation. Value tags name the scope that wrote them: "h" = igloo, "src-tux", "src-alice".
# variant adds one shape on top of the base fixture:
#   none      the base fixture
#   hostTrans igloo includes `uawrap`, which includes the battery (host-side transitive opt-in); igloo has no direct battery
#   userTrans tux includes `uawrapU`, which includes the battery (the user-side opt-in shape); igloo has no battery
#   nested    igloo includes the battery AND tux's aspect includes the battery (a battery under a battery)
#   twice     igloo includes the bare battery AND userAspects { users = [ "tux" ]; }
#   hop       tux includes `hop` (plain) -> rdH2 (plain reader), rdE2 ({ user } reader), and hopP ({ user } part) -> rdH3 (plain reader)
#   occ       occurrence multiplicity with EQUAL values: igloo includes eqA, eqB and eqW (eqW includes eqA), so eqA is ONE
#             occurrence reached twice and eqB a DISTINCT occurrence with the same value; each member includes the plain
#             eqM and the parametric eqP ({ user } part), so eqP has one occurrence per member, equal values
# Also: a member `user`-class marker list `markL` (the `mergeable` freeform concatenates lists, so a duplicated module
# shows as a repeated element); `tuxInlineStatic` (tux's inline nixos is a plain attrset); case `diag` (pools, the
# per-scope `ports` contributions, markL, collideL, staticL); `mergeCells` (igloo declares two types.str options, strD
# and strE; each member writes strD = "src-<u>" (differing) and strE = "same" (equal)); case `a7` (diag plus the
# definitionsWithLocations files on igloo, and a census of every distinct contribution).
{ h, corePath, lowering, case, variant ? "none", tuxInlineStatic ? false, mergeCells ? false, reimport ? false }:
let
  r = h.r;
  np = h.np;
  A = r.aspects; M = r.merge; R = r.rules; Dl = r.delivery; B = r.bind; H = r.identity.hashIdentity;
  sys = "x86_64-linux";
  # terminalOf is adapted from Gen (github:sini/gen be8c308e, flakeModules/default.nix `terminalOf`), MIT-licensed;
  # Gen's copyright and permission notice is reproduced in LICENSE.
  terminalOf = record: args:
    let
      peerKeys = builtins.attrNames args.extent;
      a = record.adapter { inherit (args) extent extraModules; peersOf = _: peerKeys; marksOf = _: [ ]; engine = r.scope; readerId = args.name; };
    in a.wrapUnit (a.bindFormals args.bindings args.modules) [ ];
  # a light host evaluation: no nixpkgs module set; freeform raw, plus one mergeable list option for the collision case
  lightInst = { modules, ... }: np.evalModules { modules = modules ++ [
    { config._module.freeformType = np.types.lazyAttrsOf np.types.raw;
      options.collideL = np.mkOption { type = np.types.listOf np.types.str; default = [ ]; };
      options.staticL = np.mkOption { type = np.types.listOf np.types.str; default = [ ]; };
      options.strD = np.mkOption { type = np.types.str; default = "unset"; };
      options.strE = np.mkOption { type = np.types.str; default = "unset"; };
      # one evaluation per member under users.users (broken-r1: a freeform raw `users` refused two members' definitions)
      options.users.users = np.mkOption { type = np.types.attrsOf (np.types.lazyAttrsOf np.types.raw); default = { }; }; } ]; };
  # a light stand-in for home-manager's NixOS module: home-manager.users.<u> is a submodule evaluation
  hmStub = { lib, ... }: { options.home-manager.users = lib.mkOption { default = { };
    type = lib.types.attrsOf (lib.types.submoduleWith { modules = [ { config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw; } ]; }); }; };
  # reimport: igloo's evaluation receives tux's lowered (keyed) nixos module, and tux's lowered `user` module at tux's
  # own nested user evaluation (den.fwd."user@<tux>"), a second time beside what the core delivers. One occurrence's
  # module then reaches the module system twice without any battery copy; the module key must keep one copy. The second
  # delivery is injected here through the probe's `lowered`: on Gen 72667a9e no core path repeats a keyed module
  # without the glue (Gen deduplicates the occurrence, refuses a duplicate route and delivers forwarded content once).
  reimportMods = [ p.lowered.tux.nixos { den.fwd."user@${memN "tux"}" = p.lowered.tux.user; } ];
  hostsDecl.${sys}.igloo = { instantiate = if reimport then (a: lightInst (a // { modules = a.modules ++ reimportMods; })) else lightInst; users = { tux = { }; alice = { }; }; };
  homesDecl = _: { };
  users = [ "tux" "alice" ];
  userAspect = u: {
    ports = "src-${u}"; pall = "src-${u}";
    nixos = if tuxInlineStatic && u == "tux" then { staticL = [ "s-tux" ]; collideL = [ u ]; } else { ports, ... }: { "seenInline-${u}" = ports; collideL = [ u ]; collideU = u; } // np.optionalAttrs mergeCells { strD = "src-${u}"; strE = "same"; };
    user = { ports, pmem, pall, ... }: { seenUC = ports; seenUCpmem = pmem; seenUCpall = pall; markL = [ "m-${u}" ]; };
    homeManager = { ports, ... }: { seenHM = ports; };
    includes = [ "rd-${u}" "rdS" "rdE" ] ++ np.optionals (u == "tux") ([ "rdM" "defu" "optU" ]
      ++ np.optional (variant == "userTrans") "uawrapU" ++ np.optional (variant == "nested") core.batteries.user-aspects
      ++ np.optional (variant == "hop") "hop") ++ np.optionals (variant == "occ") [ "eqM" "eqP" ];
  } // np.optionalAttrs (u == "tux") { pmem = "src-tux"; };
  aspects = {
    igloo = { ports = "h"; pall = "h";
      nixos = { ports, ... }: { seenHostInline = ports; collideL = [ "h" ]; collideU = "h"; };
      includes = [ "fwH" "optU" "rdD" ] ++ np.optional (lowering == "B") core.batteries.user-aspects
        ++ np.optional (variant == "hostTrans") "uawrap" ++ np.optional (variant == "twice") "uaTux"
        ++ np.optionals (variant == "occ") [ "eqA" "eqB" "eqW" ]; };
    eqA.nixos = { ... }: { collideL = [ "eq" ]; };
    eqB.nixos = { ... }: { collideL = [ "eq" ]; };
    eqW.includes = [ "eqA" ];
    eqM.nixos = { ... }: { collideL = [ "eqM" ]; };
    eqP = { user, ... }: { nixos = { ... }: { collideL = [ "eqP" ]; }; };
    uawrap.includes = [ core.batteries.user-aspects ];
    uawrapU.includes = [ core.batteries.user-aspects ];
    uaTux = core.batteries.userAspects { users = [ "tux" ]; };
    hop.includes = [ "rdH2" "rdE2" "hopP" ];
    rdH2.nixos = { ports, ... }: { seenRdH2 = ports; };
    rdE2 = { user, ... }: { nixos = { ports, ... }: { "seenRdE2-${user.name}" = ports; }; };
    hopP = { user, ... }: { includes = [ "rdH3" ]; };
    rdH3.nixos = { ports, ... }: { seenRdH3 = ports; };
    fwH.nixos = { ports, pall, pmem, ... }: { seenFwH = ports; seenFwHpall = pall; seenFwHpmem = pmem; };
    rdS.nixos = { ports, ... }: { seenRdS = ports; };
    rdE = { user, ... }: { nixos = { ports, ... }: { "seenRdE-${user.name}" = ports; }; };
    rdM.nixos = { pmem, ... }: { seenRdM = pmem; };
    rdD.nixos = { pnone ? "dflt", ... }: { seenRdD = pnone; };
    defu = { includes = [ "parU" ]; };
    parU = { host, user, ... }: { nixos."par-${user.name}" = true; user."par-${user.name}" = true; };
    optU = { host ? null, user ? null, ... }: let k = "optu-${if user == null then "none" else user.name}-${if host == null then "nohost" else host.name}"; in
      { nixos.${k} = true; user.${k} = true; };
  } // np.genAttrs users userAspect // np.listToAttrs (map (u: np.nameValuePair "rd-${u}" { nixos = { ports, ... }: { "seenRd-${u}" = ports; }; }) users);
  core = (let f = import corePath; in a: f (builtins.intersectAttrs (builtins.functionArgs f) (a // { graph = r.graph; }))) {
    lib = np;
    inherit A M R Dl B H terminalOf hostsDecl homesDecl aspects;
    pkgsFor = _: throw "no pkgs in this probe";
    classesDecl = { }; forwardsDecl = [ ];
    hmNixosModule = hmStub;
    channelsDecl = { ports.description = "p"; pmem.description = "m"; pnone.description = "n"; pall = { description = "a"; from.host = [ "members" ]; }; };
  };
  hostN = "host/x86_64-linux/igloo";
  memN = u: "user/x86_64-linux/igloo/${u}";
  hc = core.realized.nixos.${hostN}.config;
  pick = ks: np.genAttrs ks (k: hc.${k} or "absent");
  tryV = v: let t = builtins.tryEval (builtins.deepSeq v v); in if t.success then t.value else "REFUSED (throw)";
  tryPick = ks: np.genAttrs ks (k: tryV (hc.${k} or "absent"));
  pickP = p: np.filterAttrs (k: _: np.hasPrefix p k) hc;
  uc = u: hc.users.users.${u} or { };
  hm = u: hc.home-manager.users.${u} or { };
  p = core.__probe;
  nameOfId = builtins.listToAttrs (map (n: { name = p.nodeIdOf.${n}; value = n; }) (builtins.attrNames p.nodeIdOf));
  vname = x: if p.instancesV ? ${x} then "vertex[${builtins.substring 16 8 x}](${builtins.concatStringsSep "," (map (a: nameOfId.${a} or a) p.instantiatesI.${x})};formals=${builtins.concatStringsSep "," (np.mapAttrsToList (k: s: "${k}:${builtins.substring 8 8 s}") (p.instancesV.${x}.formals or { }))})" else nameOfId.${x} or x;
  srcIds = { host = builtins.substring 8 8 (H "den-occ" [ "identifier" ] (_: hostN)); } // np.genAttrs users (u: builtins.substring 8 8 (H "den-occ" [ "identifier" ] (_: memN u)));
  cases = {
    base = builtins.length (builtins.attrNames core.realized);
    struct = {
      inherit srcIds;
      occurrenceIds = builtins.mapAttrs (_: builtins.mapAttrs (_: map vname)) p.occ;
      elementIds = builtins.mapAttrs (_: builtins.mapAttrs (_: map vname)) p.eids;
      pools = builtins.mapAttrs (_: map vname) p.elementsAt;
      routesIntoHost = map (rt: "${rt.name} <- ${rt.from.node} ${rt.from.class} ${if builtins.isAttrs rt.from.select then vname rt.from.select.occurrence.id else rt.from.select}") p.routes.nixos.${hostN};
    };
    own = pick ([ "seenFwH" "seenHostInline" ] ++ map (u: "seenInline-${u}") users ++ map (u: "seenRd-${u}") users)
      // { userClass = np.genAttrs users (u: (uc u).seenUC or "absent"); hmEval = np.genAttrs users (u: (hm u).seenHM or "absent"); };
    shared = pick [ "seenRdS" ] // { rdSAtHostCell = builtins.length (builtins.filter (x: x == p.nodeIdOf.rdS) p.occ.${hostN}."den:own:nixos"); };
    entity = pick (map (u: "seenRdE-${u}") users);
    memberOnly = pick [ "seenRdM" "seenFwHpmem" ] // { userClass = np.genAttrs users (u: (uc u).seenUCpmem or "absent"); };
    members = pick [ "seenFwHpall" ] // { userClass = np.genAttrs users (u: (uc u).seenUCpall or "absent"); };
    defaults = pick [ "seenRdD" ] // { hostOptu = pickP "optu-"; userClassOptu = np.genAttrs users (u: np.filterAttrs (k: _: np.hasPrefix "optu-" k) (uc u)); };
    fan = { hostPar = pickP "par-"; userClassPar = np.genAttrs users (u: np.filterAttrs (k: _: np.hasPrefix "par-" k) (uc u)); };
    # each key read on its own, so a refused key (a unique option defined twice) is recorded, not fatal
    ext = tryPick ([ "seenRdH2" "seenRdH3" "seenRdE2-tux" "seenRdE2-alice" "seenRdS" "seenRd-tux" "seenRdE-tux" "seenInline-tux" ])
      // { collideL = tryV hc.collideL; hostPar = tryV (pickP "par-"); userClass = np.genAttrs users (u: (uc u).seenUC or "absent");
        # what reached igloo's own nixos cell, and the members' cells (occurrence evidence)
        hostCell = map vname p.occ.${hostN}."den:own:nixos";
        tuxCell = map vname (p.occ.${memN "tux"}."sink:nixos" or [ ]);
        tuxUserCell = map vname (p.occ.${memN "tux"}.user or [ ]); };
    # gen-bind's EXISTING producer-scoped resolution (thunk.nix:116-177 at the hub's gen-bind pin), driven with this
    # core's realized configs; nothing here re-implements the rule
    genbind = let
      hostCfg = hc;                               # igloo's realized nixos config
      tuxCfg = uc "tux";                          # tux's `user`-class evaluation, the value the core nests at users.users.tux
      readH = B.mkThunkFrom hostN ({ config, ... }: config.seenFwH);            # emitted at igloo, reads its producer's config
      readT = B.mkThunkFrom (memN "tux") ({ config, ... }: config.seenUC);      # emitted at tux, reads its producer's config
      readTU = B.mkThunkFrom (memN "tux") ({ config, user, ... }: "${user.name}:${builtins.concatStringsSep "," config.seenUC}");
      consumer = { seenFwH = [ "consumer" ]; seenUC = [ "consumer" ]; };       # the consumer's own config (a distinct value)
      res = pc: ctx: arg: (B.resolveThunks { producerConfigs = pc; } { config = consumer; inherit ctx; thunkArgNames = [ "x" ]; bindings.x = [ arg ]; }).x;
      try = v: let t = builtins.tryEval (builtins.deepSeq v v); in if t.success then t.value else "REFUSED (throw)";
      both = { ${hostN} = hostCfg; ${memN "tux"} = tuxCfg; };
      hostOnly = { ${hostN} = hostCfg; };
    in {
      hostThunk_hostOnlyMap = try (res hostOnly { } readH);           # control: producer config flows (expect h)
      hostThunk_emptyMap = try (res { } { } readH);                   # control: no map -> consumer config
      tuxThunk_hostOnlyMap = try (res hostOnly { } readT);            # the core's map today has no member entry (core 764-766)
      tuxThunk_bothMap = try (res both { } readT);                    # the member entry supplied: producer config flows
      tuxUserThunk_noUserCtx = try (res both { } readTU);             # a producer coordinate other than config, no ctx user
      tuxUserThunk_aliceCtx = try (res both { user = { name = "alice"; }; } readTU);  # ctx is the CONSUMER's: alice
    };
    # gen-bind per occurrence: every occurrence in igloo's own nixos cell gets ONE thunk, stamped by gen-bind's own
    # mkThunkFrom with the source key the pinned occurrence evidence yields (a vertex's `user` formal -> that member's
    # node; anything else -> no key), resolved by gen-bind's own resolveThunks against a producer map holding igloo's
    # config and each member's `user`-class evaluation. The thunk reads `config.seenUC` (a member's own `ports` read),
    # falling back to the field igloo's config carries. No source rule here beyond what the evidence holds.
    genbindOcc = let
      byEnt = builtins.listToAttrs (map (u: { name = H "den-occ" [ "identifier" ] (_: memN u); value = memN u; }) users);
      keyOf = x: let f = (p.instancesV.${x} or { }).formals or { }; in if f ? user then byEnt.${f.user} or null else null;
      pc = { ${hostN} = { seenUC = [ "host-config" ]; }; } // np.listToAttrs (map (u: np.nameValuePair (memN u) (uc u)) users);
      consumer = { seenUC = [ "consumer" ]; };
      resolve = key: (B.resolveThunks { producerConfigs = pc; } { config = consumer; ctx = { }; thunkArgNames = [ "x" ];
        bindings.x = [ (B.mkThunkFrom key ({ config, ... }: config.seenUC)) ]; }).x;
      # the second keying: no user formal -> the occurrence's projection node (all the evidence has for a plain id)
      keyOrNode = x: let k = keyOf x; in if k == null then hostN else k;
    in map (x: { occ = vname x; key = keyOf x; resolved = resolve (keyOf x); keyNode = keyOrNode x; resolvedNode = resolve (keyOrNode x); })
      p.occ.${hostN}."den:own:nixos";
    diag = {
      pools = builtins.mapAttrs (_: map vname) p.elementsAt;
      contribs = p.contribs;
      markL = np.genAttrs users (u: tryV ((uc u).markL or "absent"));
      seenUC = np.genAttrs users (u: tryV ((uc u).seenUC or "absent"));
      collideL = tryV hc.collideL; staticL = tryV hc.staticL;
      tuxCells = builtins.mapAttrs (_: map vname) p.occ.${memN "tux"};
      # the keys of the modules gen-delivery hands igloo's nixos terminal (core `delivered`, its bodyTerminal list):
      # an attrset's own key, else the key in a function's result under dummy args (tryEval'd)
      deliveredKeys = let
        dummy = { config = { }; options = { }; lib = np; pkgs = { }; modulesPath = ""; ports = [ ]; pmem = [ ]; pnone = [ ]; pall = [ ]; osConfig = { }; nodes = { }; };
        keyOfM = m: if builtins.isAttrs m && !(m ? __functor) then (m.key or (if m ? imports then "imports:[${builtins.concatStringsSep "," (map keyOfM m.imports)}]" else "-"))
          else let t = builtins.tryEval ((m dummy).key or "fn:-"); in if t.success then "fn:${t.value}" else "fn:?";
      in map keyOfM p.deliveredMods.nixos.${hostN};
    };
    a7 = let
      ho = core.realized.nixos.${hostN}.options;
      files = o: tryV (map (d: d.file) ho.${o}.definitionsWithLocations);
      filesVals = o: tryV (map (d: { inherit (d) file value; }) ho.${o}.definitionsWithLocations);
      isContrib = k: np.hasPrefix "seen" k || np.hasPrefix "par-" k || np.hasPrefix "optu-" k || np.hasPrefix "collide" k || np.hasPrefix "static" k;
      uniq = l: if builtins.isList l then np.sort np.lessThan (np.unique l) else l;
      uniqDeep = v: if builtins.isList v then uniq v else v;
    in cases.diag // {
      inherit srcIds;
      defs = { collideL = filesVals "collideL"; }
        // np.optionalAttrs mergeCells { strD = filesVals "strD"; strE = filesVals "strE"; };
      # occurrence evidence (the projection's own record), independent of the module system's key dedup
      # graph membership: the instance vertices of the battery and of uaTux, by id and formals (whoever contributes)
      mem = let ids = builtins.attrNames p.instancesV; inst = n: map vname (builtins.filter (x: builtins.elem (p.nodeIdOf.${n} or "absent") (p.instantiatesI.${x} or [ ])) ids); in
        { battery = inst "den:batteries:user-aspects"; uaTux = inst "uaTux"; };
      occ = { hostCell = map vname p.occ.${hostN}."den:own:nixos"; tuxCells = builtins.mapAttrs (_: map vname) p.occ.${memN "tux"};
        deliveredToIgloo = builtins.length p.deliveredMods.nixos.${hostN}; };
      merged = np.optionalAttrs mergeCells { strD = tryV hc.strD; strE = tryV hc.strE; };
      # every distinct contribution: igloo's contribution keys with their de-duplicated values; each member's
      # `user`-class keys likewise; and the raw multiplicities beside them
      census = {
        host = np.genAttrs (builtins.filter isContrib (builtins.attrNames hc)) (k: uniqDeep (tryV hc.${k}));
        users = np.genAttrs users (u: let c = uc u; in np.genAttrs (builtins.filter (k: k != "_module") (builtins.attrNames c)) (k: uniqDeep (tryV c.${k})));
        rawLen = { collideL = tryV (builtins.length hc.collideL); } // np.genAttrs users (u: { markL = tryV (builtins.length ((uc u).markL or [ ])); seenUC = tryV (builtins.length ((uc u).seenUC or [ ])); });
      };
    };
    rawStrD = hc.strD;
    collideList = hc.collideL;
    collideUniq = let t = builtins.tryEval (builtins.deepSeq hc.collideU hc.collideU); in if t.success then t.value else "REFUSED (throw)";
  };
in cases.${case}
