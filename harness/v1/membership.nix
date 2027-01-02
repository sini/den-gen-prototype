# The Den-today twin of harness/membership/cells.nix: the same aspects and questions, declared through Den as it is and
# read from a real nixosSystem. Run inside a copy of Den (placed at templates/ci/modules/zz-membership/). `expr` is the
# reading; where this core departs from it is stated in harness/membership/twins.json.
{ denTest, lib, ... }:
let
  says = {
    options.says = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = { };
    };
  };
  base =
    { den, ... }:
    {
      den.default.nixos = says;
      den.default.homeManager = says;
    };
  ask = f: names: lib.genAttrs names f;
  mk =
    body:
    denTest (
      {
        den,
        igloo,
        iceberg,
        config,
        ...
      }@args:
      {
        imports = [
          (base args)
          (removeAttrs (body args) [ "expr" ])
        ];
        inherit (body args) expr;
        expected = null;
      }
    );
  etc = n: { nixos.environment.etc.${n}.text = n; };
  prog = n: { homeManager.home.sessionVariables.${n} = n; };
in
{
  flake.tests.zz-membership = {
    delivery = mk (
      { den, igloo, ... }:
      let
        names = [ "roleA" "roleB" "roleC" "leaf" "empty" "quirk" "osOnly" "hmOnHost" "perHost" "perUser" "editor" "account" "userRole" "tuxOs" ];
        forms = e: ask (a: ask (c: e.hasAspect.forClass c den.aspects.${a}) [ "nixos" "homeManager" "user" "bogus" ] // { any = e.hasAspect.forAnyClass den.aspects.${a}; }) names;
        short = lib.mapAttrs (_: r: builtins.filter (c: r.${c}) [ "nixos" "homeManager" "user" "bogus" "any" ]);
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux.classes = [ "user" "homeManager" ];
        den.attributes.ports.description = "ports";
        den.aspects = {
          igloo.includes = with den.aspects; [ roleA roleB empty quirk osOnly hmOnHost perHost perUser probe ];
          roleA.includes = [ den.aspects.leaf ];
          roleB.includes = [ den.aspects.leaf ];
          roleC.includes = [ den.aspects.leaf ];
          leaf = etc "leaf";
          empty.includes = [ den.aspects.nothing ];
          nothing = { };
          quirk.ports = [ 22 ];
          osOnly.os.environment.etc.osOnly.text = "x";
          hmOnHost = prog "hmOnHost";
          perHost = { host, ... }: { includes = [ den.aspects.viaFn ]; };
          viaFn = etc "viaFn";
          perUser = { user, ... }: etc "perUser";
          tux.includes = with den.aspects; [ editor account userRole tuxOs askUser ];
          editor = prog "editor";
          account.user.description = "x";
          userRole.includes = [ den.aspects.editor ];
          tuxOs = etc "tuxOs";
          probe.nixos = { host, ... }: { says = forms host; };
          askUser.homeManager = { user, ... }: { says = forms user; };
        };
        expr = {
          host = short igloo.says;
          user = short igloo.home-manager.users.tux.says;
        };
      }
    );
    deliveryOrder = mk (
      { den, igloo, iceberg, ... }:
      {
        den.hosts.x86_64-linux = { igloo = { }; iceberg = { }; };
        den.default.nixos = { host, ... }: { says = ask (a: host.hasAspect.forClass "nixos" den.aspects.${a}) [ "roleA" "roleB" ]; };
        den.aspects = {
          igloo.includes = [ den.aspects.roleA den.aspects.roleB ];
          iceberg.includes = [ den.aspects.roleB den.aspects.roleA ];
          roleA.includes = [ den.aspects.leaf ];
          roleB.includes = [ den.aspects.leaf ];
          leaf = etc "leaf";
        };
        expr = { roleAFirst = igloo.says; roleBFirst = iceberg.says; };
      }
    );
    loopAttribute = lib.genAttrs [ "constant" "asked" ] (kind: mk (
      { den, config, ... }:
      let
        h1 = config.flake.nixosConfigurations.h1.config;
      in
      {
        den.hosts.x86_64-linux = { h1 = { }; h2 = { }; };
        den.attributes.tag.description = "tag";
        den.policies.gather = { host, ... }: [ (den.lib.policy.pipe.from "tag" [ (den.lib.policy.pipe.collect ({ host, ... }: true)) ]) ];
        den.schema.host.includes = [ den.policies.gather ];
        den.aspects = {
          h1.includes = [ den.aspects.chooser den.aspects.leaf ];
          h2.includes = [ den.aspects.sets den.aspects.emits den.aspects.leaf ];
          leaf = etc "leaf";
          extra = etc "extra";
          sets.nixos = { host, ... }: { says.flag = if kind == "asked" then host.hasAspect den.aspects.leaf else true; };
          emits.tag = { config, ... }: [ config.says.flag ];
          chooser = { host, tag, ... }: { includes = lib.optional (builtins.elem true tag) den.aspects.extra; };
        };
        expr = h1.environment.etc ? extra;
      }
    ));
    registry = mk (
      { den, ... }:
      let
        hosts = den.hosts.x86_64-linux;
        five = e: ask (a: { bare = e.hasAspect den.aspects.${a}; nixos = e.hasAspect.forClass "nixos" den.aspects.${a}; hm = e.hasAspect.forClass "homeManager" den.aspects.${a}; any = e.hasAspect.forAnyClass den.aspects.${a}; }) [ "role" "empty" "leaf" "editor" ];
      in
      {
        den.hosts.x86_64-linux.igloo.users = { tux = { }; alice = { }; };
        den.homes.x86_64-linux.ann = { };
        den.aspects = {
          igloo.includes = [ den.aspects.role den.aspects.leaf ];
          role.includes = [ den.aspects.empty ];
          empty = { };
          leaf = etc "leaf";
          tux.includes = [ den.aspects.editor ];
          editor = prog "editor";
          ann.includes = [ den.aspects.editor ];
          alice = { };
        };
        expr = { host = five hosts.igloo; tux = five hosts.igloo.users.tux; alice = five hosts.igloo.users.alice; home = five den.homes.x86_64-linux.ann; };
      }
    );
    deliveryProvided = mk (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.schema.host.includes = [ den.batteries.mutual-provider ];
        den.default.nixos = { host, ... }: { says.host = host.hasAspect.forClass "nixos" den.aspects.gift; };
        den.default.homeManager = { user, ... }: { says = { user = user.hasAspect.forAnyClass den.aspects.gift; userBare = user.hasAspect den.aspects.gift; }; };
        den.aspects = {
          igloo = { };
          tux.includes = [ den.aspects.giver ];
          giver.provides.to-hosts.includes = [ den.aspects.gift ];
          gift = etc "gift";
        };
        expr = { landed = igloo.environment.etc ? gift; inherit (igloo.says) host; inherit (igloo.home-manager.users.tux.says) user userBare; };
      }
    );
    xElsewhere = mk (
      { den, igloo, iceberg, config, ... }:
      let
        read = c: { a = c.environment.etc ? a; x = c.environment.etc ? x; };
        penguin = config.flake.nixosConfigurations.penguin.config;
      in
      {
        den.hosts.x86_64-linux = { igloo.users.tux = { }; iceberg = { }; penguin = { }; };
        den.default.nixos = { host, ... }: { says.x = host.hasAspect den.aspects.x; };
        den.aspects = {
          igloo = { includes = [ den.aspects.x den.aspects.a ]; excludes = [ den.aspects.x ]; };
          iceberg.includes = [ den.aspects.f den.aspects.a ];
          penguin.includes = [ den.aspects.x den.aspects.a ];
          f = { host, ... }: { includes = [ den.aspects.igloo ]; };
          x = etc "x";
          a = etc "a";
          tux.includes = [ den.aspects.x ];
        };
        expr = { igloo = read igloo; penguin = read penguin; iceberg = read iceberg; has = { igloo = igloo.says.x; penguin = penguin.says.x; iceberg = iceberg.says.x; }; };
      }
    );
    # an exclude whose aspect is no declared one, and one written in place under a declared aspect's name
    xNamesNothing = lib.genAttrs [ "none" "ghost" "namesake" "bareName" "onKind" "onHost" ] (
      kind:
      mk (
        { den, igloo, ... }:
        let
          ghost = { name = "ghost"; nixos.environment.etc.ghost.text = "x"; };
        in
        {
          imports = [
            (
              {
                none = { };
                ghost.den.aspects.igloo.excludes = [ ghost ];
                namesake.den.aspects.igloo.excludes = [ { name = "x"; nixos = { }; } ];
                bareName.den.aspects.igloo.excludes = [ { name = "x"; meta = { }; } ];
                onKind.den.schema.host.excludes = [ ghost ];
                onHost.den.hosts.x86_64-linux.igloo.excludes = [ ghost ];
              }
              .${kind}
            )
          ];
          den.hosts.x86_64-linux.igloo.users.tux = { };
          den.aspects = {
            igloo.includes = [ den.aspects.x den.aspects.a ];
            x = etc "x";
            a = etc "a";
          };
          expr = { x = igloo.environment.etc ? x; a = igloo.environment.etc ? a; };
        }
      )
    );
    # a string where an aspect belongs
    strings = lib.genAttrs [ "aspect" "host" "kind" "asked" "askedClass" ] (
      kind:
      mk (
        { den, igloo, ... }:
        {
          imports = [
            (
              {
                aspect.den.aspects.igloo.excludes = [ "x" ];
                host.den.hosts.x86_64-linux.igloo.excludes = [ "x" ];
                kind.den.schema.host.excludes = [ "x" ];
                asked = { };
                askedClass = { };
              }
              .${kind}
            )
          ];
          den.hosts.x86_64-linux.igloo.users.tux = { };
          den.aspects = {
            igloo.includes = [ den.aspects.x ];
            x = etc "x";
          };
          expr =
            if kind == "asked" then
              den.hosts.x86_64-linux.igloo.hasAspect "x"
            else if kind == "askedClass" then
              den.hosts.x86_64-linux.igloo.hasAspect.forClass "nixos" "x"
            else
              igloo.environment.etc ? x;
        }
      )
    );
    tree = mk (
      { den, ... }:
      let
        igloo = den.hosts.x86_64-linux.igloo;
        named = xs: lib.sort lib.lessThan (lib.unique (map (a: a.identity) (builtins.filter (a: a.isNamed) xs)));
        own = xs: builtins.filter (n: builtins.elem n [ "disks/root" "editor" "gone" "igloo" "leaf" "role" "tux" ]) (named xs);
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects = {
          igloo = {
            includes = [ den.aspects.role { nixos.environment.etc.inline.text = "x"; } den.aspects.gone den.aspects.disks.root ];
            excludes = [ den.aspects.gone ];
          };
          role.includes = [ den.aspects.leaf ];
          leaf = etc "leaf";
          gone = etc "gone";
          disks.root = etc "root";
          tux.includes = [ den.aspects.editor ];
          editor = prog "editor";
        };
        expr = {
          host = own igloo.aspects;
          user = own igloo.users.tux.aspects;
          byClass = named (igloo.hasAspect.aspectsForClass "nixos") == named igloo.aspects;
          noClass = igloo.hasAspect.aspectsForClass "bogus";
          fields = builtins.all (a: a ? name && a ? meta && a ? includes && a ? identityKey) (builtins.filter (a: a.isNamed) igloo.aspects);
          anonymousClean = builtins.all (a: !a.isNamed || !(lib.hasInfix "<anon>" a.identity)) igloo.aspects;
        };
      }
    );
    refs = mk (
      { den, ... }:
      let
        q = den.hosts.x86_64-linux.igloo.hasAspect;
        try = v: let t = builtins.tryEval v; in if t.success then t.value else "refused";
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects = {
          igloo.includes = [ den.aspects.a.b den.aspects.fn ];
          a.b = etc "b";
          a.c = etc "c";
          fn = { host, ... }: etc "fn";
        };
        expr = {
          nested = q den.aspects.a.b;
          sibling = q den.aspects.a.c;
          parent = q den.aspects.a;
          function = q den.aspects.fn;
          written = q { name = "igloo"; meta = { }; };
          writtenNested = q { name = "b"; meta.aspect-chain = [ "a" ]; };
          unknown = q { name = "zz"; meta = { }; };
          notARef = try (q "not-a-ref");
          aString = try (q "igloo");
          bareMeta = try (q { meta = { }; });
        };
      }
    );
    xSubstitute = mk (
      { den, igloo, iceberg, ... }:
      let
        c = den.lib.aspects.fx.constraints;
        four = [ "old" "new" "fnOld" "fnNew" ];
        read = i: { content = lib.filterAttrs (_: v: v) (ask (k: i.environment.etc ? ${k}) four); has = i.says; };
      in
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.hosts.x86_64-linux.iceberg = { };
        den.default.nixos = { host, ... }: { says = ask (a: host.hasAspect den.aspects.${a}) four; };
        den.aspects = {
          igloo = {
            includes = [ den.aspects.role den.aspects.fnOld ];
            meta.handleWith = [ (c.substitute.global den.aspects.old den.aspects.new) (c.substitute.global den.aspects.fnOld den.aspects.fnNew) ];
          };
          iceberg.includes = [ den.aspects.role den.aspects.fnOld ];
          role.includes = [ den.aspects.old ];
          old = etc "old" // prog "old";
          new = etc "new" // prog "new";
          fnOld = { host, ... }: etc "fnOld";
          fnNew = { host, ... }: etc "fnNew";
          tux.includes = [ den.aspects.old ];
        };
        expr = {
          igloo = read igloo;
          iceberg = read iceberg;
          user = lib.filterAttrs (_: v: v) (ask (k: igloo.home-manager.users.tux.home.sessionVariables ? ${k}) [ "old" "new" ]);
        };
      }
    );
    xForms = mk (
      { den, igloo, iceberg, ... }:
      let
        four = { "disks/root" = den.aspects.disks.root; "disks/root/sub" = den.aspects.disks.root.sub; "disks/swap" = den.aspects.disks.swap; inherit (den.aspects) param rich; };
        read = i: { content = lib.filterAttrs (_: v: v) (ask (k: i.environment.etc ? ${k}) [ "root" "sub" "swap" "param-tux" "param-alice" "rich" "inplace" "inplaceFn" ]); has = i.says; };
      in
      {
        den.hosts.x86_64-linux.igloo.users = { tux = { }; alice = { }; };
        den.hosts.x86_64-linux.iceberg.users.tux = { };
        den.default.nixos = { host, ... }: { says = lib.mapAttrs (_: host.hasAspect) four; };
        den.aspects = {
          igloo = {
            includes = with den.aspects; [ disks.root disks.root.sub param fn rich ];
            excludes = with den.aspects; [ disks.root param rich ];
          };
          iceberg.includes = with den.aspects; [ disks.root param fn rich ];
          fn = { host, ... }: { includes = with den.aspects; [ disks.root disks.swap param ]; };
          disks.root = etc "root" // { sub = etc "sub"; };
          disks.swap = etc "swap";
          param = { user, ... }: etc "param-${user.name}";
          rich = etc "rich" // { includes = [ (etc "inplace") ({ host, ... }: etc "inplaceFn") ]; };
          tux.includes = [ den.aspects.param ];
        };
        expr = lib.mapAttrs (_: read) { inherit igloo iceberg; };
      }
    );
    example = mk (
      { den, igloo, iceberg, ... }:
      let
        flavor = i: i.environment.etc.flavor.text or null;
      in
      {
        den.hosts.x86_64-linux = { igloo = { }; iceberg = { }; };
        den.aspects = {
          igloo.includes = [ den.aspects.zfs-root den.aspects.impermanence ];
          iceberg.includes = [ den.aspects.btrfs-root den.aspects.impermanence ];
          zfs-root = etc "zfs";
          btrfs-root = etc "btrfs";
          impermanence = { host, ... }: {
            nixos = { lib, ... }: lib.mkMerge [
              (lib.mkIf (host.hasAspect den.aspects.zfs-root) { environment.etc.flavor.text = "zfs"; })
              (lib.mkIf (host.hasAspect den.aspects.btrfs-root) { environment.etc.flavor.text = "btrfs"; })
            ];
          };
        };
        expr = { igloo = flavor igloo; iceberg = flavor iceberg; };
      }
    );
    # Den's answers to what the core still refuses
    owed = mk (
      { den, igloo, ... }:
      let
        c = den.lib.aspects.fx.constraints;
        has = k: igloo.environment.etc ? ${k};
      in
      {
        den.hosts.x86_64-linux.igloo.users = { tux = { }; alice = { }; };
        den.aspects = {
          igloo.includes = with den.aspects; [
            bundle roleX keep git swapRole filterRole
            (den.lib.policy.when ({ host, ... }: host.hasAspect den.aspects.git) (etc "gitOn"))
            (den.lib.policy.when ({ host, ... }: host.hasAspect den.aspects.absent) (etc "absentOn"))
          ];
          git = etc "git";
          absent = etc "absent";
          rekey = etc "rekey";
          sops = etc "sops";
          bundle = { includes = [ den.aspects.rekey den.aspects.sops ]; meta.handleWith = c.exclude den.aspects.sops; };
          x = etc "x" // prog "x";
          y = etc "y";
          roleX = { includes = [ den.aspects.y ]; excludes = [ den.aspects.y ]; };
          keep = etc "keep";
          s1 = etc "s1";
          s2 = etc "s2";
          swapRole = { includes = [ den.aspects.s1 ]; meta.handleWith = c.substitute den.aspects.s1 den.aspects.s2; };
          f1 = etc "f1";
          filterRole = { includes = [ den.aspects.f1 ]; meta.handleWith = c.filterBy (a: a.name != "f1"); };
          tux = { includes = [ den.aspects.x ]; excludes = [ den.aspects.x ]; };
          alice.includes = [ den.aspects.x ];
        };
        expr = {
          exampleSecrets = { rekey = has "rekey"; sops = has "sops"; };
          roleExcludes = has "y";
          roleSubstitute = { s1 = has "s1"; s2 = has "s2"; };
          roleFilter = has "f1";
          when = { present = has "gitOn"; absent = has "absentOn"; };
          userExcludes = lib.mapAttrs (_: u: u.home.sessionVariables ? x) { inherit (igloo.home-manager.users) tux alice; };
        };
      }
    );
    one = mk (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.aspects = {
          igloo.includes = [ den.aspects.role den.aspects.probe ];
          role.includes = [ den.aspects.leaf ];
          leaf = etc "leaf";
          absent = etc "absent";
          editor = prog "editor";
          tux.includes = [ den.aspects.editor den.aspects.ask-user ];
          probe.nixos = { host, ... }: { says = ask (a: host.hasAspect den.aspects.${a}) [ "leaf" "role" "editor" "absent" ]; };
          ask-user.homeManager = { user, host, ... }: {
            says = {
              editor = user.hasAspect den.aspects.editor;
              leaf = user.hasAspect den.aspects.leaf;
              hostLeaf = host.hasAspect den.aspects.leaf;
            };
          };
        };
        expr = {
          host = igloo.says;
          user = igloo.home-manager.users.tux.says;
        };
      }
    );
    siblings = mk (
      { den, igloo, iceberg, ... }:
      {
        den.hosts.x86_64-linux.igloo.users = {
          tux = { };
          alice = { };
        };
        den.hosts.x86_64-linux.iceberg.users.alice = { };
        den.aspects = {
          igloo.includes = [ den.aspects.probe ];
          iceberg.includes = [ den.aspects.probe ];
          editor = prog "editor";
          tux.includes = [ den.aspects.editor den.aspects.ask ];
          alice.includes = [ den.aspects.ask ];
          probe.nixos = { host, ... }: { says.editor = host.hasAspect den.aspects.editor; };
          ask.homeManager = { user, host, ... }: {
            says = {
              mine = user.hasAspect den.aspects.editor;
              hosts = host.hasAspect den.aspects.editor;
            };
          };
        };
        expr = {
          igloo = igloo.says;
          iceberg = iceberg.says;
          tux = igloo.home-manager.users.tux.says;
          alice = igloo.home-manager.users.alice.says;
          alice2 = iceberg.home-manager.users.alice.says;
        };
      }
    );
    shapes = mk (
      { den, igloo, ... }:
      {
        den.hosts.x86_64-linux.igloo.users.tux = { };
        den.attributes.ports.description = "ports";
        den.aspects = {
          igloo.includes = with den.aspects; [ captured core.disks.root quirk perHost perUser viaFn ];
          core.disks.root = etc "root";
          core.disks.other = etc "other";
          quirk.ports = [ 22 ];
          perHost = { host, ... }: etc "per-${host.name}";
          perUser = { user, ... }: etc "user-${user.name}";
          viaFn = { host, ... }: { includes = [ den.aspects.inner ]; };
          inner = { };
          captured.nixos = { host, lib, ... }: {
            config = lib.mkMerge [
              (lib.mkIf (host.hasAspect den.aspects.core.disks.root) { says.root = true; })
              (lib.mkIf (host.hasAspect den.aspects.core.disks.other) { says.other = true; })
              {
                says = ask (a: host.hasAspect den.aspects.${a}) [ "quirk" "perHost" "perUser" "inner" ] // {
                  self = host.hasAspect den.aspects.captured;
                  own = host.hasAspect den.aspects.igloo;
                  parent = host.hasAspect den.aspects.core;
                };
              }
            ];
          };
          tux.includes = [ den.aspects.editor den.aspects.optUser ];
          editor = prog "editor";
          optUser = { user ? null, ... }: {
            homeManager = { lib, ... }: lib.mkIf (user != null && user.hasAspect den.aspects.editor) { says.on = true; };
          };
        };
        expr = {
          host = igloo.says;
          user = igloo.home-manager.users.tux.says;
        };
      }
    );
    # the excludes' fleet of cells.nix, one twin per place
  }
  // lib.mapAttrs
    (
      _: place:
      mk (
        { den, igloo, iceberg, config, ... }:
        let
          mark = n: { nixos.environment.etc.${n}.text = n; };
          both = n: mark n // prog n;
        in
        {
          imports = [ (removeAttrs (place den) [ "igloo" ]) ];
          den.hosts.x86_64-linux.igloo.users.tux = { };
          den.hosts.x86_64-linux.iceberg = { };
          den.aspects = {
            igloo = (place den).igloo or { includes = with den.aspects; [ roleA roleB viaFn perUser keep ]; };
            iceberg.includes = with den.aspects; [ roleB keep ];
            roleA.includes = with den.aspects; [ x a ];
            roleB.includes = with den.aspects; [ b x ];
            viaFn = { host, ... }: { includes = with den.aspects; [ x fn ]; };
            perUser = { user, ... }: { includes = with den.aspects; [ x pu ]; };
            keep.includes = [ den.aspects.also ];
            x = both "x" // { includes = with den.aspects; [ only also ]; };
            only = both "only";
            also = mark "also";
            a = mark "a";
            b = mark "b";
            fn = mark "fn";
            pu = mark "pu";
            tux = prog "tux" // { includes = [ den.aspects.x ]; };
          };
          den.default.nixos = { host, ... }: { says = ask (a: host.hasAspect den.aspects.${a}) [ "x" "only" "also" "roleA" "roleB" ]; };
          den.default.homeManager = { user, ... }: { says = ask (a: user.hasAspect den.aspects.${a}) [ "x" "only" "tux" ]; };
          expr = {
            igloo = {
              content = ask (k: igloo.environment.etc ? ${k}) [ "x" "only" "also" "a" "b" "fn" "pu" ];
              user = ask (k: igloo.home-manager.users.tux.home.sessionVariables ? ${k}) [ "x" "only" "tux" ];
              has = igloo.says;
            };
            iceberg = {
              content = ask (k: iceberg.environment.etc ? ${k}) [ "x" "only" "also" "a" "b" "fn" "pu" ];
              has = iceberg.says;
            };
            tux = igloo.home-manager.users.tux.says;
          };
        }
      )
    )
    {
      xNone = _: { };
      xFunction = den: { igloo = { host, ... }: { includes = with den.aspects; [ roleA roleB viaFn perUser keep ]; excludes = [ den.aspects.x ]; }; };
      xNestedList = den: { den.aspects.igloo.excludes = [ [ den.aspects.x ] ]; };
      xGlobal = den: { den.aspects.igloo.meta.handleWith = den.lib.aspects.fx.constraints.exclude.global den.aspects.x; };
      xFilter = den: { den.aspects.igloo.meta.handleWith = [ (den.lib.aspects.fx.constraints.filterBy.global (n: (n.name or null) != "x")) ]; };
      xHost = den: { den.aspects.igloo.excludes = [ den.aspects.x ]; };
      xDecl = den: { den.hosts.x86_64-linux.igloo.excludes = [ den.aspects.x ]; };
      xKind = den: { den.schema.host.excludes = [ den.aspects.x ]; };
      # the root: `den.schema.flake` reaches every host. `den.default` is an aspect every entity includes, so an exclude on
      # it stands beside the hosts' own lists and not above them
      xDefault = den: { den.default.excludes = [ den.aspects.x ]; };
      xRoot = den: { den.schema.flake.excludes = [ den.aspects.x ]; };
    };
}
