# variants/labels-k4.nix: a SEPARATE experimental variant, never merged into core/den-core.nix. It is the 'cand5-qk3d'
# core (without the keying fix and the sibling-site changes) plus user-facing definition labels:
#   a class value's `_file` reads "<class>@<path>" (den-core.nix: "den:<class>@<path>"); a nested aspect's class values
#   are labelled at their path; a parametric value reads "<class>@<path>/{ctx}"; a conflict names the option at its
#   user-facing path; a forwarded freeform evaluation is labelled "user@<member>". Routing keys are unchanged.
# Its own cells: harness/labels (K4 label cells and the O03a conflict cells, on a real nixosSystem).
# OPEN: reconciling the label spelling with den-core.nix is a decision not taken here.
#
# CROSS-SCOPE CHANNELS 'cand5-qk3d' (channels gate condition C1; PROTOTYPE, not gated) = cand5-qk3c + firesPush
#   looks through a reader-guarded entry, applying it to each reader of its kind as fromOf does, so a guarded `pushed`
#   entry that fires binds its broadcaster as the same entry unguarded does. No gen member change.
# CROSS-SCOPE CHANNELS 'cand5-qk3c' (channels gate follow-ups; PROTOTYPE, not gated) = cand5-qk3b + an
#   attribute value may read OTHER attributes where it is emitted (v1 Den 485e2e4, assemble-pipes.nix:1540-1546 at
#   dd1467c9): its channel formals are bound, lazily, to the emitting scope's own value of each (the scope's channel value
#   without the "host" inheritance; v1 localPipeData), through the same resolveValue path as its Den coordinates. A
#   value read from another scope still may not (v1 checkDenArgs :40-58 with allowQuirks false). A genuine cycle is
#   refused by name when the attribute is read (v1 quirkEdges :1547, cycleThrough :1550-1561, :1574-1577). No gen member change.
# CROSS-SCOPE CHANNELS 'cand5-qk3b' (channels gate follow-ups; PROTOTYPE, not gated) = cand5-qk3 + a
#   reader-guarded entry: an entry of `from.<kind>` may be `ctx: entry | null`, applied to the reading scope's
#   coordinates (v1: a pipe policy is a function of the scope it fires at). No gen member change.
# CROSS-SCOPE CHANNELS 'cand5-qk3' (channels gate follow-ups; PROTOTYPE, not gated) = cand5-qk2 + one
#   relation list, extended (PART channel): (1) a receiver membership's values in its own home-manager evaluation;
#   (2) `{ pushed = src: rcv-predicate | null; map ? src: x: x'; }`, the inbound read of v1 pipe.broadcast: the receiver
#   reads the RAW pool of every other scope whose push fires and accepts it, after its own value, source-major in rank
#   order; (3) a scope binds a channel as v1's bindsPipeLocally does (own, pushed-in, or a declared effect), so a pure
#   receiver never inherits; (4) a value read from another scope is resolved at its source: its coordinates, `lib`, and
#   at a host that host's own `config` (v1 crossResolved / resolveEntry); an inherited value reads its host's `config`.
#   Also: scopes rank by v1's whole scope id (`host=H,system=S[,user=U]`); a source or receiver
#   matches by v1's full kind rule (every required coordinate bound, own kind required); a defaulted channel formal is
#   advertised (PART boundary), since a declared channel is always bound. Then (the channels gate):
#   `transform = ctx: null | (x: x')` on a push (at its source) or alone (at the reader, over its base); the carrier's
#   default is an empty carrier, so an explicit null is one element (gate C1); declaration order is claimed for one
#   definition per site only (gate C2); a scope's elements are walked once (gate P3); every message names the scope by
#   its full coordinate, the scope id (`<aspect> at host=H,system=S[,user=U]`). No gen member change.
# CROSS-SCOPE CHANNELS 'cand5-qk2' (PROTOTYPE, not gated) = cand5-qk + the
#   declared channel's collection scope widened from a host to every scope the core has (a host, a membership), read
#   off orderFor's scope blocks and the occurrence binding (formals.user): a scope's POOL is its own block. A channel
#   declares, per reading scope kind, the scopes it also reads (`from.<kind>`): the members' blocks (Den v1 pipe.expose),
#   other scopes picked by a predicate over their coordinates, siblings or all (v1 pipe.collect, pipe.collectAll), and
#   the containing scope's value when the scope contributes nothing (v1's policy-bound-ancestor read). A lateral read
#   takes the source's BASE (its pool and its members'), never its own lateral reads. A membership's value is
#   delivered in its own `user`-class evaluation (PART account). No gen member change.
# CHANNELS 'cand5-qk' (PROTOTYPE, not gated) = cand5-set + Den v1's attribute
#   channel (den.attributes / den.quirks) on gen-aspects' declared keySemantics CHANNEL category (gen-aspects README:
#   "channel -> a raw passthrough ... A channel may supply its own option"), one carrier option per declared channel.
#   A host's readers take `{ <channel>, ... }:` as a module argument (cnf.moduleArgs); its value is every contribution
#   of the host's elements, in the host's element pre-order (orderFor.preorderAt), checked against the declared type at
#   the read (PART channel). No gen member change.
# SETTINGS 'cand5-set' (PROTOTYPE, not gated) = cand5-ua2 + an aspect's
#   `settings` as a gen-aspects keySemantics FACET (category "facet", its own option; gen-aspects README: "for typed
#   instance fields like neededBy / settings"), and each host record's `settings`, evaluated lazily against the type
#   the aspect tree's facet values declare (v1's den.schema.host settings + _settings-type.nix, PART settings).
#   No gen member change; gen-settings is not consumed (ADR-0017: it takes no new consumers).
# CONSOLIDATION 'cand5-ua2' (DRY-MERGE, not gated)
#   = cand4 + (cand4 -> ua2) + (cand4 -> dc) + (cand4 -> acct), hunk by hunk; the batteries' tables are their UNION
#   (define-user from acct, user-aspects from ua2) and withBatteries refuses every name in it. dc = 'cand4-dc' (
#   native controls: a Den formal's optionality is part of closureOver's pattern), which had no header line.
# ACCOUNTS 'cand4-acct' = cand4 + v1's `user` class, its user-to-host default
#   route with the ensureEntry placeholder (v1 batteries/os-user.nix:34-67), and den.batteries.define-user (v1
#   batteries/define-user.nix) as an ordinary aspect (PART account, PART battery). Every member is a scope (a node);
#   the HM receiver set (A2) is unchanged.
# USER-ASPECTS battery 'cand4-ua2' (battery gaps) = cand4-ua with the battery's instance carrying a
#   plain member aspect's own body, so its includes resolve in that member's context (ua/gaps: r2-emupar-auk-floe).
# USER-ASPECTS battery 'cand4-ua' = cand4 + v1's explicit opt-in
#   den.batteries.user-aspects as an ordinary aspect the host includes (PART battery); no route, key or sink changed.
# CONSOLIDATION 'cand4' = f1c (line A: cand3 -> f1i -> f1d -> f1h -> f1p -> f1c)
#   + line B's diff (cand3 -> door -> k -> k2), hunk by hunk. The custom-spec feed (f1c) reaches a custom realize
#   THROUGH the door's terminal call (door): valueOf builds the scope's args, callSlot applies the declared slot.
# K1: an entity's own spec wins over a policy re-instantiation of the SAME entity (ruled reading (a));
#   distinct entities on one path and repeats among policy specs keep #921's rule (refuse / keep last). K2: no change.
# DOOR CONSUMER = cand3 + the declared terminal slot (gen-rules' declared terminal slot):
#   the realize target's `instantiate` is a declared slot; one planned door (rows = the fired systems, entId sources)
#   fires the policies and answers each terminal call; a refusal throws `<code>: <witness.message>` at Den's surface.
# CUSTOM-SPEC FEED 'f1c' : a policy's custom spec (a `realize` naming no entity) is realized at
#   the scope that fired it, the declared system, and receives the class content that scope contains: every node on
#   that system (entities in entity order, each followed by its membership receivers), each bound in its own context
#   (PART feed). v1 resolve.nix perHostProjection (a') `unbounded` + deliveredModulesOf; class default
#   nixos (resolve.nix hostClass). f1p passed `modules = [ ]`.
# PROVENANCE refinement 'f1p' (round 3, H.0.2): a user record's definitions carry their sites, v1's own
#   labels: a host membership's `<den.hosts>`, the registry's `<den.users registry delivery>` (v1 entities/host.nix:43,
#   user.nix:237, home.nix:123), and the record is evaluated at its coordinate's option path (v1's
#   den.hosts.<system>.<host>.users.<user>; a home's registry-only user at den.users.<userName>, v1 home.nix:120).
# F1 HM-KEY refinement 'f1h' (round 3; demand ruled arm (a) SCOPE-LOCAL): an embedded user's HM is
#   placed at home-manager.users.<effective userName> (v1 batteries/home-manager.nix:12-22, forwardPathFn user.userName);
#   the membership keeps its STRUCTURAL identity (node, route name, presentation). Members of one host resolving to one
#   userName share that destination as in v1: a named aspect's static class module carries v1's module key
#   `<class>@<aspect>` (wrap-classes.nix:116-133), so the module system delivers it once there; members feed a host in
#   v1's measured order, descending membership name (r3/hmk-s5). Demand stays at consumption: userName is read only
#   inside the route's import path, on its own host's output; nothing scans the fleet's records.
# F1 ARM (i), DECLARATION-DEFAULT refinement 'f1d' (round 3; F1 ruled arm (i), owner ruling): Den's
#   baseline DECLARATION states userName's default, following the record's name (v1 host.nix:167 strOpt ... config.name),
#   in place of arm (i)'s `userName = mkDefault u` definition; the baseline carries `_file` (ordinary source attribution).
# F1 ARM (i) (round 3): Den OWNS the mandatory baseline field userName (v1 entities/host.nix:167) in
#   every user record; userSchema only extends it (default { }). A caller schema that also declares userName composes
#   (gen-merge merges equal declarations: r3/dupdecl-probe.nix). Arm (ii) = cand3 itself (the default-schema fix).
# DEN V2 CORE CANDIDATE round 3 'cand3' = cand2-f1 + i1 i2 i3 i4 i5 i7 i8:
#   - i1: den.policies instantiate requests: gen-rules rule door + one gen-program body; outputs = #921 keptAt
#         [CONTRACT: Den #921 merged 32f3a2fa; closure-in-target rides the door's unwalked output leaf: OPEN]
#   - i2: explicit presentation table (internal key -> public spelling) [membership spelling <host>/<user> OPEN]
#   - i3: publicRealized keeps sink keys internal
#   - i4: F4 membership user carries classes + host (existing context supplier)
#   - i5: F5 members passed as graphFacts node ids (nodeIdOf), no gen change
#   - i7: one terminal constructor; one facts value shared with orderFor
#   - i8: C8 over membership receivers (embedded HM in v1 pre-order) [PARITY requirement, F3]
# F1 FIX (round 2 addendum): the default userSchema declares userName, the one field userRecord defines
#   (v1 declares it Den-side: nix/lib/entities/host.nix:167, strOpt "user account name" config.name).
# DEN V2 CORE CANDIDATE (round 2) arm 'cand2': arm A + sid, o921, c8i, pub, pubm, ru, a2.
#   base: C3 arm A (home + home-scoped user, host-membership user kind) [OWNER-APPROVED DIRECTION (2026-12-22 14:18 PT; direction only, NOT Phase 3 clearance)]
#   - sid: Den-owned STRUCTURAL identity coordinate, no field-equality refusal [OWNER-APPROVED DIRECTION (2026-12-22 14:18 PT; direction only, NOT Phase 3 clearance)]
#   - o921: outputs = Den PR #921 (2883a77a) disambiguate [CONTRACT: equals Den v1's final fix; supersedes refuseMixed]
#   - c8i: C8 arm (a): always-on pre-order, own class on an INTERNAL key [OWNER-APPROVED DIRECTION (2026-12-22 14:18 PT; direction only, NOT Phase 3 clearance)]
#   - pub: public spelling layer (registry name; name@system within a kind) [kept per ruling]
#   - pubm: membership public spelling <host>/<user> [this run's choice; OPEN, not owner-ruled]
#   - ru: classesDecl recursiveUpdate [BUG FIX]
#   - a2: shared-role HM routing a2: receiver nodes only for HM-receiving members [OWNER-APPROVED DIRECTION (2026-12-22 14:18 PT; direction only, NOT Phase 3 clearance)]
# C3 ARM A of identity-arms/den-core-arm-ii.nix: STANDALONE-HOME home model (home + home-scoped user) + a host-membership user kind (PART membership).
# IDENTITY ARM (ii) of den-core.nix. DEN v2 NATIVE CORE, CONSOLIDATED (2026-12-22). One core, no new behaviour, merged from:
#  - sys-collision v2/den-core-refuse.nix (a5365d93): the CUSTOM-CLASS section 10 formals core (hosts AND homes, several
#    systems, forwardTo/parentArg, H/S/F) with output keying that REFUSES v1's mixed-group merge (refuseMixed);
#  - STANDALONE-HOME sections 1a-1c: `denMod` (v1 wrap-classes.nix:80-94, the parity arm, kept exactly) applied at
#    v1's position (a top-level class value with no Den formal), and v1's default home instantiate (real
#    home-manager homeManagerConfiguration, `nodes` not crossing: the callback gets { pkgs; modules } only);
#  - ORDER (c3 den-side-order.nix 0a705e0e) as carried by order-fullhost/order.nix (95bb2ed9: a parametric root
#    resolves through the relation): exported as `order`, generic over (node, class), for a composition root that
#    keys a node's own class apart and forwards it back in pre-order. Not wired into this entity pipeline.
# Public shape: the den-core-refuse function, plus one optional argument `hmLib` (absent = the old throwing default),
# returning { outputs realized check } plus the generic fragments { denMod order hmInstantiate }.
# Counted after nixfmt 1.5.0 by part (PART markers), same filter as CUSTOM-CLASS section 5.
{
  lib,
  A,
  M,
  R,
  Dl,
  B,
  H,
  terminalOf,
  pkgsFor,
  classesDecl,
  hostsDecl,
  homesDecl,
  aspects,
  forwardsDecl,
  policiesDecl ? { },
  P ? null,
  hmLib ? null,
  usersDecl ? { },
  userSchema ? { },
  hmNixosModule ? null,
  channelsDecl ? { },
  graph,
}:
let
  # PART vocab
  classes = lib.recursiveUpdate { nixos.receivesOs = true; darwin.receivesOs = true; os = { }; homeManager.parentArg = "osConfig"; user.parentArg = "osConfig"; } classesDecl;
  classNames = builtins.attrNames classes;
  # v1 parentArg: the argument a nested class's evaluation supplies. Gen's declaration of supplied names is cnf.moduleArgs.
  parentArgs = lib.genAttrs (lib.filter (a: a != null) (map (c: c.parentArg or null) (builtins.attrValues classes))) (_: true);
  isDenClosure = k: v: classes ? ${k} && builtins.isFunction v && builtins.any (f: builtins.elem f D) (builtins.attrNames (builtins.functionArgs v));
  lowerClassClosures = lib.concatMapAttrs (n: a0: let lifted = if builtins.isAttrs a0 then builtins.attrNames (lib.filterAttrs isDenClosure a0) else [ ];
    a = if builtins.isAttrs a0 then builtins.mapAttrs (k: v: if classes ? ${k} && !(isDenClosure k v) then keyed k n (denMod v) else if catOf k == null then labelNested "${n}/${k}" v else v) a0 else a0; in
    { ${n} = if lifted == [ ] then a else removeAttrs a lifted // { includes = (a.includes or [ ]) ++ map (k: "${n}#${k}") lifted; }; }
    // lib.genAttrs' lifted (k: lib.nameValuePair "${n}#${k}" (closureOver k n a0.${k})));
  # A label descends only into what gen-aspects classifies as a nested aspect: `keyCategory` null, a key that is neither
  # native-structural nor a declared class, channel or facet. A channel's or the settings facet's value is data, never
  # walked, so a key in it spelled like a class is never stamped.
  catOf = A.keyCategory cnf0;
  labelNested = p: v: if builtins.isAttrs v && !(v ? __functor) && !(v ? __guard) then builtins.mapAttrs (k: w: let c = catOf k; in
    if c == "class" then (if builtins.isAttrs w then w // { _file = "${k}@${p}"; } else w)
    else if c == null then labelNested "${p}/${k}" w else w) v else v;
  # v1 wrap-classes.nix wrapModule: a named aspect's class module is keyed by `<class>@<identity>`; the module system
  # imports one key once per evaluation.
  # The key rides on the module itself (no import wrapper), so a keyed module keeps its place in the import order.
  keyed = k: n: m: let kv = { key = "den:${k}@${n}"; _file = "${k}@${n}"; }; in
    if builtins.isFunction m then lib.setFunctionArgs (a: m a // kv) (builtins.functionArgs m) else m // kv;
  # a parametric class value is keyed per context (v1: a context-dependent aspect's identity carries its ctx), so the
  # module system keeps one copy per (aspect, context) and every named module sits at the same import depth
  ctxOf = c: builtins.concatStringsSep "," (map (f: let h = c.${f}.host or null; in "${f}=${c.${f}.name or "?"}${if builtins.isAttrs h then "@${h.name}" else if h != null then "@${h}" else ""}")
    (builtins.filter (f: c ? ${f}) D));
  # f1dc: a Den formal's optionality is part of the pattern (G3/Q7: D names it, so a defaulted one is a coordinate);
  # the class value is the function applied to the coordinates present, a module function of its other formals
  closureOver = k: n: v: let fa = builtins.functionArgs v; dfs = builtins.filter (f: builtins.elem f D) (builtins.attrNames fa);
    # v1 class-module.nix wrapFunctionModule: with a coordinate bound, the rest of v's formals (defaulted ones included)
    # are the target's to supply (spec §2.1 :125); with none bound, the unwrapped arm (wrap-classes.nix:86/94) strips the
    # defaulted ones; with nothing left, v is applied to its coordinates. The key rides inside the module.
    bound = c: let co = builtins.intersectAttrs (lib.getAttrs dfs fa) c; rest = removeAttrs fa D;
        kk = { key = "den:${k}@${n}#${ctxOf c}"; _file = "${k}@${n}/{${ctxOf c}}"; }; in
      if co == { } then lib.setFunctionArgs (a: v a // kk) (lib.filterAttrs advertised rest // { config = true; })
      else if rest == { } then (let m = v co; in if lib.isFunction m then lib.setFunctionArgs (a: m a // kk) (lib.functionArgs m // { config = true; }) else m // kk)
      else lib.setFunctionArgs (a: v (a // co) // kk) (rest // { config = true; });
    kv = bound; in {
    "user" = { user, ... }@c: { ${k} = kv c; };
    "user?" = { user ? null, ... }@c: { ${k} = kv c; };
    "host" = { host, ... }@c: { ${k} = kv c; };
    "host,user" = { host, user, ... }@c: { ${k} = kv c; };
    "host,user?" = { host, user ? null, ... }@c: { ${k} = kv c; };
    "host?" = { host ? null, ... }@c: { ${k} = kv c; };
    "host?,user" = { host ? null, user, ... }@c: { ${k} = kv c; };
    "host?,user?" = { host ? null, user ? null, ... }@c: { ${k} = kv c; };
    "home" = { home, ... }@c: { ${k} = kv c; };
    "home,user" = { home, user, ... }@c: { ${k} = kv c; };
    "home,user?" = { home, user ? null, ... }@c: { ${k} = kv c; };
    "home,host" = { home, host, ... }@c: { ${k} = kv c; };
    "home,host,user" = { home, host, user, ... }@c: { ${k} = kv c; };
    "home,host,user?" = { home, host, user ? null, ... }@c: { ${k} = kv c; };
    "home,host?" = { home, host ? null, ... }@c: { ${k} = kv c; };
    "home,host?,user" = { home, host ? null, user, ... }@c: { ${k} = kv c; };
    "home,host?,user?" = { home, host ? null, user ? null, ... }@c: { ${k} = kv c; };
    "home?" = { home ? null, ... }@c: { ${k} = kv c; };
    "home?,user" = { home ? null, user, ... }@c: { ${k} = kv c; };
    "home?,user?" = { home ? null, user ? null, ... }@c: { ${k} = kv c; };
    "home?,host" = { home ? null, host, ... }@c: { ${k} = kv c; };
    "home?,host,user" = { home ? null, host, user, ... }@c: { ${k} = kv c; };
    "home?,host,user?" = { home ? null, host, user ? null, ... }@c: { ${k} = kv c; };
    "home?,host?" = { home ? null, host ? null, ... }@c: { ${k} = kv c; };
    "home?,host?,user" = { home ? null, host ? null, user, ... }@c: { ${k} = kv c; };
    "home?,host?,user?" = { home ? null, host ? null, user ? null, ... }@c: { ${k} = kv c; };
  }.${builtins.concatStringsSep "," (map (f: if fa.${f} then "${f}?" else f) dfs)};
  # PART boundary
  # v1 wrap-classes.nix:80-94 (unwrapped arm): a top-level class value with no Den formal advertises only its
  # non-defaulted formals, so an unprovided defaulted formal takes its default. `config = true` keeps it a module
  # function of cnf.moduleArgs (gen-aspects types.nix:347). Den v1's quirk (pkgs shadowing) is kept: the parity arm.
  denMod = denModFor D;
  denModFor = d: m: if builtins.isFunction m && !(builtins.any (k: builtins.elem k d) (builtins.attrNames (builtins.functionArgs m)))
    then lib.setFunctionArgs m (lib.filterAttrs advertised (builtins.functionArgs m) // { config = true; }) else m;
  # qk3: a declared channel is always bound in its scope (v1 class-module.nix:276-335 pre-applies attribute arguments;
  # its value is [ ] when nothing contributes), so a defaulted channel formal is advertised and its default never applies
  advertised = n: hasDefault: !hasDefault || builtins.elem n channelNames;
  # PART entity
  # v1 entities/host.nix:66-148 and entities/home.nix:229-275 defaults; a home always carries pkgs (legacyPackages.<system>).
  hostRec = sys: name: decl: let class = decl.class or (if lib.hasSuffix "darwin" sys then "darwin" else "nixos"); in {
    kind = "host"; inherit name class; system = sys;
    instantiate = decl.instantiate or { nixos = throw "nixosSystem not in this probe"; }.${class};
    intoAttr = decl.intoAttr or { nixos = [ "nixosConfigurations" name ]; darwin = [ "darwinConfigurations" name ]; }.${class};
    settings = hostSettings [ "den" "hosts" sys name "settings" ] (decl.settings or [ ]);
  } // lib.optionalAttrs (decl ? pkgs) { inherit (decl) pkgs; };
  homeRec = sys: name: decl: let class = decl.class or "homeManager"; in {
    kind = "home"; inherit name class; system = sys;
    instantiate = decl.instantiate or { homeManager = if hmLib != null then hmInstantiate else throw "homeManagerConfiguration not in this probe"; }.${class};
    intoAttr = decl.intoAttr or { homeManager = [ "homeConfigurations" name ]; }.${class};
    pkgs = decl.pkgs or (pkgsFor sys);
    userName = builtins.head (lib.splitString "@" name);
    hostName = let p = lib.splitString "@" name; in if builtins.length p > 1 then builtins.elemAt p 1 else null;
  };
  # IDENTITY ARMS (shared): declared fields ride on the record; a field may not take a name the record owns.
  withFields = p: r: f: let clash = builtins.attrNames (builtins.intersectAttrs r f); in
    if clash != [ ] then throw "den: ${p}: declared field(s) ${builtins.concatStringsSep ", " clash} are owned by Den and cannot be declared" else r // f;
  # STRUCTURAL IDENTITY: the coordinate is the record's { kind system name }; keyOf is an injective encoding of it
  # (segments percent-escaped), a map key only, never parsed. One declaration per coordinate; no field is compared.
  esc = s: builtins.replaceStrings [ "%" "/" ] [ "%25" "%2F" ] s;
  keyOf = c: "${esc c.kind}/${esc c.system}/${esc c.name}";
  declsOf = kind: mk: decls: lib.concatMap (sys: map (n: let d = decls.${sys}.${n}; c = { inherit kind; system = sys; name = n; }; in
    if builtins.isList d then throw "den: ${kind} `${n}` on ${sys}: one declaration per entity; its definitions merge through the module system"
    else { k = keyOf c; r = withFields "${kind} `${n}` on ${sys}" (mk sys n d) (d.fields or { }); }) (builtins.attrNames decls.${sys})) (builtins.attrNames decls);
  declared = declsOf "host" hostRec hostsDecl ++ declsOf "home" homeRec (homesDecl outputs);
  # the encoding is injective and attrset keys are unique per (kind, system, name), so no two declarations share a key
  entities = lib.listToAttrs (map (d: lib.nameValuePair d.k d.r) declared);
  nodeKey = n: let k = if builtins.isAttrs n then keyOf n else n; in
    if entities ? ${k} then k else throw "den: forward names no declared entity (${builtins.toJSON n})";
  forwardsDeclK = map (f: f // { node = nodeKey f.node; }) forwardsDecl;
  ents = builtins.attrNames entities;
  # PART root
  D = [ "host" "home" "user" ];
  cnf0 = {
    nodeKinds = D;
    keySemantics = lib.genAttrs classNames (_: { category = "class"; }) // settingsFacet // channelSem;
    moduleArgs = { config = true; pkgs = true; lib = true; options = true; modulesPath = true; } // parentArgs // lib.genAttrs channelNames (_: true);
    aspectModules = [ (R.lambdasMount "lambdas") ];
  };
  load = R.defunctionalize { cnf = cnf0; declared = D; key = "den:custom-class"; lambdasPath = [ "lambdas" ]; aspectPaths = [ [ "aspects" ] ]; };
  cfg = (M.evalModuleTree { } ([
    { options.aspects = (A.mkAspectSchema cnf0).mkAspectOption { }; }
    { options.lambdas = R.lambdas; }
    { options.hosts = M.mkOption { type = M.types.attrsOf M.types.raw; default = { }; };
      config.hosts = lib.genAttrs (ents ++ mems) (e: { aspects = membersOf e; }); }
    (load { aspects = lowered // anchors; })
  ] ++ lib.optionals (policiesDecl != { }) [
    { options.policies = M.mkOption { type = M.types.lazyAttrsOf M.types.raw; default = { }; }; }
    (loadP { policies = policiesDecl; })
  ])).config;
  cnf = cnf0 // { ref = R.mkApply { lambdas = cfg.lambdas; cnf = cnf0; declared = D; }; };
  fwd = Dl.forward { inherit routes; } terminals projected;
  realized = Dl.realize { inherit extraModules; } terminals fwd.projected;
  # PART scope
  entId = e: H "den-occ" [ "identifier" ] (_: e);
  # F5: a member reaches gen-aspects as its graphFacts node id, read through the published key -> id relation
  # (gen-aspects facts.nix nodeIdOf; path.nix escapes a "/" in a segment), never as the raw aspect key
  facts = A.graphFacts cnf cfg.aspects;
  memberIds = e: map (k: facts.nodeIdOf.${k}) (membersOf e);
  instances = A.instancesFor cnf cfg.aspects {
    suppliers = lib.listToAttrs (map (e: { name = entId e; value.${entities.${e}.kind} = entities.${e}; }) ents)
      // lib.mapAttrs' (m: r: lib.nameValuePair (entId m) { user = r.record // { classes = userClasses r; host = entities.${r.host}; }; }) memberships
      // homeUserSuppliers;
    containment = lib.listToAttrs (map (e: { name = e; value = { parent = null; key = entities.${e}.kind; identity = entId e; marked = false; bindings = { }; }; }) ents)
      // lib.mapAttrs (m: r: { parent = r.host; key = "user"; identity = entId m; marked = false; bindings = { }; }) memberships // homeUserContainment;
  } (lib.genAttrs ents (e: { sources = { ${entities.${e}.kind} = entId e; } // homeUserSource e; members = memberIds e; })
    // lib.mapAttrs (m: r: { sources = { host = entId r.host; user = entId m; }; members = memberIds m; }) memberships);
  # PART delivery
  receives = e: classes.${entities.${e}.class}.receivesOs or false;
  forwardedAt = e: map (f: f.fromClass) (builtins.filter (f: f.node == e) forwardsDeclK);
  deliveryClasses = lib.genAttrs ents (e: lib.genAttrs (builtins.filter (k: k != entities.${e}.class && !(k == "os" && receives e)
    && !(builtins.elem k (forwardedAt e))) classNames) (k: "sink:${k}") // (ord.ownClassMap e entities.${e}.class).${e});
  projected = Dl.project { selectNodes = v: v.hosts; deliveryClasses = deliveryClasses // memberClasses; inherit instances; } cnf cfg;
  osRoutes = map (e: { into = { class = entities.${e}.class; node = e; }; route = { name = "os"; producer = "den"; site = "os-to-host";
    order = [ 1 ]; from = { class = "os"; node = e; select = "declared"; }; recipe.importsAt = [ ]; }; }) (builtins.filter receives ents);
  routes = lib.foldl' (acc: l: lib.recursiveUpdate acc { ${l.into.class}.${l.into.node} = (acc.${l.into.class}.${l.into.node} or [ ]) ++ [ l.route ]; })
    { } (osRoutes ++ map (f: f.lowered) fwds ++ memberRoutes ++ ownRoutes ++ accountRoutes);
  # PART forward
  # v1 forward.nix:14-33: intoClass/intoPath from the call, else the class's forwardTo, else throw.
  # v1 route.nix nestPlain: a non-empty static path is evaluated with the RECEIVER's args, then set at the path.
  fwds = map (f: let
    ft = classes.${f.fromClass}.forwardTo or null;
    intoClass = f.intoClass or (if ft != null then ft.class else throw "forward: no intoClass for fromClass=${f.fromClass}");
    intoPath = f.intoPath or (if ft != null then ft.path or [ ] else [ ]);
    key = "${f.fromClass}>${intoClass}";
  in {
    inherit intoClass intoPath key; inherit (f) node;
    lowered = { into = { class = intoClass; node = f.node; }; route = { name = "fwd:${key}"; producer = "den"; site = "forward"; order = [ 2 ];
      from = { class = f.fromClass; node = f.node; select = "declared"; }; recipe.importsAt = if intoPath == [ ] then [ ] else [ "den" "fwd" key ]; }; };
  }) forwardsDeclK;
  nestAdapter = key: intoPath: args@{ config, ... }: {
    options.den.fwd.${key} = lib.mkOption { type = lib.types.deferredModule; default = { }; };
    options.den.fwdValue.${key} = lib.mkOption { default = { }; type = lib.types.submoduleWith { specialArgs = args;
      modules = [ { config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; } config.den.fwd.${key} ]; }; };
    config = lib.setAttrByPath intoPath (removeAttrs config.den.fwdValue.${key} [ "_module" "warnings" "assertions" ]);
  };
  extraModules = lib.zipAttrsWith (_: lib.zipAttrsWith (_: lib.concatLists)) (map (f: { ${f.intoClass}.${f.node} = [ (nestAdapter f.key f.intoPath) ]; })
    (builtins.filter (f: f.intoPath != [ ]) fwds) ++ hmHostModules ++ accountModules ++ channelModules ++ hmChannelModules);
  # PART terminal
  anchors = lib.genAttrs' (lib.unique (map (e: entities.${e}.class) ents)) (c: lib.nameValuePair "den:anchor:${c}" { ${c}.imports = [ ]; });
  # a member is named by its local key, gen-aspects' one rendering of its path (pathKey: "/" and "%" escaped in a segment)
  membersOf = e: map (k: A.pathKey [ k ]) (if memberships ? ${e} then lib.optional (aspects ? ${memberships.${e}.name}) memberships.${e}.name
    else let n = aspectNameOf e; in [ "den:anchor:${entities.${e}.class}" ]
    ++ (if aspects ? ${n} then [ n ] else lib.warn "den.aspects.${n} not defined — entity gets empty aspect" [ ]));
  # v1 mkInstantiateArgs (resolve.nix:490-497): pkgs when the record carries it, else v1's hostPlatform module
  instArgs = s: a:
    if s ? pkgs then { inherit (s) pkgs; inherit (a) modules; }
    else { modules = a.modules ++ lib.optional (s ? system && s.system != null) { nixpkgs.hostPlatform = lib.mkDefault s.system; }; };
  terminalWith = instOf: class: args: terminalOf (B.crossing.mkHostedTerminal {
    evaluator = a: instOf args.name (instArgs entities.${args.name} a);
    locateConfig = a: a.config; inherit class;
  }) args;
  terminalFor = terminalWith (e: entities.${e}.instantiate);
  terminals = lib.genAttrs (lib.unique (map (e: entities.${e}.class) ents)) terminalFor // lib.genAttrs (map (k: "sink:${k}") classNames) (_: _: null);
  # v1's default home instantiate (entities/home.nix): home-manager's homeManagerConfiguration. instArgs hands it
  # { pkgs; modules } only, so gen-bind's `nodes` specialArg never crosses (STANDALONE-HOME gap 1).
  hmInstantiate = { pkgs, modules }: hmLib.homeManagerConfiguration { inherit pkgs modules; };
  # PART outputs
  # v1 edges/instantiate.nix:40-91: same output path on different systems -> name@system; on one system -> keep last, warn.
  descriptors = lib.concatMap (e: lib.optional (entities.${e}.intoAttr != [ ]) { path = entities.${e}.intoAttr; inherit (entities.${e}) system; inherit e; own = true; }) ents
    ++ builtins.filter (d: d.path != [ ]) policyDescriptors;
  # Den PR #921 (2883a77a) disambiguate: groups by the path's SEGMENTS; mixed systems -> name@system; one system ->
  # keep the last (v1 name order) with v1's warning; then each FINAL path once: distinct entities there are refused.
  pathStr = p: builtins.concatStringsSep "." p;
  listOf = xs: if builtins.length xs <= 2 then builtins.concatStringsSep " and " xs
    else "${builtins.concatStringsSep ", " (lib.init xs)} and ${lib.last xs}";
  disambiguate = ds: let
    named = lib.concatLists (lib.mapAttrsToList (_: es:
      if builtins.length es <= 1 then es
      else if builtins.length (lib.unique (map (d: d.system) es)) > 1 then
        map (d: d // { path = lib.init d.path ++ [ "${lib.last d.path}@${d.system}" ]; }) es
      else let k = keepOf es; in [ (lib.warn (keepLast k) k) ])
      (lib.groupBy (d: builtins.toJSON d.path) ds));
    label = d: "${entities.${d.e}.kind} `${entities.${d.e}.name}`";
    # #921 keptAt (edges/instantiate.nix): one final path; distinct entities refused; repeats of one entity keep the
    # last with the same warning; a spec with no entity (a policy's custom spec) is left as it was
    # K1 (F1 drop form): a re-instantiation of an entity whose OWN spec is in the group is removed before #921's keep-last
    domIn = es: d: !(d.own or false) && d ? e && builtins.any (o: (o.own or false) && o.e == d.e) es;
    keepOf = es: lib.last (builtins.filter (d: !(domIn es d)) es);
    keptAt = xs: let withId = builtins.filter (x: x.d ? e) xs; ids = lib.unique (map (x: x.d.e) withId); last = lib.last withId;
      keep = let l = last; o = builtins.filter (x: x.d.own or false) withId; in if o != [ ] then lib.last o else l; in
      if builtins.length xs <= 1 then xs
      else if builtins.length ids > 1 then
        throw "den: ${listOf (builtins.sort (a: b: a < b) (lib.unique (map (x: label x.d) withId)))} publish the same output flake.${pathStr last.d.path}, so their configurations would be merged; give all but one of them their own intoAttr"
      else lib.warnIf (builtins.length withId > 1) (keepLast keep.d) (builtins.filter (x: !(x.d ? e) || x.i == keep.i) xs);
  in map (x: x.d) (lib.concatLists (lib.mapAttrsToList (_: keptAt) (lib.groupBy (x: builtins.toJSON x.d.path) (lib.imap0 (i: d: { inherit i d; }) named))));
  keepLast = d: "den: multiple instantiate specs target flake.${pathStr d.path} on ${if d.system != null then d.system else "unknown"}; keeping last";
  valueOf = d: if d ? custom then d.custom.instantiate (instArgs d.custom { modules = scopeContent d.scope (d.custom.class or "nixos"); })
    else (if d ? inst then realizeWith d.inst else realized).${entities.${d.e}.class}.${d.e};
  # a policy's instantiate override realizes the entity's own delivered content through the same terminal constructor
  realizeWith = inst: Dl.realize { inherit extraModules; } (terminals // lib.genAttrs (lib.unique (map (e: entities.${e}.class) ents))
    (terminalWith (_: inst))) fwd.projected;
  outputs = lib.foldl' lib.recursiveUpdate { } (map (d: lib.setAttrByPath d.path (valueOf d)) (disambiguate descriptors));
  # PART feed
  # f1c: a scope's class-k content is the class-k content of every node it contains (the system's entities, each
  # followed by its membership receivers), each bound in its own node's context. A class-k entity contributes what
  # its own terminal receives; any other node contributes its own class-k definitions, which no terminal at that node
  # realizes (a sink, or a member's own key) but the scope's class-k terminal does. Both are read at gen-delivery
  # realize's `modules` contract, through a terminal whose evaluator returns that list.
  bodyTerminal = class: terminalOf (B.crossing.mkHostedTerminal { evaluator = a: a.modules; locateConfig = null; inherit class; });
  delivered = Dl.realize { inherit extraModules; } (terminals // lib.genAttrs (lib.unique (map (e: entities.${e}.class) ents)) bodyTerminal) fwd.projected;
  keysAt = deliveryClasses // memberClasses;
  ownContent = Dl.realize { } (lib.genAttrs (lib.unique (classNames ++ lib.concatMap builtins.attrValues (builtins.attrValues keysAt))) bodyTerminal) projected;
  contentAt = class: n: if entities ? ${n} && entities.${n}.class == class then delivered.${class}.${n} or [ ]
    else ownContent.${keysAt.${n}.${class} or class}.${n} or [ ];
  scopeContent = sys: class: lib.concatMap (e: lib.concatMap (contentAt class) ([ e ] ++ builtins.filter (m: memberships.${m}.host == e) receivers))
    (builtins.filter (e: entities.${e}.system == sys) ents);
  # PART policy
  # den.policies.<name> = { system, ... }: [ (policy.instantiate spec) ... ]. Each closure crosses gen-rules' rule door
  # (defunctionalize rulePaths: a door clause `ref r`, the closure registered under r); the clauses are ONE gen-program
  # body, fired per declared system through groundInstances with mkApply as the door. A fired `realize` names an
  # entity by its coordinate { kind system name } (other fields override the record) or is a custom spec.
  policyContract = { emits = [ "instantiate" ]; binds = [ ]; suppresses = [ ]; terminals = [ { ctor = "realize"; at = [ "target" "instantiate" ]; } ]; };
  # one row per fired system; its source is the Den mint (entId), the same value in the plan, the firing and the terminal
  policySystems = lib.unique (map (e: entities.${e}.system) ents);
  policyRow = sys: { context.system = sys; sources.system = entId "system/${sys}"; };
  policyDoor = R.mkApply { lambdas = cfg.lambdas; cnf = cnf0; declared = [ "system" ]; plan = { body = policyBody; at = map policyRow policySystems; }; };
  # the terminal: the slot id applied with the terminal's own args at the firing row's context and sources
  callSlot = sys: slot: args: let row = policyRow sys; r = policyDoor { id = slot.id; inherit (row) context sources; inherit args; }; in
    if r ? left then throw "${r.left.code}: ${r.left.witness.message}" else r.right.output;
  loadP = R.defunctionalize { cnf = cnf0; declared = [ "system" ]; key = "den:policies"; lambdasPath = [ "lambdas" ];
    rulePaths = [ { path = [ "policies" ]; contract = policyContract; } ]; };
  policyBody = let b = P.admit { name = "den:policies"; declared = [ "system" ]; clauses = map (n: cfg.policies.${n}) (builtins.attrNames cfg.policies); }; in
    if b.refused then throw "den: den.policies: ${b.message}" else b;
  fired = sys: let row = policyRow sys; f = P.groundInstances { door = policyDoor; inherit (row) sources; } row.context policyBody; in if builtins.isList f then f else throw "den: den.policies on ${sys}: ${f.message or (builtins.toJSON f)}";
  # f1c: a custom spec carries the system whose firing produced it (its scope)
  specOf = sys: t: if !(t ? kind) then { path = t.intoAttr or [ ]; system = t.system or null; scope = sys;
    custom = t // lib.optionalAttrs (t ? instantiate) { instantiate = callSlot sys t.instantiate; }; } else
    let k = keyOf t; en = entities.${k} or (throw "den: policy.instantiate names no declared entity (${builtins.toJSON { inherit (t) kind system name; }})"); in
    { path = t.intoAttr or en.intoAttr; inherit (en) system; e = k; } // lib.optionalAttrs (t ? instantiate) { inst = callSlot sys t.instantiate; };
  policyDescriptors = if policiesDecl == { } then [ ] else
    lib.concatMap (sys: map (d: specOf sys d.target) (builtins.filter (d: d.ctor == "realize") (fired sys))) policySystems;
  policy.instantiate = spec: { ctor = "realize"; target = spec; };
  # PART membership
  # a host declaration's users.<u>: one membership node per (host, user), contained in the host
  memberships = lib.listToAttrs (lib.concatMap (sys: lib.concatMap (h: let d = hostsDecl.${sys}.${h}; in
    lib.imap0 (i: u: lib.nameValuePair "user/${esc sys}/${esc h}/${esc u}" { name = u; index = builtins.length (builtins.attrNames d.users) - 1 - i; host = keyOf { kind = "host"; system = sys; name = h; };
      record = userRecord [ "den" "hosts" sys h "users" u ] u [ (sited "<den.hosts>" d.users.${u}) ] // { name = u; }; }) (builtins.attrNames (d.users or { })))
    (builtins.attrNames hostsDecl.${sys})) (builtins.attrNames hostsDecl));
  mems = builtins.attrNames memberships;
  # A2 receiver nodes: only a member whose classes include homeManager (v1 user.classes, default [ homeManager ]) is one
  receivers = builtins.filter (m: builtins.elem "homeManager" (userClasses memberships.${m})) mems;
  # v1 user.classes (entities/host.nix:168), default [ homeManager ]
  userClasses = r: r.record.classes or [ "homeManager" ];
  # F1 arm (i), f1d: Den declares the field the core itself defines, always, and its declaration states the default:
  # the record's name, as v1's strOpt "user account name" config.name. `name` is the record's module argument.
  denUserBase = { name, ... }: { _file = __curPos.file; options.userName = M.mkOption { type = M.types.str; default = name; }; };
  # f1p: the record evaluates at its coordinate's option path, and each module names its declaration site; EVERY module
  # of the record is wrapped the same way (the base and the schema included), so their relative order is unchanged
  userRecord = loc: u: defs: (M.evalModuleTree { specialArgs.name = u; prefix = loc; }
    ([ (sited "<den.userBase>" denUserBase) (sited "<den.schema.user>" userSchema) ]
      ++ map (sited "<den.users registry delivery>") (lib.toList (usersDecl.${u} or [ ])) ++ defs)).config;
  sited = file: m: { _file = file; imports = [ m ]; };
  # C8 over receivers: the receiver's homeManager is keyed to the internal own key and forwarded into the host's
  # home-manager.users.<userName> one occurrence at a time in pre-order, after own [0 j], os [1] and forwards [2].
  # f1h: the import path is the record's effective userName (v1's placement); the route stays the membership's. Its
  # order index runs over descending membership names (v1's order where members share one userName).
  memberClasses = lib.genAttrs mems (m: lib.genAttrs (builtins.filter (k: k != "user") classNames) (k: "sink:${k}")
    // lib.optionalAttrs (builtins.elem m receivers) (ord.ownClassMap m "homeManager").${m});
  memberRoutes = builtins.concatMap (m: let r = memberships.${m}; in map (route: { into = { class = entities.${r.host}.class; node = r.host; }; inherit route; })
    (ord.orderedRoutesAt { order = [ 3 r.index ]; importsAt = [ "home-manager" "users" r.record.userName ]; name = "hm-${r.name}"; site = "membership"; }
      projected m "homeManager" (membersOf m))) receivers;
  hmHostModules = lib.optionals (hmNixosModule != null) (map (h: { ${entities.${h}.class}.${h} = [ hmNixosModule ]; })
    (lib.unique (map (m: memberships.${m}.host) receivers)));
  # ARM A: a home binds `home` and a home-scoped user (v1 userCtx: the registry's definitions alone)
  homeUserKey = e: "homeuser/${e}";
  homeEnts = builtins.filter (e: entities.${e}.kind == "home") ents;
  homeUserSuppliers = lib.listToAttrs (map (e: lib.nameValuePair (entId (homeUserKey e)) { user = userRecord [ "den" "users" entities.${e}.userName ] entities.${e}.userName [ ]
    // { name = entities.${e}.userName; classes = [ entities.${e}.class ]; host = entities.${e}.hostName; }; }) homeEnts);
  homeUserContainment = lib.listToAttrs (map (e: lib.nameValuePair (homeUserKey e) { parent = e; key = "user"; identity = entId (homeUserKey e);
    marked = false; bindings = { }; }) homeEnts);
  homeUserSource = e: lib.optionalAttrs (entities.${e}.kind == "home") { user = entId (homeUserKey e); };
  aspectNameOf = e: entities.${e}.userName or entities.${e}.name;
  # PART order
  # C8 arm (a), always on: an entity's own class keyed to an INTERNAL key (ownKey) and forwarded back in v1's
  # pre-order; the walk roots are membersOf e, so the contentless anchor is walked as a root (condition 1);
  # own routes [0 j] precede os [1], forwards [2] and members [3 i] (condition 2).
  ord = orderFor { inherit A Dl graph cnf cfg instances facts; taken = classNames; };
  ownRoutes = builtins.concatMap (e: map (route: { into = { class = entities.${e}.class; node = e; }; inherit route; })
    (ord.orderedRoutes projected e entities.${e}.class (membersOf e))) ents;
  # Den v1's class-list order (ORDER.md arm A): the node's own class keyed to a terminal-less `<class>Own`, then
  # forwarded back one occurrence at a time in gen-graph expandPreorder's first-occurrence pre-order from the node's
  # root aspect. Generic over (node, class); a parametric root resolves to its instance(s) at the node (order-fullhost).
  orderFor =
    { A, Dl, graph, cnf, cfg, instances, taken ? [ ], facts ? A.graphFacts cnf cfg.aspects }:
    let
      # INTERNAL own-class key: fresh against every declared class (never a class, never realized)
      ownKey = class: let go = k: if builtins.elem k taken then go "${k}'" else k; in go "den:own:${class}";
      sitesOf = A.includeSitesOfInstance cnf cfg.aspects instances;
      nameOfId = builtins.listToAttrs (
        map (n: {
          name = facts.nodeIdOf.${n};
          value = n;
        }) (builtins.attrNames facts.nodeIdOf)
      );
      # a declaration's or instance's children, a parametric child resolved to its instance(s) at the node
      childrenAt =
        node:
        let
          resolveChild =
            parent: c:
            let
              n = nameOfId.${c} or null;
              nested = if parent != null then instances.nestedAt.${node}.${parent} or { } else { };
              reach = instances.reaches.${node} or { };
            in
            if n != null && nested ? ${n} then
              nested.${n}
            else if n != null && reach ? ${n} then
              reach.${n}
            else
              [ c ];
        in
        x:
        if instances.vertices ? ${x} then
          builtins.concatMap (resolveChild x) (
            builtins.concatMap (st: if st.kind == "local" then [ st.target ] else [ ]) (sitesOf x)
          )
        else
          builtins.concatMap (resolveChild null) (facts.includesOf.${x} or [ ]);
      # v1's order: first-occurrence pre-order from the node's root aspect (gen-graph expandPreorder)
      preorderAt =
        node: root:
        (graph.expandPreorder { } {
          # a parametric root (a receiver's `fan`) resolves to its instance(s) at the node, as a child does
          roots = (instances.reaches.${node} or { }).${root} or [ facts.nodeIdOf.${root} ];
          key = x: x;
          edges = childrenAt node;
        }).nodes;
      # the class's own list keyed apart, then forwarded back one occurrence at a time in that order
      ownClassMap = node: class: { ${node}.${class} = ownKey class; };
      orderedRoutes = orderedRoutesAt { };
      # the same forwarding at an order prefix and an import path (a membership receiver: [ 3 i ], home-manager.users.<u>)
      orderedRoutesAt =
        { order ? [ 0 ], importsAt ? [ ], name ? "own", site ? "own" }:
        projected: node: class: root:
        let
          cell = projected.occurrenceIds.${node}.${ownKey class} or [ ];
          seq = builtins.filter (x: builtins.elem x cell) (lib.unique (builtins.concatMap (preorderAt node) (lib.toList root)));
        in
        builtins.genList (j: {
          name = "${name}-${toString j}";
          producer = "den-order";
          inherit site;
          order = order ++ [ j ];
          from = {
            class = ownKey class;
            inherit node;
            select.occurrence = {
              inherit node;
              class = ownKey class;
              id = builtins.elemAt seq j;
            };
          };
          recipe.importsAt = importsAt;
        }) (builtins.length seq);
    in
    {
      inherit ownClassMap orderedRoutes orderedRoutesAt preorderAt childrenAt;
    };
  # PART public
  # PUBLIC SPELLING (identity follow-up 8.3): the node key a user reads is v1's registry name; `@system` only where one name is declared
  # on several systems within one kind (v1's output rule). The coordinate stays the internal key. A spelling shared by two coordinates
  # is refused, never merged.
  publicName = e: let s = entities.${e}; same = builtins.filter (x: entities.${x}.kind == s.kind && entities.${x}.name == s.name) ents;
    in if builtins.length same > 1 then "${s.name}@${s.system}" else s.name;
  # PRESENTATION: the one table from an internal key to its public spelling; every public surface reads it, and no
  # public surface spells an internal key. A membership is spelled <host>/<user> [OPEN]
  presentation = lib.listToAttrs (map (e: lib.nameValuePair e (publicName e)) ents)
    // lib.mapAttrs (m: r: "${publicName r.host}/${r.name}") memberships;
  publicOf = presentation;
  publicRealized = builtins.mapAttrs (cls: nodes: let ks = builtins.attrNames nodes; ps = map (e: publicOf.${e}) ks; in
    if builtins.length (lib.unique ps) != builtins.length ps then
      throw "den: realized.${cls}: public names collide (${builtins.concatStringsSep ", " (lib.unique (builtins.filter (p: lib.count (q: q == p) ps > 1) ps))})"
    else lib.listToAttrs (map (e: lib.nameValuePair publicOf.${e} nodes.${e}) ks)) (lib.filterAttrs (cls: _: !(lib.hasPrefix "sink:" cls)) realized);
  # PART account
  # v1 batteries/os-user.nix:41-67, den.policies.user-to-host in den.default: in every user scope with a host (never at a
  # standalone home, :54), the user's `user` class reaches the host class at users.users.<userName>, evaluated with the
  # host's module args plus osConfig (:63; route.nix nestWithAdaptArgs :84-106: one evaluation over every user-class
  # module, nestingFreeformType :71). The path is always defined, so a member with no user-class content still gets
  # users.users.<userName> = { } (v1's ensureEntry, route.nix:288 and :941-945; home-manager reads that entry).
  # Natively a forward: the member node's `user` class (kept on its own key, memberClasses) is routed into the
  # host's den.fwd.<key>, and the host's nest module sets the path, as fwds/nestAdapter do for a declared forward.
  accountKey = m: "user@${m}";
  accountRoutes = map (m: let r = memberships.${m}; in { into = { class = entities.${r.host}.class; node = r.host; };
    route = { name = "user-${r.name}"; producer = "den"; site = "user-to-host"; order = [ 4 r.index ];
      from = { class = "user"; node = m; select = "declared"; }; recipe.importsAt = [ "den" "fwd" (accountKey m) ]; }; }) mems;
  accountModules = map (m: let r = memberships.${m}; in { ${entities.${r.host}.class}.${r.host} = [ (userAdapter (accountKey m) [ "users" "users" r.record.userName ] m) ]; }) mems;
  # v1 route.nix:46-71 mergeableType: attrsets merge, lists concatenate, equal values collapse, other values refused
  mergeable = mergeableAt (l: l);
  mergeableAt = rel: lib.mkOptionType { name = "mergeable"; description = "auto-merged value (attrsets merge, lists concatenate, scalars must agree)";
    merge = loc: defs: let values = map (d: d.value) defs; first = builtins.head values; in
      if builtins.length defs == 1 then first
      else if builtins.all builtins.isList values then builtins.concatLists values
      else if builtins.all (v: builtins.isAttrs v && !(lib.isDerivation v)) values then (lib.types.lazyAttrsOf (mergeableAt rel)).merge loc defs
      else if builtins.all (v: v == first) values then first
      else throw "den: the option `${lib.showOption (rel loc)}' has conflicting definitions from multiple aspects"; };
  # qk2: the membership's own channel values, in the membership's own evaluation (they shadow the host's)
  userAdapter = key: intoPath: m: args@{ config, ... }: {
    options.den.fwd.${key} = lib.mkOption { type = lib.types.deferredModule; default = { }; };
    options.den.fwdValue.${key} = lib.mkOption { default = { }; type = lib.types.submoduleWith {
      specialArgs = let a = args // (config._module.args or { }); in a // channelArgs m (removeAttrs a channelNames) // { osConfig = config; };
      modules = [ { config._module.freeformType = lib.types.lazyAttrsOf (mergeableAt (l: intoPath ++ lib.drop 3 l)); } config.den.fwd.${key} ]; }; };
    _file = "user@${memberships.${m}.name}";
    config = lib.setAttrByPath intoPath (removeAttrs config.den.fwdValue.${key} [ "_module" "warnings" "assertions" ]);
  };
  # PART battery
  # v1 batteries/user-aspects.nix:50-72 (the explicit opt-in of the end state; the transition default :74-98 is not
  # carried): a host that includes it accepts its members' whole host-class output. Natively an ordinary parametric
  # aspect: at the host it fans over the host's members (the `user` coordinates the host contains) and includes each
  # member's own aspect there, so the host's existing own-class and os routes carry that content. `host` is required,
  # so it does not fire at a standalone home (v1 :83-84); `users` narrows it to the named members (v1's functor form).
  # A plain member aspect is not an instance, so an include of it would resolve its parametric includes at the host over
  # every member; the battery's instance therefore IS that member's (lowered) aspect, whose includes are then children of
  # an instance bound to that member. A parametric member aspect is included by name: gen-aspects instantiates it there.
  # v1 batteries/define-user.nix: the account (name, home, isNormalUser on NixOS; :27-60, only on a nixos or darwin
  # host, never at a standalone home) and HM's identity (home.username, home.homeDirectory; :73-76 in a user scope,
  # :79-87 at a standalone home). Natively an ordinary aspect. Its `{ host, user }` part states the account in the
  # vocabulary of the scope it is evaluated in: in the user's scope (included by the user's aspect) the `user` class,
  # which the user-to-host route carries to the host (v1's provide to the host receiver), and in the host's scope
  # (included by the host's aspect, the fan over its members) the host's class at users.users.<userName>. Each scope
  # realizes only its own: a user scope's host class and a host scope's `user` class are the end state's sinks. Its
  # `{ home }` part fires only at a standalone home.
  lowered = lowerClassClosures (withBatteries aspects);
  userAspectsFor = users: { host, user, ... }:
    if !(aspects ? ${user.name} && (users == null || builtins.elem user.name users)) then { }
    else if builtins.isAttrs lowered.${user.name} then lowered.${user.name}
    else { includes = [ user.name ]; };
  homeDirOf = system: u: if lib.hasSuffix "darwin" system then "/Users/${u}" else "/home/${u}";
  batteryAspects = {
    "den:batteries:define-user" = { includes = [ "den:batteries:define-user:user" "den:batteries:define-user:home" ]; };
    "den:batteries:define-user:user" = { host, user, ... }: let
      account = { name = user.userName; home = homeDirOf host.system user.userName; } // lib.optionalAttrs (host.class == "nixos") { isNormalUser = true; };
    in {
      homeManager = { home.username = user.userName; home.homeDirectory = homeDirOf host.system user.userName; };
    } // lib.optionalAttrs (builtins.elem host.class [ "nixos" "darwin" ]) { user = account; ${host.class}.users.users.${user.userName} = account; };
    "den:batteries:define-user:home" = { home, ... }: {
      homeManager = { home.username = home.userName; home.homeDirectory = homeDirOf home.system home.userName; };
    };
    "den:batteries:user-aspects" = userAspectsFor null;
  };
  withBatteries = a: let clash = builtins.attrNames (builtins.intersectAttrs batteryAspects a); in
    if clash != [ ] then throw "den: aspect name(s) ${builtins.concatStringsSep ", " clash} are owned by Den's batteries" else a // batteryAspects;
  batteries = { define-user = "den:batteries:define-user"; user-aspects = "den:batteries:user-aspects"; userAspects = { users }: userAspectsFor users; };
  # PART settings
  # An aspect's `settings` is a FACET (gen-aspects keySemantics): its value is the aspect's option declarations (a bare
  # attrset of options, or a module with options/config/imports; v1 _settings-type.nix reshape), carried verbatim and
  # unforced, one entry per definition, so several sites of one aspect each contribute (a configuration split across several *-settings.nix files
  # files). The module system that evaluates a host's settings merges them, refusing a twice-declared option.
  settingsFacet = if classes ? settings then throw "den: `settings` is Den's aspect settings facet and cannot name a class" else {
    settings = { category = "facet"; option = M.mkOption { description = "Aspect settings declarations"; default = null;
      type = M.mkOptionType { name = "den-settings"; description = "aspect settings declarations";
        merge = _: defs: builtins.filter (d: d.value != null) (map (d: { inherit (d) file value; }) defs); }; }; };
  };
  # The aspect tree's settings, mirrored: a node with its own declarations and the nested aspects below it that carry
  # some (v1 nodeModule). Nodes are gen-aspects' walk (flatten); a node's position is its meta.loc (A-IDENT).
  settingsTrie = lib.foldl' (t: e: insertAt t e.p e.defs) { p = [ ]; own = [ ]; children = { }; }
    (builtins.filter (e: e.defs != [ ]) (map (v: { p = v.meta.loc; defs = v.settings or [ ]; }) (builtins.attrValues (A.flatten cfg.aspects))));
  insertAt = n: p: defs: if p == [ ] then n // { own = defs; } else let h = builtins.head p; in
    n // { children = n.children // { ${h} = insertAt (n.children.${h} or { p = n.p ++ [ h ]; own = [ ]; children = { }; }) (builtins.tail p) defs; }; };
  # a definition names its aspect (the core's aspects arrive as one value, so gen-merge knows no file) and its index
  reshape = p: i: d: { _file = "den.aspects.${builtins.concatStringsSep "." p}.settings#${toString i}${if d.file == "<unknown-file>" then "" else " (${d.file})"}"; }
    // (if d.value ? options || d.value ? config || d.value ? imports then { imports = [ d.value ]; } else { options = d.value; });
  nodeModule = n: { imports = lib.imap0 (reshape n.p) n.own;
    options = builtins.mapAttrs (k: c: lib.mkOption { type = lib.types.submodule (nodeModule c); default = { }; description = "Settings under ${k}"; }) n.children; };
  # A host's settings: its declaration's `settings` definitions against the tree's type, at v1's option path
  # (den.hosts.<system>.<host>.settings). Read lazily, per option, through the host record.
  hostSettings = loc: defs: (lib.evalModules { prefix = loc; modules = [ (nodeModule settingsTrie) ] ++ map (sited "<den.hosts>") (lib.toList defs); }).config;
  # PART channel
  # A declared channel (channelsDecl.<name> = { description; type ? null; }, v1 den.attributes) is a gen-aspects
  # keySemantics CHANNEL. Its own option is a carrier keeping every definition's { file; value } verbatim and unforced
  # (v1 content-util.nix:39 "Quirks accumulate rather than merge"), so an aspect defined at several sites contributes
  # once per site. A class and a channel may not share a name (v1 options.nix:417-421); `settings` is the facet.
  channelNames = builtins.attrNames channelsDecl;
  channelSem = lib.genAttrs channelNames (n:
    if classes ? ${n} then throw "den: a class and a channel both define '${n}'; use distinct names."
    else if n == "settings" then throw "den: `settings` is Den's aspect settings facet and cannot name a channel"
    else { category = "channel"; option = M.mkOption { description = channelsDecl.${n}.description or "Den channel `${n}`";
      # qk3 (channels gate C1): the default is an EMPTY carrier, spliced by the merge, so no definition is dropped: an
      # explicit `null` is one element (v1, and the L1 contract: any non-list value is one element)
      default = { __denChannel = [ ]; };
      type = M.mkOptionType { name = "den-channel"; description = "Den channel contributions";
        # gen-merge hands a fold its definitions in reverse module order (gen-merge README "The law"); reversed, that
        # is declaration order when each site contributes ONE definition (channels gate C2). Inside a site's key-level
        # mkMerge the module system presents the parts forward, so their order is unspecified here (v1 makes no
        # order guarantee either, L1; cells `inner`, `imix`)
        merge = _: defs: { __denChannel = builtins.concatMap (d: if builtins.isAttrs d.value && d.value ? __denChannel then d.value.__denChannel
          else [ { inherit (d) file value; } ]) (lib.reverseList defs); }; }; }; });
  # qk2 SCOPES: every host entity and every membership. A scope's coordinates are what its elements are applied to.
  # Its parent is the scope that contains it: a membership's host, a host's system (v1's flake-system scope), so hosts
  # on one system are siblings.
  scopes = builtins.filter (e: entities.${e}.kind == "host") ents ++ mems;
  kindOf = s: if memberships ? ${s} then "user" else entities.${s}.kind;
  ctxAt = s: if memberships ? ${s} then (let r = memberships.${s}; h = entities.${r.host}; in
    { host = h; user = r.record // { classes = userClasses r; host = h; }; }) else { ${entities.${s}.kind} = entities.${s}; };
  parentOf = s: if memberships ? ${s} then memberships.${s}.host else "system/${entities.${s}.system}";
  # qk3 rank: v1's whole scope id, byte order (pipeline.nix mkScopeId: the sorted `k=v` pairs joined by `,`;
  # §2). Within one host it is qk2's member-name order; across hosts a membership ranks by its host first.
  # qk3 DIAGNOSTICS: the same string is the scope's coordinate in every message (`<aspect> at <scope id>`): the full
  # coordinate of the generic scope model, never a bare entity name
  scopeIdOf = s: if memberships ? ${s} then (let r = memberships.${s}; h = entities.${r.host}; in "host=${h.name},system=${h.system},user=${r.name}")
    else "host=${entities.${s}.name},system=${entities.${s}.system}";
  rankKey = scopeIdOf;
  ranked = builtins.sort (a: b: builtins.lessThan (rankKey a) (rankKey b));
  membersAt = s: if memberships ? ${s} then [ ] else ranked (builtins.filter (m: memberships.${m}.host == s) mems);
  # A scope's BLOCK: its elements in first-occurrence pre-order from its roots (the order its own
  # class content takes, orderFor); at a host, an occurrence bound to a member (formals.user) is the
  # member's, not the host's. Each element's definitions in definition order; an element reached twice contributes once.
  # The host block is the walk from the host's roots that does not pass a member-bound occurrence.
  boundToMember = x: instances.vertices ? ${x} && (instances.vertices.${x}.formals or { }) ? user;
  elementsOf = s: if memberships ? ${s} then lib.unique (builtins.concatMap (ord.preorderAt s) (membersOf s))
    else builtins.filter (x: !(boundToMember x)) (graph.expandPreorder { } {
      roots = lib.unique (builtins.concatMap (root: (instances.reaches.${s} or { }).${root} or [ facts.nodeIdOf.${root} ]) (membersOf s));
      key = x: x; edges = x: if boundToMember x then [ ] else ord.childrenAt s x; }).nodes;
  entryOf = x: if instances.vertices ? ${x} then instances.vertices.${x}.entry else facts.nodeData.${x};
  # qk3 (channels gate P3): a scope's elements are walked once, shared by every channel read there
  elementsAt = lib.genAttrs scopes elementsOf;
  contributionsOf = e: c: builtins.concatMap (x: let v = entryOf x;
      where = "${if builtins.isAttrs v && v ? name then v.name else x} at ${scopeIdOf e}"; in
    if !(builtins.isAttrs v && v ? ${c}) then [ ] else let ch = v.${c}; in
    if builtins.isAttrs ch && ch ? __denChannel then map (d: { inherit where; inherit (d) value; }) ch.__denChannel
    else [ { inherit where; value = ch; } ]) (elementsAt.${e} or (elementsOf e));
  # v1 assemble-pipes.nix: a list value contributes its elements (flattenAndExtract :17-26); a function is applied to the
  # emitting scope's Den coordinates (resolveLocalParametric :272-307) and, past those, to the reading module system's
  # args (a config-reading value; v1 defers it there, :312-335). qk3c: a channel formal is bound, lazily, to the emitting
  # scope's own value of that channel (v1 485e2e4: viewCtx = scopeCtx // localPipeData, :1540-1546, resolved with
  # allowQuirks true, :1585); a value read from another scope may not read a channel (:40-58). A value read
  # from another scope gets no module args here: one that needs them is refused by name (v1 resolves it against the
  # source's own configuration, crossResolved :179; this core does not evaluate the source for it).
  resolveValue = e: c: margs: k: let ctx = ctxAt e; toL = v: if builtins.isList v then v else [ v ]; in
    if !(builtins.isFunction k.value) then toL k.value else
    let fa = builtins.functionArgs k.value; others = attrArgsOf k; other = if others == [ ] then null else builtins.head others;
      unbound = builtins.filter (a: !fa.${a} && builtins.elem a D && !(ctx ? ${a})) (builtins.attrNames fa);
      unsupplied = builtins.filter (a: !fa.${a} && !(builtins.elem a D) && !(margs ? ${a})) (builtins.attrNames fa); in
    if other != null && (margs.__cross or false) then throw "den: den.attributes.${c} (emitted by ${k.where}) takes den.attributes.${other} as an argument. A Den attribute value can't read another Den attribute. Read both where they're consumed."
    else if unbound != [ ] then throw "den: den.attributes.${c} (emitted by ${k.where}) needs '${builtins.head unbound}', which isn't bound there"
    else if (margs.__cross or false) && unsupplied != [ ] then throw "den: den.attributes.${c} (emitted by ${k.where}) reads '${builtins.head unsupplied}', and it is read from another scope, where no module system supplies it"
    else toL (k.value (builtins.intersectAttrs fa (margs // ctx // lib.genAttrs others (a: localValue e a margs))));
  # qk3c: the channels a value takes, read from its formals without calling it (v1 quirkArgsOf :164-175)
  attrArgsOf = k: if builtins.isFunction k.value then builtins.filter (a: channelsDecl ? ${a}) (builtins.attrNames (builtins.functionArgs k.value)) else [ ];
  # qk3c: the cycle through `start` among the values emitted at e, found from formals alone, so it is named before anything
  # is forced (v1 quirkEdges :1547, cycleThrough :1550-1561); null when there is none. The message names each edge's emitting aspects.
  cycleAt = e: start: let go = p: n: if builtins.elem n p then (if n == start then p ++ [ n ] else null)
      else lib.findFirst (x: x != null) null (map (go (p ++ [ n ])) (lib.unique (builtins.concatMap attrArgsOf (contributionsOf e n)))); in go [ ] start;
  cycleMsg = e: cyc: let edge = a: b: "den.attributes.${a} (emitted by ${builtins.concatStringsSep ", " (map (k: k.where)
      (builtins.filter (k: builtins.elem b (attrArgsOf k)) (contributionsOf e a)))}) takes den.attributes.${b}"; in
    "den: Den attribute values at ${scopeIdOf e} read each other in a cycle: ${builtins.concatStringsSep " → " cyc}; "
    + builtins.concatStringsSep "; " (lib.zipListsWith edge cyc (builtins.tail cyc));
  # v1 assemble-pipes.nix checkValue (:68-123): a typed channel's element is merged against its declared type at
  # den.attributes.<name>.<source>, so the error names the source, defaults are filled, and each top-level attribute is
  # forced once. An untyped channel's element passes as it is.
  checkElem = c: where: x: let t = channelsDecl.${c}.type or null; in if t == null then x else
    builtins.addErrorContext "while checking den.attributes.${c} value from ${where}" (let
      m = (lib.mergeDefinitions [ "den" "attributes" c where ] t [ { file = where; value = x; } ]).mergedValue; in
      if builtins.isAttrs m then lib.foldl' (acc: k: builtins.seq m.${k} acc) m (builtins.attrNames m) else m);
  # qk2 COLLECTION SCOPE. channelsDecl.<c>.from.<kind> lists what a scope of that kind reads besides its own pool:
  #   "members"         its members' pools after its own, in rank order (the host-then-member blocks; v1 pipe.expose)
  #   { peers = p; }    the BASE of every sibling scope p accepts (v1 pipe.collect)
  #   { all = p; }      the BASE of every other scope p accepts (v1 pipe.collectAll)
  #   "host"            the containing scope's value, when the scope contributes nothing itself (v1: a scope that binds
  #                     no value reads the nearest policy-bound ancestor's, assemble-pipes.nix:1508-1527, :1683-1692)
  # p takes the source's coordinates; a source is a scope whose kind p requires (v1 findMatchingAll's kind rule,
  # :725-752), in rank order. A scope's BASE is its pool and its members' (what it holds), never what it reads
  # laterally, so no lateral read reaches back through another (v1 collectTagged reads raw and exposed, :808-838).
  #   qk3 { pushed = b; transform ? t; }  the inbound read of v1 pipe.broadcast (collectAllBroadcast :1335-1403). b is the
  #                     push, applied to a source's coordinates (v1's policy body at the broadcaster): null where it does
  #                     not fire, else the receiver predicate. The reader takes the RAW pool (never what was exposed into
  #                     or pushed to the source; v1 :1330-1334) of every other scope of a kind b requires whose push
  #                     accepts it (the reader of a kind the predicate requires), each element through t at the source
  #                     (v1's source-side pipe.transform), after its own value and lateral reads, source-major in rank
  #                     order (v1: normalResult ++ asResults ++ broadcastReceived, :1606-1612).
  #   qk3 { transform = t; }  v1's local pipe.transform (applyStageWith :640-660): at the reader, its base (own pool and
  #                     exposed-in) element by element; never what it reads laterally or what is pushed in, and never what
  #                     another scope reads from it (a source gives its raw base). Several compose in declaration order.
  #   A TRANSFORM, in both places, is `ctx: null | (x: x')`: applied to the transforming scope's coordinates (the source
  #   for a push, the reader for a local one); null where it does not fire. It is plain element-wise `map`.
  reqOf = f: let fa = builtins.functionArgs f; in builtins.filter (a: !fa.${a}) (builtins.attrNames fa);
  # qk3: v1's kind rule in full (findMatchingAll :725-752): the scope binds every coordinate f requires, and its own kind
  # is one of them
  kindFits = f: t: let req = reqOf f; ctx = ctxAt t; in builtins.all (a: ctx ? ${a}) req && builtins.elem (kindOf t) req;
  # qk3b: an entry may be guarded by the READER, as a v1 pipe policy's body is a function of its firing scope
  # (`lib.optionals (guard host) [ … ]`, e.g. pipes.nix:349-355, xmsg.nix:226-232): a function entry is applied to the
  # reader's coordinates and gives an entry or null (it does not fire there)
  fromOf = c: s: builtins.filter (r: r != null) (map (r0: let r = if builtins.isFunction r0 then r0 (ctxAt s) else r0; in
    if builtins.isString r then { ${r} = true; } else r) ((channelsDecl.${c}.from or { }).${kindOf s} or [ ]));
  # qk3c: a scope's own values of c, refused by name when c is on a cycle there (v1 mkCombinedBase :1574-1577: only when c
  # is read). A value read from another scope reads no channel, so it has no cycle to find.
  own = s: c: margs: let cyc = if margs.__cross or false then null else cycleAt s c; in if cyc != null then throw (cycleMsg s cyc)
    else builtins.concatMap (k: map (checkElem c k.where) (resolveValue s c margs k)) (contributionsOf s c);
  # qk3: a value read from another scope is resolved at its source (v1 resolveEntry :502-544): the source's coordinates,
  # `lib`, and at a host the host's own configuration (v1's hostConfigs, the realized entity). A membership source
  # supplies no `config` here; a value that needs one is refused by name (resolveValue).
  srcArgs = t: { inherit lib; __cross = true; } // lib.optionalAttrs (!(memberships ? ${t})) { config = realized.${entities.${t}.class}.${t}.config; };
  baseOf = s: c: margs: own s c margs
    ++ lib.optionals (builtins.any (r: r ? members) (fromOf c s)) (builtins.concatMap (m: own m c (srcArgs m)) (membersAt s));
  sourcesOf = s: sel: p: ranked (builtins.filter (t: t != s && kindFits p t && (sel == "all" || parentOf t == parentOf s) && p (ctxAt t)) scopes);
  mapT = tr: t: xs: let f = if tr == null then null else tr (ctxAt t); in if f == null then xs else map f xs;
  localT = s: c: builtins.filter (r: r ? transform && !(r ? pushed)) (fromOf c s);
  pushAt = r: t: if kindFits r.pushed t then r.pushed (ctxAt t) else null;
  received = s: c: let es = builtins.filter (r: r ? pushed) (fromOf c s); in lib.optionals (es != [ ])
    (builtins.concatMap (t: builtins.concatMap (r: let p = pushAt r t; in
      if p != null && kindFits p s && p (ctxAt s) then mapT (r.transform or null) t (own t c (srcArgs t)) else [ ]) es)
      (ranked (builtins.filter (t: t != s) scopes)));
  # v1 bindsPipeLocally (:1497-1502): a scope binds c when it emits it, has it exposed or pushed in, or runs an effect for
  # it there: a lateral entry its kind declares, or a push that fires at it (a `pushed` entry of any kind). Only a
  # membership consults it (the "host" entry), and a membership contains no scope, so nothing is exposed into one.
  # qk3d: a reader-guarded entry is looked through as fromOf does, applied to each reader of its kind; it fires at s when
  # it yields a firing push for some reader (the channels gate's C1, option B)
  firesPush = s: c: let from = channelsDecl.${c}.from or { }; fires = r: builtins.isAttrs r && r ? pushed && pushAt r s != null; in
    builtins.any (k: builtins.any (r0: if builtins.isFunction r0
        then builtins.any (t: fires (r0 (ctxAt t))) (builtins.filter (t: kindOf t == k) scopes) else fires r0) from.${k})
      (builtins.attrNames from);
  bindsLocally = s: c: contributionsOf s c != [ ] || builtins.any (r: r ? members || r ? peers || r ? all) (fromOf c s)
    || builtins.any (r: r.transform (ctxAt s) != null) (localT s c)
    || received s c != [ ] || firesPush s c;
  channelValue = s: c: margs: if memberships ? ${s} && builtins.any (r: r ? host) (fromOf c s) && !(bindsLocally s c)
    then channelValue memberships.${s}.host c (margs // inheritedArgs memberships.${s}.host) else localValue s c margs;
  # qk3c: a scope's own value of c, without the "host" inheritance (v1 localPipeData :1595-1677): what a value emitted
  # there reads of c
  localValue = s: c: margs: let rs = fromOf c s; in lib.foldl' (xs: r: mapT r.transform s xs) (baseOf s c margs) (localT s c) ++ builtins.concatMap (r: builtins.concatMap (t: baseOf t c (srcArgs t))
      (if r ? all then sourcesOf s "all" r.all else if r ? peers then sourcesOf s "peers" r.peers else [ ])) rs
      ++ received s c;
  # qk3: an inherited value is the containing host's, so its config-reading values read that host's config (v1 marks
  # them with their producer, markConfigThunks :308-332); other module args stay the reader's (v1 bindProducerConfig)
  inheritedArgs = h: { config = realized.${entities.${h}.class}.${h}.config; };
  channelArgs = s: margs: lib.genAttrs channelNames (c: channelValue s c margs);
  # Delivery: the module argument, set in the scope's own evaluation (a host's class evaluation; a membership's `user`
  # class evaluation, PART account), lazy per channel and per element.
  channelModule = e: { config, lib, ... }@args: { _module.args = channelArgs e (removeAttrs (args // config._module.args) channelNames); };
  channelModules = lib.optionals (channelNames != [ ]) (map (e: { ${entities.${e}.class}.${e} = [ (channelModule e) ]; })
    (builtins.filter (e: entities.${e}.kind == "host") ents));
  # qk3: a receiver membership's values in its own home-manager evaluation (v1 class-module.nix:276-335: a class
  # module's attribute arguments are its scope's), the same values its `user` class gets (userAdapter)
  memberChannelModule = m: { config, ... }@args: { _module.args = channelArgs m (removeAttrs (args // config._module.args) channelNames); };
  hmChannelModules = lib.optionals (channelNames != [ ] && hmNixosModule != null) (map (m: let r = memberships.${m}; in
    { ${entities.${r.host}.class}.${r.host} = [ { home-manager.users.${r.record.userName}.imports = [ (memberChannelModule m) ]; } ]; }) receivers);
  # PART end
in
{
  inherit outputs realized hmInstantiate keyOf publicRealized entities presentation policy batteries;
  check = fwd.check;
  denMod = denModFor;
  order = orderFor;
}
