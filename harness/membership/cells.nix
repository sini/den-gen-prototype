# The membership cells. A cell is { got; want; pass; } over one light fleet; `raw` holds the readings that must refuse, each
# evaluated on its own for its message. `flip` permutes every `includes` list: contents decide, order does not.
{ h, membershipPath ? "${h.root}/core/membership.nix", excludesPath ? "${h.root}/core/excludes.nix", flip ? false }:
let
  np = h.np;
  A = h.r.aspects;
  fleet = import ./fleet.nix { inherit h membershipPath excludesPath; };
  inc = xs: if flip then np.reverseList xs else xs;
  cell = want: got: { inherit want got; pass = want == got; };
  open = import ./open-world.nix { inherit h membershipPath flip; };
  hm = f: h': u: f.config.${h'}.home-manager.users.${u}.says;
in
rec {
  # one host, one user: content, a role without content, an aspect only the user holds, one nobody includes
  one = let
    f = fleet {
      hosts.igloo = [ "tux" ];
      aspects = den: {
        igloo.includes = inc [ "role" "probe" ];
        role.includes = inc [ "leaf" ];
        leaf.nixos.leaf = true;
        absent.nixos.absent = true;
        editor.homeManager.editor = true;
        tux.includes = inc [ "editor" "ask-user" ];
        probe.nixos = { host, ... }: { says = {
          leaf = host.hasAspect den.leaf;
          role = host.hasAspect den.role;
          editor = host.hasAspect den.editor;
          absent = host.hasAspect den.absent;
        }; };
        ask-user.homeManager = { user, host, ... }: { says = {
          editor = user.hasAspect den.editor;
          leaf = user.hasAspect den.leaf;
          hostLeaf = host.hasAspect den.leaf;
        }; };
      };
    };
  in cell {
    host = { leaf = true; role = true; editor = true; absent = false; };
    user = { editor = true; leaf = false; hostLeaf = true; };
  } { host = f.config.igloo.says; user = hm f "igloo" "tux"; } // { inherit f; };

  # two users of one host, and the same user name on a second host
  siblings = let
    f = fleet {
      hosts = { igloo = [ "tux" "alice" ]; iceberg = [ "alice" ]; };
      aspects = den: {
        igloo.includes = inc [ "probe" ];
        iceberg.includes = inc [ "probe" ];
        editor.homeManager.editor = true;
        tux.includes = inc [ "editor" "ask" ];
        alice.includes = inc [ "ask" ];
        probe.nixos = { host, ... }: { says.editor = host.hasAspect den.editor; };
        ask.homeManager = { user, host, ... }: { says = { mine = user.hasAspect den.editor; hosts = host.hasAspect den.editor; }; };
      };
    };
  in cell {
    igloo.editor = true; iceberg.editor = false;
    tux = { mine = true; hosts = true; };
    alice = { mine = false; hosts = true; };
    alice2 = { mine = false; hosts = false; };
  } {
    igloo = f.config.igloo.says; iceberg = f.config.iceberg.says;
    tux = hm f "igloo" "tux"; alice = hm f "igloo" "alice"; alice2 = hm f "iceberg" "alice";
  };

  # the shapes Den's docs and templates use: a host captured by an aspect function, a condition around content, an
  # optional user, nested aspects by value, an aspect that only
  # contributes attribute data, functions of host and user
  shapes = let
    f = fleet {
      hosts.igloo = [ "tux" ];
      attributes.ports = { };
      aspects = den: {
        quirk.ports = [ 22 ];
        igloo.includes = inc [ "quirk" "captured" "core/disks/root" "perHost" "perUser" "viaFn" ];
        core.disks.root.nixos.root = true;
        core.disks.other.nixos.other = true;
        perHost = { host, ... }: { nixos.per = host.name; };
        perUser = { user, ... }: { nixos.user = user.name; };
        viaFn = { host, ... }: { includes = [ "inner" ]; };
        inner = { };
        captured = { host, ... }: { nixos = { lib, ... }: {
          config = lib.mkMerge [
            (lib.mkIf (host.hasAspect den.core.disks.root) { says.root = true; })
            (lib.mkIf (host.hasAspect den.core.disks.other) { says.other = true; })
            { says = {
              quirk = host.hasAspect den.quirk; perHost = host.hasAspect den.perHost; perUser = host.hasAspect den.perUser;
              inner = host.hasAspect den.inner; self = host.hasAspect den.captured; own = host.hasAspect den.igloo;
              parent = host.hasAspect den.core;
            }; }
          ];
        }; };
        tux.includes = inc [ "editor" "optUser" ];
        editor.homeManager.editor = true;
        optUser = { user ? null, ... }: { homeManager = { lib, ... }: lib.mkIf (user != null && user.hasAspect den.editor) { says.on = true; }; };
      };
    };
  in cell {
    host = { root = true; quirk = true; perHost = true; perUser = true; inner = true; self = true; own = true; parent = false; };
    user.on = true;
  } { host = f.config.igloo.says; user = hm f "igloo" "tux"; } // { inherit f; };

  # a condition nothing decided (open-world.nix): the aspect behind it, and what stands behind that, are refused at the
  # user and at its host; the sibling and every settled aspect are answered
  pending = let inherit (open) try; in cell {
    ann = { maybe = "refused"; behind = "refused"; own = true; other = false; };
    h = { maybe = "refused"; behind = "refused"; sure = true; own = true; other = false; };
    bob = { maybe = false; behind = false; own = true; };
  } {
    ann = np.genAttrs [ "maybe" "behind" "own" "other" ] (try "ann");
    h = np.genAttrs [ "maybe" "behind" "sure" "own" "other" ] (try "h");
    bob = np.genAttrs [ "maybe" "behind" "own" ] (try "bob");
  };

  # the kernel declares its coordinates, so a guard that reads an absent one is decided: not there, and nothing behind it
  closed = let
    f = fleet {
      hosts.igloo = [ "tux" ];
      aspects = den: {
        igloo.includes = inc [ "sure" "nohome" "norole" ];
        sure.nixos.sure = true;
        nohome = A.guard (A.pred.has "home") { includes = [ "behind" ]; };
        norole = A.guard (A.pred.eq [ "host" "role" ] "server") { includes = [ "behind" ]; };
        behind.nixos.behind = true;
      };
    };
    ask = a: f.ask "host" "igloo" a;
  in cell { sure = true; nohome = false; norole = false; behind = false; }
    (np.genAttrs [ "sure" "nohome" "norole" "behind" ] ask);

  # a standalone home and its user, asked in the home's class; and a home of the same name as a host's user
  home = let
    f = fleet {
      hosts.igloo = [ "tux" ];
      homes = [ "tux" ];
      aspects = den: {
        igloo.includes = inc [ "sure" ];
        sure.nixos.sure = true;
        editor.homeManager.editor = true;
        homeOnly = { home, ... }: { homeManager.homeOnly = true; };
        tux.includes = inc [ "editor" "homeOnly" "ask" ];
        ask = { home, user, ... }: { homeManager.says = np.genAttrs [ "editor" "homeOnly" "sure" ] (a: [ (home.hasAspect den.${a}) (user.hasAspect den.${a}) ]); };
      };
    };
  in cell {
    home = { editor = [ true true ]; homeOnly = [ true true ]; sure = [ false false ]; };
    onHost = { editor = true; homeOnly = false; };
  } { home = f.home.tux.says; onHost = np.genAttrs [ "editor" "homeOnly" ] (f.ask "host" "igloo"); };

  # --- excludes: what is gone, what stays, and what hasAspect says, by content and by membership ---
  # x reaches igloo by two roles, by a function's includes, by a part for each user, and by its user tux. `only` hangs on x
  # alone; `also` is reached by another route too.
  xAspects = den: {
    igloo.includes = inc [ "roleA" "roleB" "viaFn" "perUser" "keep" ];
    iceberg.includes = inc [ "roleB" "keep" ];
    roleA.includes = inc [ "x" "a" ];
    roleB.includes = inc [ "b" "x" ];
    viaFn = { host, ... }: { includes = inc [ "x" "fn" ]; };
    perUser = { user, ... }: { includes = inc [ "x" "pu" ]; };
    keep.includes = inc [ "also" ];
    x = { nixos.x = true; homeManager.x = true; includes = inc [ "only" "also" ]; };
    only = { nixos.only = true; homeManager.only = true; };
    also.nixos.also = true;
    a.nixos.a = true; b.nixos.b = true; fn.nixos.fn = true; pu.nixos.pu = true;
    tux = { homeManager.tux = true; includes = inc [ "x" ]; };
  };
  # content and membership, side by side
  readX = f: hostNames: np.genAttrs hostNames (n: let c = f.config.${n}; in {
    content = np.genAttrs [ "x" "only" "also" "a" "b" "fn" "pu" ] (k: c.${k} or false);
    user = np.optionalAttrs (c ? home-manager) (np.genAttrs [ "x" "only" "tux" ] (k: c.home-manager.users.tux.${k} or false));
    has = np.genAttrs [ "x" "only" "also" "roleA" "roleB" ] (f.ask "host" n);
  });
  userHas = f: n: np.genAttrs [ "x" "only" "tux" ] (f.ask "user" "${n}/tux");
  iglooWith = v: { content = { x = v; only = v; also = true; a = true; b = true; fn = true; pu = true; }; user = { x = v; only = v; tux = true; };
    has = { x = v; only = v; also = true; roleA = true; roleB = true; }; };
  icebergWith = v: { content = { x = v; only = v; also = true; a = false; b = true; fn = false; pu = false; }; user = { };
    has = { x = v; only = v; also = true; roleA = false; roleB = true; }; };
  xFleet = args: fleet ({ hosts = { igloo = [ "tux" ]; iceberg = [ ]; }; aspects = xAspects; } // args);
  xCell = igloo: iceberg: f: cell { igloo = iglooWith igloo; iceberg = icebergWith iceberg; tux = { x = igloo; only = igloo; tux = true; }; }
    (readX f [ "igloo" "iceberg" ] // { tux = userHas f "igloo"; });

  # the control: nothing excluded
  xNone = xCell true true (xFleet { });
  # on a host's own aspect, on its declaration, on every host, and on the root
  xHost = xCell false true (xFleet { aspects = den: let a = xAspects den; in a // { igloo = a.igloo // { excludes = [ den.x ]; }; }; });
  xDecl = xCell false true (xFleet { hostExtra = den: { igloo.excludes = [ den.x ]; }; });
  xKind = xCell false false (xFleet { schema = den: { host.excludes = [ den.x ]; }; });
  xRoot = xCell false false (xFleet { schema = den: { flake.excludes = [ den.x ]; }; });

  # a standalone home beside the hosts: an exclude on the hosts leaves it, one on the homes or the root reaches it
  xHome = let
    f = kind: fleet {
      hosts.igloo = [ ];
      homes = [ "ann" ];
      schema = den: np.optionalAttrs (kind != "none") { ${kind}.excludes = [ den.x ]; };
      aspects = den: { igloo.includes = [ "x" ]; ann.includes = [ "x" ]; x = { nixos.x = true; homeManager.x = true; }; };
    };
    read = d: let g = f d; in [ (g.config.igloo.x or false) (g.home.ann.x or false)
      (g.ask "host" "igloo" "x") (g.ask "home" "ann" "x") ];
  in cell { host = [ false true false true ]; home = [ true false true false ]; flake = [ false false false false ]; }
    (np.genAttrs [ "host" "home" "flake" ] (k: read k));

  # a nested aspect with a nested aspect of its own, and a parametric one
  xForms = let
    f = fleet {
      hosts = { igloo = [ "tux" "alice" ]; iceberg = [ "tux" ]; };
      attributes.ports = { };
      aspects = den: {
        igloo = { includes = inc [ den.disks.root "disks/root/sub" den.param "fn" "rich" "reads" ]; excludes = inc [ den.disks.root den.param den.rich ]; };
        iceberg.includes = inc [ den.disks.root den.param "fn" "rich" "reads" ];
        # by value in a function's result
        fn = { host, ... }: { includes = inc [ den.disks.root den.disks.swap "param" ]; };
        disks.root = { nixos.root = true; sub.nixos.sub = true; };
        disks.swap.nixos.swap = true;
        param = { user, ... }: { nixos."param-${user.name}" = true; };
        # content that must stay behind the gate in a node of its own: an include written in place, a
        # class module that takes the host
        rich = { ports = [ 22 ]; nixos = { host, ... }: { rich = host.name; }; includes = [ { nixos.inplace = true; } ({ host, ... }: { nixos.inplaceFn = host.name; }) den.param2 ]; };
        reads.nixos = { ports, ... }: { says.ports = ports; };
        param2 = { host, ... }: { nixos.param2 = true; };
        tux.includes = inc [ "param" ];
      };
    };
    read = n: { inherit (f.config.${n}.says) ports; content = np.filterAttrs (k: _: builtins.elem k [ "root" "sub" "swap" "param-tux" "param-alice" "rich" "inplace" "inplaceFn" "param2" ]) (np.mapAttrs (_: _: true) f.config.${n});
      has = np.genAttrs [ "disks/root" "disks/root/sub" "disks/swap" "param" "rich" ] (f.ask "host" n); };
  in cell {
    igloo = { ports = [ ]; content = { swap = true; }; has = { "disks/root" = false; "disks/root/sub" = false; "disks/swap" = true; param = false; rich = false; }; };
    iceberg = { ports = [ 22 ]; content = { root = true; swap = true; param-tux = true; rich = true; inplace = true; inplaceFn = true; param2 = true; }; has = { "disks/root" = true; "disks/root/sub" = false; "disks/swap" = true; param = true; rich = true; }; };
  } (np.genAttrs [ "igloo" "iceberg" ] read);

  # what an aspect provides to another entity goes with it: `gift` reaches the host only through tux's x; and a host has
  # what its user provides, as the user has it, in whose scope Den includes it (quirk-only-hasaspect.test-forwarded-by-provides)
  xGives = let
    f = fleet {
      hosts = { igloo = [ "tux" ]; iceberg = [ "tux" ]; };
      aspects = den: {
        igloo.excludes = [ den.x ];
        tux.includes = inc [ "x" "y" ];
        x.provides.to-hosts = { nixos.x = true; includes = [ "gift" ]; };
        y.provides.to-hosts = { nixos.y = true; includes = [ "gift2" ]; };
        gift = { }; gift2 = { };
      };
    };
    read = n: { x = f.config.${n}.x or false; y = f.config.${n}.y or false; gift = f.ask "host" n "gift"; gift2 = f.ask "host" n "gift2"; user = f.ask "user" "${n}/tux" "gift2"; };
  in cell {
    igloo = { x = false; y = true; gift = false; gift2 = true; user = true; };
    iceberg = { x = true; y = true; gift = true; gift2 = true; user = true; };
  } (np.genAttrs [ "igloo" "iceberg" ] read);

  # ---- the rest of Den's surface, by its form
  delivery = let
    f = fleet {
      transition = false;
      hosts.igloo = [ "tux" ];
      schema = _: { user.classes = [ "user" "homeManager" ]; };
      attributes.ports = { };
      aspects = den: {
        igloo.includes = inc [ "roleA" "roleB" "empty" "quirk" "osOnly" "hmOnHost" "perHost" "perUser" "probe" ];
        roleA.includes = inc [ "leaf" ]; roleB.includes = inc [ "leaf" ]; roleC.includes = [ "leaf" ];
        leaf.nixos.leaf = true;
        empty.includes = [ "nothing" ]; nothing = { };
        quirk.ports = [ 22 ];
        osOnly.os.osOnly = true;
        hmOnHost.homeManager.hmOnHost = true;
        perHost = { host, ... }: { includes = [ "viaFn" ]; }; viaFn.nixos.viaFn = true;
        perUser = { user, ... }: { nixos.perUser = true; };
        tux.includes = inc [ "editor" "account" "userRole" "tuxOs" "askUser" ];
        editor.homeManager.editor = true;
        account.user.account = true;
        userRole.includes = [ "editor" ];
        tuxOs.nixos.tuxOs = true;
        probe.nixos = { host, ... }: { says = forms host den; };
        askUser.homeManager = { user, ... }: { says = forms user den; };
      };
    };
    names = [ "roleA" "roleB" "roleC" "leaf" "empty" "quirk" "osOnly" "hmOnHost" "perHost" "perUser" "editor" "account" "userRole" "tuxOs" ];
    forms = e: den: np.genAttrs names (a: np.genAttrs [ "nixos" "homeManager" "user" "bogus" ] (c: e.hasAspect.forClass c den.${a}) // { any = e.hasAspect.forAnyClass den.${a}; });
    # per aspect, the classes that answer true
    short = np.mapAttrs (_: r: builtins.filter (c: r.${c}) [ "nixos" "homeManager" "user" "bogus" "any" ]);
    os = [ "nixos" "any" ]; hmOnly = [ "homeManager" "any" ]; none = [ ];
  in cell {
    host = { roleA = os; roleB = os; roleC = none; leaf = os; empty = none; quirk = os; osOnly = os; hmOnHost = none; perHost = os; perUser = os;
      editor = none; account = none; userRole = none; tuxOs = none; };
    user = { roleA = none; roleB = none; roleC = none; leaf = none; empty = none; quirk = none; osOnly = none; hmOnHost = none; perHost = none; perUser = none;
      editor = hmOnly; account = [ "user" "any" ]; userRole = hmOnly; tuxOs = none; };
  } { host = short f.config.igloo.says; user = short (hm f "igloo" "tux"); };


  tree = let
    f = fleet {
      transition = false;
      hosts.igloo = [ "tux" ];
      aspects = den: {
        igloo = { includes = inc [ "role" { nixos.inline = true; } "gone" "disks/root" ]; excludes = [ den.gone ]; };
        role.includes = inc [ "leaf" ]; leaf.nixos.leaf = true; gone.nixos.gone = true; disks.root.nixos.root = true;
        tux.includes = [ "editor" ]; editor.homeManager.editor = true;
        reads.nixos = { host, ... }: { says.n = 1; };
      };
    };
    named = xs: np.sort np.lessThan (np.unique (map (a: a.identity) (builtins.filter (a: a.isNamed) xs)));
    igloo = f.registry.hosts.x86_64-linux.igloo;
  in cell {
    host = [ "default" "disks/root" "editor" "igloo" "leaf" "role" "tux" ]; user = [ "default" "editor" "tux" ]; unnamed = 1; anonymousClean = true;
    byClass = true; all = true; noClass = [ ]; fields = true;
  } {
    host = named igloo.aspects; user = named (f.ask "user" "igloo/tux").aspects;
    unnamed = builtins.length (builtins.filter (a: !a.isNamed) igloo.aspects);
    anonymousClean = builtins.all (a: !a.isNamed || !(np.hasInfix "<anon>" a.identity)) igloo.aspects;
    byClass = named (igloo.hasAspect.aspectsForClass "nixos") == named igloo.aspects; all = named igloo.hasAspect.allAspects == named igloo.aspects;
    noClass = igloo.hasAspect.aspectsForClass "bogus";
    fields = builtins.all (a: a ? name && a ? meta && a ? includes && a ? identityKey) (builtins.filter (a: a.isNamed) igloo.aspects);
  };


  refs = let
    f = fleet { hosts.igloo = [ ]; aspects = den: {
      igloo.includes = inc [ "a/b" "fn" ]; a.b.nixos.b = true; a.c = { }; fn = { host, ... }: { nixos.fn = true; }; }; };
    q = (f.ask "host" "igloo").strict; den = f.aspects;
    try = v: let t = builtins.tryEval v; in if t.success then t.value else "refused";
  in cell { nested = true; sibling = false; parent = false; function = true; written = true; writtenNested = true; unknown = false; aString = "refused"; notARef = "refused"; bareMeta = "refused"; }
    { nested = q den.a.b; sibling = q den.a.c; parent = q den.a; function = q den.fn; written = q { name = "igloo"; meta = { }; };
      writtenNested = q { name = "b"; meta.aspect-chain = [ "a" ]; }; unknown = q { name = "zz"; meta = { }; }; aString = try (q "igloo"); notARef = try (q "not-a-ref"); bareMeta = try (q { meta = { }; }); };


  example = let
    f = fleet {
      hosts = { igloo = [ ]; iceberg = [ ]; };
      aspects = den: {
        igloo.includes = inc [ den.zfs-root den.impermanence ]; iceberg.includes = inc [ den.btrfs-root den.impermanence ];
        zfs-root.nixos.backend = "zfs"; btrfs-root.nixos.backend = "btrfs";
        impermanence = { host, ... }: { nixos = { lib, ... }: lib.mkMerge [
          (lib.mkIf (host.hasAspect den.zfs-root) { flavor = "zfs"; }) (lib.mkIf (host.hasAspect den.btrfs-root) { flavor = "btrfs"; }) ]; };
      };
    };
  in cell { igloo = "zfs"; iceberg = "btrfs"; } { igloo = f.config.igloo.flavor; iceberg = f.config.iceberg.flavor; };


  xFunction = xCell false true (xFleet { aspects = den: let a = xAspects den; in a // { igloo = { host, ... }: a.igloo // { excludes = [ den.x ]; }; }; });

  xGlobal = xCell false true (xFleet { aspects = den: k: let a = xAspects den; in a // { igloo = a.igloo // { meta.denConstraints = k.constraints.exclude.global den.x; }; }; });

  xFilter = xCell false true (xFleet { aspects = den: k: let a = xAspects den; in a // { igloo = a.igloo // { meta.denConstraints = [ (k.constraints.filterBy.global (n: n.name != "x")) ]; }; }; });

  xSubstitute = let
    f = fleet {
      hosts = { igloo = [ "tux" ]; iceberg = [ ]; };
      aspects = den: k: {
        igloo = { includes = inc [ "role" "fnOld" ]; meta.denConstraints = [ (k.constraints.substitute.global den.old den.new) (k.constraints.substitute.global den.fnOld den.fnNew) ]; };
        iceberg.includes = inc [ "role" "fnOld" ];
        role.includes = [ "old" ];
        old = { nixos.old = true; homeManager.old = true; }; new = { nixos.new = true; homeManager.new = true; };
        fnOld = { host, ... }: { nixos.fnOld = host.name; }; fnNew = { host, ... }: { nixos.fnNew = host.name; };
        tux.includes = [ "old" ];
      };
    };
    read = n: let c = f.config.${n}; in { content = np.mapAttrs (_: _: true) (np.filterAttrs (k: _: builtins.elem k [ "old" "new" "fnOld" "fnNew" ]) c);
      has = np.genAttrs [ "old" "new" "fnOld" "fnNew" ] (f.ask "host" n); };
  in cell {
    igloo = { content = { new = true; fnNew = true; }; has = { old = false; new = true; fnOld = false; fnNew = true; }; };
    iceberg = { content = { old = true; fnOld = true; }; has = { old = true; new = false; fnOld = true; fnNew = false; }; };
    user = { new = true; };
  } { igloo = read "igloo"; iceberg = read "iceberg"; user = np.filterAttrs (k: _: k == "old" || k == "new") f.config.igloo.home-manager.users.tux; };


  # ---- the registry's records: Den answers there from the entity's tree, so a class the entity has answers membership
  registry = let
    f = fleet {
      hosts.igloo = [ "tux" "alice" ]; homes = [ "ann" ];
      aspects = den: {
        igloo.includes = inc [ "role" "leaf" ]; role.includes = [ "empty" ]; empty = { }; leaf.nixos.leaf = true;
        tux.includes = [ "editor" ]; editor.homeManager.editor = true; ann.includes = [ "editor" ]; alice = { };
      };
    };
    hosts = f.registry.hosts.x86_64-linux; den = f.aspects;
    five = e: np.genAttrs [ "role" "empty" "leaf" "editor" ] (a: { bare = e.hasAspect den.${a}; nixos = e.hasAspect.forClass "nixos" den.${a}; hm = e.hasAspect.forClass "homeManager" den.${a}; any = e.hasAspect.forAnyClass den.${a}; });
    no = { bare = false; nixos = false; hm = false; any = false; }; onHost = no // { bare = true; nixos = true; any = true; }; atHome = no // { bare = true; hm = true; any = true; };
  in cell {
    host = { role = onHost; empty = onHost; leaf = onHost; editor = onHost; }; tux = { role = no; empty = no; leaf = no; editor = atHome; }; alice = { role = no; empty = no; leaf = no; editor = no; };
    home = { role = no; empty = no; leaf = no; editor = atHome; };
  } { host = five hosts.igloo; tux = five hosts.igloo.users.tux; alice = five hosts.igloo.users.alice; home = five f.registry.homes.x86_64-linux.ann; };

  # ---- content a user provides to its host lands in the host
  deliveryProvided = let
    f = fleet { hosts.igloo = [ "tux" ]; aspects = den: { igloo = { }; tux.includes = [ "giver" ]; giver.provides.to-hosts.includes = [ "gift" ]; gift.nixos.gift = true; }; };
    q = f.ask "host" "igloo"; u = f.ask "user" "igloo/tux";
  in cell { landed = true; host = true; user = false; userBare = true; } { landed = f.config.igloo.gift or false; host = q.forClass "nixos" "gift"; user = u.forAnyClass "gift"; userBare = u "gift"; };

  # ---- an excluded aspect that also stands behind an undecided condition is not there; what stands behind that condition
  # alone stays undecided
  pendingExcluded = let
    o = excludes: import ./open-world.nix { inherit h membershipPath excludesPath flip excludes; };
    read = e: np.genAttrs [ "h" "ann" "bob" ] (n: np.genAttrs [ "x" "behind" "own" ] ((o e).try n));
    others = { behind = "refused"; own = true; }; settled = { behind = false; own = true; };
  in cell {
    excluded = { h = others // { x = false; }; ann = others // { x = false; }; bob = settled // { x = false; }; };
    not = { h = others // { x = "refused"; }; ann = others // { x = "refused"; }; bob = settled // { x = false; }; };
  } { excluded = read [ "x" ]; not = read [ ]; };

  # ---- an excluded aspect does not come back by a static include, which gen-delivery follows on its own: how many elements
  # of x are delivered, beside the include sites that name x, and the same with nothing excluded
  xStatic = let
    count = f: node: let ids = map (e: e.id or e) (builtins.concatLists (builtins.attrValues f.graph.projected.nodes.${node}.elementIds)); in
      builtins.length (np.unique (builtins.filter (i: i != null && np.hasPrefix "x" (builtins.head (f.graph.relation.instantiates.${i} or [ i ]))) ids));
    at = f: { sites = builtins.length (builtins.filter (n: builtins.elem "x" f.graph.facts.includesOf.${n}) f.graph.facts.nodes);
      igloo = count f "host/x86_64-linux/igloo"; iceberg = count f "host/x86_64-linux/iceberg"; tux = count f "user/x86_64-linux/igloo/tux"; };
  in cell { on = { sites = 3; igloo = 0; iceberg = 1; tux = 0; }; off = { sites = 3; igloo = 1; iceberg = 1; tux = 1; }; }
    { on = at (xFleet { hostExtra = den: { igloo.excludes = [ den.x ]; }; }); off = at (xFleet { }); };

  # ---- attribute data behind a condition decided false does not arrive (den-core.nix gives [ 1 2 ] here)
  declinedData = let
    f = fleet {
      hosts.igloo = [ ]; attributes.ports = { };
      aspects = _: {
        igloo.includes = inc [ "off" "on" "reads" ];
        off = A.guard (A.pred.has "home") { includes = [ "offData" ]; }; on = A.guard (A.pred.has "host") { includes = [ "onData" ]; };
        offData.ports = [ 1 ]; onData.ports = [ 2 ]; reads.nixos = { ports, ... }: { says.ports = ports; };
      };
    };
  in cell [ 2 ] f.config.igloo.says.ports;

  # ---- an exclude that names no declared aspect, wherever it stands, and one written in place under a declared name
  xNamesNothing = let
    ghost = { name = "ghost"; nixos.ghost = true; };
    run = igloo: schema: declared: let f = fleet { hosts.igloo = [ "tux" ]; inherit schema; hostExtra = _: { igloo = declared; };
      aspects = den: { igloo = { includes = inc [ "x" "a" ]; } // igloo; x.nixos.x = true; a.nixos.a = true; }; }; in { x = f.config.igloo.x or false; a = f.config.igloo.a or false; };
    none = _: { }; at = xs: run { excludes = xs; } none { };
  in cell (np.genAttrs [ "none" "ghost" "namesake" "bareName" "onKind" "onHost" ] (_: { x = true; a = true; })) {
    none = run { } none { }; ghost = at [ ghost ]; namesake = at [ { name = "x"; nixos = { }; } ]; bareName = at [ { name = "x"; meta = { }; } ];
    onKind = run { } (_: { host.excludes = [ ghost ]; }) { }; onHost = run { } none { excludes = [ ghost ]; };
  };

  # ---- a host's aspect that excludes and is included elsewhere, by a function's result: that entity refuses, the host and
  # an entity that does not reach it build
  xElsewhere = let
    f = fleet {
      hosts = { igloo = [ "tux" ]; iceberg = [ ]; penguin = [ ]; };
      aspects = den: {
        igloo = { includes = [ "x" "a" ]; excludes = [ den.x ]; }; iceberg.includes = inc [ "f" "a" ]; penguin.includes = [ "x" "a" ];
        f = { host, ... }: { includes = [ den.igloo ]; }; x.nixos.x = true; a.nixos.a = true; tux.includes = [ "x" ];
      };
    };
    read = n: let t = builtins.tryEval (builtins.deepSeq [ (f.config.${n}.a or false) (f.config.${n}.x or false) ] f.config.${n}); in if t.success then { a = t.value.a or false; x = t.value.x or false; } else "refused";
    ask = n: let t = builtins.tryEval (f.ask "host" n "x"); in if t.success then t.value else "refused";
  in cell { igloo = { a = true; x = false; }; penguin = { a = true; x = true; }; iceberg = "refused"; has = { igloo = false; penguin = true; iceberg = "refused"; }; }
    { igloo = read "igloo"; penguin = read "penguin"; iceberg = read "iceberg"; has = np.genAttrs [ "igloo" "penguin" "iceberg" ] ask; };

  # said in the result of a function of a role: it acts below the function, and nowhere else
  xFnResult = cell { there = "none"; beside = true; } (let f = x: (xFleet { aspects = den: xAspects den // { iceberg.includes = [ "f" ] ++ x; f = { host, ... }: { includes = [ "x" ]; excludes = [ den.x ]; }; }; }).config.iceberg.x or "none"; in { there = f [ ]; beside = f [ "x" ]; });

  # each refused by name, read one at a time
  xBad = extraAspects: (xFleet { aspects = den: xAspects den // extraAspects den; }).config.iceberg.x or "none";
  raw = {
    exRole = xBad (den: { roleB = { includes = [ "x" ]; excludes = [ den.x ]; }; });
    exUser = (xFleet { aspects = den: xAspects den // ({ tux = { includes = [ "x" ]; excludes = [ den.x ]; }; }); }).config.igloo.x or "none";
    exString = xBad (den: { iceberg = { includes = [ "x" ]; excludes = [ "x" ]; }; });
    exStringKind = (xFleet { schema = _: { host.excludes = [ "x" ]; }; }).config.iceberg.x or "none";
    exNested = xBad (den: { iceberg = { includes = [ "n/r" ]; }; n.r = { includes = [ "x" ]; excludes = [ den.x ]; }; });
    exIncluded = xBad (den: { iceberg = { includes = [ "igloo" ]; }; igloo = { includes = [ "x" ]; excludes = [ den.x ]; }; });
    exViaFunction = xBad (den: { iceberg = { includes = [ "f" ]; }; f = { host, ... }: { includes = [ den.igloo ]; }; igloo = { includes = [ "x" ]; excludes = [ den.x ]; }; });
    exHandleWith = xBad (den: { iceberg = { includes = [ "bundle" ]; }; bundle = { includes = [ "x" ]; meta.handleWith = { type = "exclude"; scope = "subtree"; ref = den.x; }; }; });
    exInline = xBad (den: { iceberg = { includes = [ { includes = [ "x" ]; excludes = [ den.x ]; } ]; excludes = [ den.b ]; }; });
    exNestedList = xBad (den: { iceberg = { includes = [ "x" ]; excludes = [ [ den.x ] ]; }; });
    exDefault = (xFleet { aspects = den: xAspects den // { "den:default".excludes = [ den.x ]; }; }).config.iceberg.x or "none";
    exUserKind = (xFleet { schema = den: { user.excludes = [ den.x ]; }; }).config.iceberg.x or "none";
    pending = open.ask "ann" "behind";
    string = (one.f.ask "host" "igloo").strict "leaf";
    stringClass = (one.f.ask "host" "igloo").strict.forClass "nixos" "leaf";
    inIncludes = (fleet {
      hosts.igloo = [ ];
      aspects = den: {
        igloo.includes = [ "chooser" ];
        chooser = { host, ... }: { includes = np.optional (host.hasAspect den.leaf) "extra"; };
        leaf.nixos.leaf = true;
        extra.nixos.extra = true;
      };
    }).config.igloo.extra or "none";
  };
}
