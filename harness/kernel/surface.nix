# What the kernel took over from the prototype or used to drop in silence, over light evaluations: forwards, settings, what
# an instance says itself, `<host>.<user>`, `_`, assignments, provided attributes, lists at a class key. Each `arm-*` is one
# seeded defect and must read otherwise.
{ h }:
let
  np = h.np;
  sys = "x86_64-linux";
  defs = value: [ { file = "cell.nix"; inherit value; } ];
  freeform = { config._module.freeformType = np.types.lazyAttrsOf np.types.raw; };
  marks = { options.marks = np.mkOption { type = np.types.listOf np.types.str; default = [ ]; }; };
  users = { options.home-manager.users = np.mkOption { type = np.types.attrsOf (np.types.submoduleWith { modules = [ freeform marks ]; }); default = { }; }; };
  accounts = { options.users.users = np.mkOption { type = np.types.attrsOf (np.types.submodule freeform); default = { }; }; };
  # `accepting`: whether every host takes what its users write for it
  den = kernel: { hosts ? { igloo.users.tux = { }; }, aspects, accepting ? true, ... }@args: let d = import kernel ({
    gen = h.r;
    lib = np;
    env = { nixosSystem = { modules, ... }: np.evalModules { modules = modules ++ [ freeform marks accounts ]; }; homeManagerModules.nixos = users; };
    registries = { hosts = defs { ${sys} = hosts; }; } // np.optionalAttrs (args ? registry) { users = defs args.registry; };
    aspects = defs aspects;
  } // removeAttrs args [ "hosts" "aspects" "registry" "accepting" ] // {
    schema = args.schema or (defs { user.classes = np.mkDefault [ "homeManager" ]; }) ++ np.optionals accepting (defs { host.includes = [ d.batteries.user-aspects d.batteries.mutual-provider ]; });
  }); in d;
  config = d: host: d.outputs.nixosConfigurations.${host}.config;
  kernelPath = h.root + "/core/kernel.nix";
  mark = m: { marks = [ m ]; };
  sorted = np.sort np.lessThan;
  cells = kernel: {
    # a class of the host delivered as another: merged, and at a path, evaluated with the host's arguments
    forward = {
      expr = let c = config (den kernel {
        classes = defs { mine = { }; boxed.forwardTo = { class = "nixos"; path = [ "box" "inner" ]; }; };
        aspects = { igloo = {
          mine = mark "mine";
          boxed = { config, ... }: { label = "in-${builtins.head config.names}"; };
          nixos.names = [ "igloo" ];
          "den:forwards" = [ { fromClass = "mine"; intoClass = "nixos"; } { fromClass = "boxed"; } ];
        }; };
      }) "igloo"; in { inherit (c) marks; box = c.box.inner.label; };
      expected = { marks = [ "mine" ]; box = "in-igloo"; };
    };
    # an aspect's options read at the host, with a host's value and a default; two definitions of one aspect both declare
    settings = {
      expr = let d = den kernel {
        hosts = { igloo.settings.web.port = 81; iceberg = { }; };
        aspects = np.mkMerge [
          { web."den:settings".port = np.mkOption { type = np.types.int; default = 80; }; igloo.includes = [ "web" ]; iceberg.includes = [ "web" ]; }
          { web."den:settings".tls = np.mkOption { type = np.types.bool; default = true; };
            web.nixos = { host, ... }: { marks = [ "${toString (host.settings.web.port or 0)}-${np.boolToString (host.settings.web.tls or false)}" ]; }; }
        ];
      }; in map (n: let r = builtins.tryEval (builtins.deepSeq (config d n).marks (config d n).marks); in if r.success then r.value else "refused") [ "igloo" "iceberg" ];
      expected = [ [ "81-true" ] [ "80-true" ] ];
    };
    # what a host and a user say themselves
    instance = {
      expr = let c = config (den kernel {
        hosts.igloo = { includes = [ "role" ]; users.tux = { includes = [ "tool" ]; aspect = { homeManager = mark "given"; }; }; };
        aspects = { igloo.nixos = mark "igloo"; tux.homeManager = mark "by-name"; role.nixos = mark "role"; tool.homeManager = mark "tool"; };
      }) "igloo"; in { host = sorted c.marks; user = sorted (c.home-manager.users.tux.marks or [ ]); };
      expected = { host = [ "igloo" "role" ]; user = [ "given" "tool" ]; };
    };
    # `den.aspects.<host>.<user>` is the user's on that host only, and `_` is `provides`
    nested-user = {
      expr = let d = den kernel {
        hosts = { igloo.users.tux = { }; iceberg.users.tux = { }; };
        aspects = { igloo.tux.homeManager = mark "on-igloo"; tux = { homeManager = mark "tux"; _.igloo.nixos = mark "to-igloo"; }; };
      }; in np.genAttrs [ "igloo" "iceberg" ] (n: { host = (config d n).marks; user = sorted (config d n).home-manager.users.tux.marks; });
      expected = { igloo = { host = [ "to-igloo" ]; user = [ "on-igloo" "tux" ]; }; iceberg = { host = [ ]; user = [ "tux" ]; }; };
    };
    # `den.users.<n>.hosts`: by name, by a function; the list is no field of the user
    assigned = {
      expr = let d = den kernel {
        hosts = { igloo.tier = "a"; iceberg.tier = "b"; };
        quietPredicates = true;
        registry = { tux.hosts = [ "igloo" ]; pingu.hosts = [ ({ host, ... }: host.tier == "b") ]; };
        aspects = { tux.homeManager = mark "tux"; pingu.homeManager = mark "pingu"; };
      }; in { users = np.mapAttrs (_: x: builtins.attrNames x.users) d.registry.hosts.${sys}; field = d.registry.hosts.${sys}.igloo.users.tux ? hosts; };
      expected = { users = { igloo = [ "tux" ]; iceberg = [ "pingu" ]; }; field = false; };
    };
    # who gets what an aspect provides: a host's role, a user's role, the aspect's own name, and one provided aspect that
    # provides again (twins/provides.nix holds Den's values)
    provides = {
      expr = let
        give = m: { nixos = mark m; homeManager = mark m; };
        all = np.genAttrs [ "to-hosts" "to-users" "igloo" "tux" ] give;
        of = ofAt true;
        ofAt = accepting: aspects: let c = config (den kernel { inherit accepting aspects; }) "igloo"; in { host = sorted c.marks; user = sorted (c.home-manager.users.tux.marks or [ ]); };
      in {
        host-role = of { igloo.includes = [ "role" ]; role.provides = all; };
        # with nothing accepted, what the host itself brings for its users still lands on it
        host-role-alone = ofAt false { igloo.includes = [ "role" ]; role.provides = all; };
        user-role = of { tux.includes = [ "role" ]; role.provides = all; };
        own-name = of { igloo.includes = [ "role" ]; role.provides.role = give "own"; };
        again = of { igloo.includes = [ "a" ]; a.provides.to-users.includes = [ "b" ]; b.provides.to-hosts = give "b"; };
      };
      expected = {
        host-role = { host = [ "igloo" "to-hosts" "to-users" "tux" ]; user = [ "igloo" "to-hosts" "to-users" "tux" ]; };
        user-role = { host = [ "igloo" "to-hosts" "to-users" "tux" ]; user = [ "igloo" "to-hosts" "to-users" "tux" ]; };
        host-role-alone = { host = [ "to-users" "tux" ]; user = [ "igloo" "to-hosts" "to-users" "tux" ]; };
        own-name = { host = [ "own" ]; user = [ ]; };
        again = { host = [ "b" ]; user = [ "b" ]; };
      };
    };
    # attribute data an aspect provides stays with the user it is evaluated for
    provided-attribute = {
      expr = let c = config (den kernel {
        attributes = defs { ports = { }; };
        aspects = { igloo = { ports = 1; nixos = { ports, ... }: { inherit ports; }; };
          tux = { ports = 3; provides.to-hosts = { ports = 2; }; homeManager = { ports, ... }: { inherit ports; }; }; };
      }) "igloo"; in { host = c.ports; user = c.home-manager.users.tux.ports; };
      expected = { host = [ 1 ]; user = [ 3 2 ]; };
    };
    # what a host denies reaches nobody: not that host, not another, not a home of the user it came from. By the host's aspect
    # or its kind, for user-aspects and mutual-provider each. A host that denies by default refuses, and others build
    admits = {
      expr = let
        d = kind: extra: let k = den kernel {
          hosts = np.genAttrs [ "igloo" "iceberg" ] (_: { users.tux = { }; });
          schema = defs { user.classes = np.mkDefault [ "homeManager" ]; host.admits = kind k; };
          aspects = { tux = { nixos = mark "own"; homeManager = mark "home"; provides.igloo.nixos = mark "provided"; }; igloo.admits = extra k; };
        }; in k;
        read = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused";
        at = c: { host = sorted c.marks; user = sorted c.home-manager.users.tux.marks; };
        of = kind: extra: np.genAttrs [ "igloo" "iceberg" ] (n: read (at (config (d kind extra) n)));
        both = k: [ k.batteries.user-aspects k.batteries.mutual-provider ];
      in {
        none = of (_: { }) (_: { });
        user-aspects = of (_: { }) (k: { deny = [ k.batteries.user-aspects ]; });
        all = of (_: { }) (k: { deny = both k; });
        kind = of (k: { deny = both k; }) (_: { });
        default = of (_: { }) (_: { default = "deny"; });
        allowed = of (_: { }) (k: { default = "deny"; allow = both k; });
      };
      expected = let gets = host: { inherit host; user = [ "home" ]; }; full = gets [ "own" "provided" ]; other = gets [ "own" ]; in {
        none = { igloo = full; iceberg = other; };
        user-aspects = { igloo = gets [ "provided" ]; iceberg = other; };
        all = { igloo = gets [ ]; iceberg = other; };
        kind = { igloo = gets [ ]; iceberg = gets [ ]; };
        default = { igloo = "refused"; iceberg = other; };
        allowed = { igloo = full; iceberg = other; };
      };
    };
    # with the user's own content not accepted at all, what it provides is denied by mutual-provider alone
    admits-provided = {
      expr = let
        of = extra: let k = den kernel {
          accepting = false;
          aspects = { tux = { homeManager = mark "home"; provides.to-hosts.nixos = mark "provided"; }; igloo = { includes = [ "den:batteries:mutual-provider" ]; admits = extra k; }; };
        }; c = config k "igloo"; in { host = c.marks; user = c.home-manager.users.tux.marks; };
      in { none = of (_: { }); denied = of (k: { deny = [ k.batteries.mutual-provider ]; }); };
      expected = { none = { host = [ "provided" ]; user = [ "home" ]; }; denied = { host = [ ]; user = [ "home" ]; }; };
    };
    # Den's own fields are an instance's: a type a configuration builds from `den.schema.user` may declare the same names
    own-type = {
      expr = let
        d = den kernel { aspects = { }; };
        read = v: let r = builtins.tryEval v; in if r.success then r.value else "refused";
      in {
        beside = read (h.r.merge.evalModuleTree { } [
          { options.people = h.r.schema.mkInstanceRegistry { strict = false; specialArgs.lib = np; extraModules = [ ({ name, ... }: { options.userName = np.mkOption { type = np.types.str; default = "own-${name}"; }; }) ]; } d.schema.user; }
          { people.alice = { }; }
        ]).config.people.alice.userName;
        native = read d.registry.hosts.${sys}.igloo.users.tux.userName;
      };
      expected = { beside = "own-alice"; native = "tux"; };
    };
    # of two names of a nested aspect the first definition's stands; two of an aspect at the root are refused
    two-names = {
      expr = let
        read = defs': (import kernel { gen = h.r; lib = np; aspects = map (value: { file = "cell.nix"; inherit value; }) defs'; }).aspects;
        ok = v: (builtins.tryEval v).success;
      in {
        nested = (read [ { a.b.name = "one"; } { a.b.name = "two"; } ]).a.b.name;
        merged = (read [ (np.mkMerge [ { a.b.name = "one"; } { a.b.name = "two"; } ]) ]).a.b.name;
        root = ok (read [ { a.name = "one"; } { a.name = "two"; } ]).a.name;
        forced = (read [ { a.name = "one"; } { a.name = np.mkForce "two"; } ]).a.name;
      };
      expected = { nested = "one"; merged = "one"; root = false; forced = "two"; };
    };
    # an attribute argument with a default gets the attribute, an argument nobody supplies its default
    defaulted = {
      expr = let c = config (den kernel {
        attributes = defs { ports = { }; };
        aspects.igloo = { ports = 1; nixos = { ports ? "none", other ? "none", ... }: { inherit ports other; }; };
      }) "igloo"; in { inherit (c) ports other; };
      expected = { ports = [ 1 ]; other = "none"; };
    };
    class-list = {
      expr = sorted (config (den kernel { aspects.igloo.nixos = [ (mark "one") ({ ... }: mark "two") ]; }) "igloo").marks;
      expected = [ "one" "two" ];
    };
    # one value in two includes lists is one aspect, on the host and in what it lists; two values of one factory are two
    one-value = {
      expr = let
        shared = { name = "shared"; nixos = mark "shared"; };
        made = m: { name = "made"; nixos = mark m; };
        d = den kernel { aspects = { igloo.includes = [ "a" "b" ]; a.includes = [ shared (made "x") ]; b.includes = [ shared (made "y") ]; }; };
      in { marks = sorted (config d "igloo").marks; listed = builtins.length (builtins.filter (a: a.name or null == "shared") d.registry.hosts.${sys}.igloo.aspects); };
      expected = { marks = [ "shared" "x" "y" ]; listed = 1; };
    };
    # what one host brings along is no other's: two values of one factory, each with a class nobody reads that fails. Each
    # host stands beside the other, and so does a host whose user brings the other home. Where one host has both and all it
    # reads agrees, whether they are one is a question to the failing class, as in Den (twins/names.nix, `unread-*`)
    unread-class = {
      expr = let
        shared = v: m: { name = "shared"; nixos = mark m; unread.deep = throw v; };
        d = den kernel {
          classes = defs { unread = { }; };
          accepting = false;
          hosts = { igloo.users.tux = { }; iceberg = { }; both = { }; differ = { }; };
          aspects = {
            a.includes = [ (shared "unread-a" "ok") ]; b.includes = [ (shared "unread-b" "ok") ]; c.includes = [ (shared "unread-c" "other") ];
            igloo.includes = [ "a" ]; tux.includes = [ "b" ]; iceberg.includes = [ "b" ]; both.includes = [ "a" "b" ]; differ.includes = [ "a" "c" ];
          };
        };
        read = n: let r = builtins.tryEval (builtins.deepSeq (config d n).marks (sorted (config d n).marks)); in if r.success then r.value else "failed";
      in np.genAttrs [ "igloo" "iceberg" "both" "differ" ] read;
      expected = { igloo = [ "ok" ]; iceberg = [ "ok" ]; both = "failed"; differ = [ "ok" "other" ]; };
    };
    # two literals of one text are two aspects; one value a host and its user both bring is one on the host
    one-place = {
      expr = let
        shared = { name = "shared"; nixos = mark "shared"; };
        of = args: sorted (config (den kernel args) "igloo").marks;
      in {
        two-places = of { aspects = { igloo.includes = [ "a" "b" ]; a.includes = [ { name = "same"; nixos = mark "x"; } ]; b.includes = [ { name = "same"; nixos = mark "x"; } ]; }; };
        host-and-user = of { aspects = { igloo.includes = [ shared ]; tux.includes = [ shared ]; igloo."den:accepts" = [ { users = [ "tux" ]; } ]; }; };
      };
      expected = { two-places = [ "x" "x" ]; host-and-user = [ "shared" ]; };
    };
    # a user's module on its host reads the user's attribute, and so do the modules it imports (twins/own-attribute.nix)
    own-attribute = {
      expr = let
        reads = { ports, ... }: { marks = map (p: "user-${toString p}") ports; };
        of = nixos: sorted (config (den kernel {
          accepting = false;
          attributes = defs { ports = { }; };
          aspects = {
            igloo = { ports = 1; "den:accepts" = [ { users = [ "tux" ]; } ]; nixos.imports = [ ({ ports, ... }: { marks = map (p: "host-${toString p}") ports; }) ]; };
            tux = { ports = 3; inherit nixos; };
          };
        }) "igloo").marks;
      in {
        plain = of reads; imported = of { imports = [ { imports = [ reads ]; } ]; }; listed = of [ reads ]; returned = of ({ ... }: { imports = [ reads ]; });
        file = of { imports = [ (builtins.toFile "own.nix" "{ ports, ... }: { marks = map (p: \"user-\${toString p}\") ports; }") ]; };
      };
      expected = np.genAttrs [ "plain" "imported" "listed" "returned" "file" ] (_: [ "host-1" "user-3" ]);
    };
    # one file, several owners: another module for each who reads an attribute in it, one module where it reads nothing
    # (twins/own-file.nix)
    own-file = {
      expr = let
        reading = builtins.toFile "reading.nix" "{ ports, ... }: { marks = map (p: \"p\${toString p}\") ports; }";
        plain = builtins.toFile "plain.nix" "{ ... }: { marks = [ \"plain\" ]; }";
        late = builtins.toFile "late.nix" "{ ... }: { imports = [ ({ ports, ... }: { marks = map (p: \"p\${toString p}\") ports; }) ]; }";
        of = { alice ? [ ], tux ? [ ], host ? [ ], more ? { } }: let
          r = builtins.tryEval (let m = sorted (config (den kernel {
            accepting = false;
            hosts.igloo.users = { alice = { }; tux = { }; };
            attributes = defs { ports = { }; };
            aspects = {
              igloo = { ports = 9; "den:accepts" = [ { users = null; } ]; nixos = { imports = host; } // more; };
              alice = { ports = 2; nixos.imports = alice; };
              tux = { ports = 4; nixos.imports = tux; };
            };
          }) "igloo").marks; in builtins.deepSeq m m);
        in if r.success then r.value else "refused";
      in {
        two-users = of { alice = [ reading ]; tux = [ reading ]; };
        twice = of { alice = [ reading reading ]; };
        with-host = of { alice = [ reading ]; host = [ reading ]; };
        plain = of { alice = [ plain ]; tux = [ plain ]; host = [ plain ]; };
        disabled = of { alice = [ reading ]; more.disabledModules = [ reading ]; };
        late = of { alice = [ late ]; tux = [ late ]; };
        late-deep = of { alice = [ { imports = [ { imports = [ late ]; } ]; } ]; host = [ late ]; };
      };
      expected = { two-users = [ "p2" "p4" ]; twice = [ "p2" ]; with-host = [ "p2" "p9" ]; plain = [ "plain" ]; disabled = [ ]; late = [ "p2" "p4" ]; late-deep = [ "p2" "p9" ]; };
    };
    # what a part written in place provides, wherever it stands (twins/part-provides.nix)
    part-provides = {
      expr = let
        to = n: { provides.to-users.homeManager = mark n; };
        of = aspects: let
          r = builtins.tryEval (let c = config (den kernel { accepting = false; aspects = aspects d; }) "igloo"; v = { host = sorted c.marks; user = sorted (c.home-manager.users.tux.marks or [ ]); }; in builtins.deepSeq v v);
          d = den kernel { accepting = false; aspects = aspects d; };
        in if r.success then r.value else "refused";
      in {
        aspect = of (_: { igloo.includes = [ (to "a") (to "b") ]; });
        role = of (_: { igloo.includes = [ "role" ]; role.includes = [ { includes = [ (to "a") ]; } ]; });
        by-name = of (_: { igloo.includes = [ { provides.tux.homeManager = mark "tux"; provides.bob.homeManager = mark "bob"; } ]; });
        # what it provides may hold a part that provides again
        again = of (_: { igloo.includes = [ { provides.to-users = { homeManager = mark "one"; includes = [ (to "two") ]; }; } ]; });
        excluded = of (d: { igloo = { includes = [ "role" ]; excludes = [ d.aspects.role ]; }; role.includes = [ (to "a") ]; });
        # nobody reaches it
        unreached = of (_: { role.includes = [ (to "a") ]; });
        function = of (_: { igloo.includes = [ ({ host, ... }: to "a") ]; });
      };
      expected = {
        aspect = { host = [ ]; user = [ "a" "b" ]; }; role = { host = [ ]; user = [ "a" ]; }; by-name = { host = [ ]; user = [ "tux" ]; };
        again = { host = [ ]; user = [ "one" "two" ]; }; excluded = { host = [ ]; user = [ ]; }; unreached = { host = [ ]; user = [ ]; }; function = "refused";
      };
    };
    # an exclude of one battery call covers what stands below its place, and leaves what another way brings (twins/cuts.nix)
    cut-calls = {
      expr = let
        call = n: { name = "call-${n}"; meta.denOf = { of = "aspects:den:batteries:call"; id = n; once = false; }; nixos = mark n; };
        both = [ (call "red") (call "blue") ];
        red = [ (call "red") ];
        mark' = n: { nixos = mark n; };
        policy = (import (h.root + "/core/policy-api.nix") { lib = np; }).policy;
        brings = x: policy.mkPolicy "brings" ({ host, ... }: map policy.include x);
        of = aspects: extra: let r = builtins.tryEval (let m = (config (den kernel ({ accepting = false; inherit aspects; } // extra)) "igloo").marks; in builtins.deepSeq m (sorted m)); in if r.success then r.value else "refused";
        at = aspects: of aspects { };
      in {
        host = at { igloo = { includes = [ "role" ({ host, ... }: { includes = both; }) ]; excludes = red; }; role.includes = [ { name = "part"; includes = both; } ]; };
        family = at { igloo = { includes = both ++ [ { name = "other"; meta.denOf = { of = "aspects:den:batteries:other"; id = "red"; once = false; }; nixos = mark "other"; } ]; excludes = [ { meta.denOf.of = "aspects:den:batteries:call"; } ]; }; };
        user = at { igloo = { "den:accepts" = [ { users = [ "tux" ]; } ]; excludes = red; }; tux.includes = both; };
        kind = of { igloo.includes = both; } { schema = [ { file = "cell.nix"; value.user.classes = np.mkDefault [ "homeManager" ]; } { file = "cell.nix"; value.host.excludes = red; } ]; };
        role = at { igloo.includes = [ "left" ]; left = { includes = [ "low" ]; excludes = red; }; low.includes = both; };
        beside = at { igloo.includes = [ "left" "low" ]; left = { includes = [ "low" ]; excludes = red; }; low.includes = both; };
        reversed = at { igloo.includes = [ "low" "left" ]; left = { includes = [ "low" ]; excludes = red; }; low.includes = both; };
        policy = at { igloo = { includes = [ (brings both) ]; excludes = red; }; };
        policy-aspect = let d = den kernel { accepting = false; aspects = { igloo = { includes = [ (brings [ "role" ]) (call "blue") ]; excludes = [ d.aspects.role ]; }; role = mark' "role"; }; }; in sorted (config d "igloo").marks;
        policy-role = at { igloo.includes = [ (brings [ { name = "part"; includes = both; excludes = red; } ]) ]; };
        function-part = at { igloo.includes = [ ({ host, ... }: { includes = [ { name = "part"; includes = both; excludes = red; } ]; }) ]; };
        policy-bare = at { igloo.includes = both ++ [ (brings [ { name = "part"; excludes = red; } ]) ]; };
      };
      expected = {
        host = [ "blue" "blue" ]; user = [ "blue" ]; kind = [ "blue" ]; role = [ "blue" ]; policy = [ "blue" ]; policy-aspect = [ "blue" ]; policy-role = [ "blue" ]; function-part = "refused"; policy-bare = [ "blue" "red" ]; family = [ "other" ];
        beside = [ "blue" "red" ]; reversed = [ "blue" "red" ];
      };
    };
    # two declarations of one name at one host are refused, an excluded one claims nothing
    one-name = {
      expr = let
        c = excludes: let d = den kernel { aspects = { igloo = { includes = [ "a" "b" ]; excludes = excludes d; };
          a = { name = "n"; nixos = mark "a"; }; b = { name = "n"; nixos = mark "b"; }; }; }; in config d "igloo";
        read = v: let r = builtins.tryEval (builtins.deepSeq v v); in if r.success then r.value else "refused";
      in { both = read (c (_: [ ])).marks; excluded = read (c (d: [ d.aspects.b ])).marks; };
      expected = { both = "refused"; excluded = [ "a" ]; };
    };
  };
  # the seed is made before the cell is read: a cell may catch errors, and a text that is gone is no wrong build
  armOf = file: cell: from: to: let seeded = h.seedTree "kernel-no-${cell}" (h.root + "/core") file from to; in builtins.seq seeded (cells seeded).${cell};
  arm = armOf "kernel.nix";
in
cells kernelPath
// {
  arm-forward = arm "forward" "{ config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; }" "{ config.label = lib.mkForce \"none\"; config._module.freeformType = lib.types.lazyAttrsOf lib.types.unspecified; }";
  arm-settings = arm "settings" "settings = lib.toList (if v.\"den:settings\" or null == null then [ ] else v.\"den:settings\");" "settings = lib.take 1 (lib.toList (if v.\"den:settings\" or null == null then [ ] else v.\"den:settings\"));";
  arm-instance = arm "instance" "++ lib.optional (statesAspects n && n.lists" "++ lib.optional (false && n.lists";
  arm-nested-user = arm "nested-user" "    ++ nested\n" "";
  arm-provided-attribute = arm "provided-attribute" "lib.genAttrs keys (key: reach.\${key}.members)" "lib.genAttrs keys rootsOf";
  arm-provides = arm "provides" "lib.optionals (nodes.\${key}.kind == \"user\") (givenAbove key names)" "[ ]";
  arm-admits = arm "admits" "admitsBattery host (if a ? users then \"user-aspects\" else \"mutual-provider\") == \"admitted\"" "true";
  arm-admits-provided = arm "admits-provided" "admitsBattery host (if a ? users then \"user-aspects\" else \"mutual-provider\") == \"admitted\"" "true";
  arm-own-type = (cells (h.seedTree "kernel-no-own-type" (h.root + "/core") "den-kinds.nix" "registry = \"users\";" "registry = \"users\"; imports = [ { options.userName = str \"user account name\" \"kind\"; } ];")).own-type;
  arm-two-names = arm "two-names" "(90 + at.position" "(90 - at.position";
  arm-defaulted = arm "defaulted" "!defaulted || attributesDeclared ? \${n}" "!defaulted";
  arm-one-value = arm "one-value" "same.\${id} or id}" "id}";
  # compared over every node of the graph; and over every host at once
  arm-unread-class = (cells (h.seedTree "kernel-no-unread-class" (h.root + "/core") "claims.nix" "valueOf id != null) ids" "valueOf id != null) (facts.nodes ++ ids)")).unread-class;
  arm-unread-class-hosts = arm "unread-class" "lib.findFirst (k: builds ? \${k}) (lib.last above) above;" "\"all\";";
  arm-one-place = arm "one-place" "same.\${id} or id}" "id}";
  arm-part-fast = arm "part-provides" "noPartProvides = parts.given == { };" "noPartProvides = true;";
  # a file keyed by its path alone; keyed by its owner whatever it reads; taken out by its path alone; a reader known as none
  arm-file-path = arm "own-file" "key = madeKey \"file\" source path; imports" "key = path; imports";
  arm-file-owner = arm "own-file" "keyOf = inReader: at: if inReader then" "keyOf = inReader: at: if true then";
  arm-file-disabled = arm "own-file" "lib.concatMap (n: map (kind: { key = madeKey kind n name; }) [ \"reads\" \"brings\" \"file\" ]) (keys ++ builtins.attrNames opened)" "[ ]";
  arm-file-late = arm "own-file" "parted (inReader || reads != [ ])" "parted inReader";
  arm-own-imports = arm "own-attribute" "lib.imap1 (i: bindIn inReader \"\${at}:anon-\${toString i}\") brings" "brings";
  arm-own-host = arm "own-attribute" "(if own then (attributeArgs source given).\${name} else args.\${name})" "args.\${name}";
  arm-part-lost = armOf "kernel.nix" "part-provides" "map (to: givers.\${id}.\${to}) (builtins.filter (to: givers.\${id} ? \${to}) names)" "[ ]";
  arm-part-again = armOf "parts.nix" "part-provides" "++ lib.concatMap lift (builtins.filter provides (partsIn value))" "";
  arm-part-function = armOf "kernel.nix" "part-provides" "inGraph && !own && !late && providesIn out" "false";
  # the entity's own excludes not carried below it; an aspect's not carried; an item judged by the first way that meets it; a
  # policy's include not asked
  arm-cut-entity = armOf "excludes.nix" "cut-calls" "coveredCalls.\${entityAt node} or [ ]" "[ ]";
  arm-cut-way = armOf "cuts.nix" "cut-calls" "{ inherit item; cut = next; }" "{ inherit item cut; }";
  arm-cut-first = armOf "cuts.nix" "cut-calls" "key = s: keyOf [ s.item (cutKey s.cut) ];" "key = s: s.item;";
  arm-cut-family = armOf "cuts.nix" "cut-calls" "(enterValue cut g.items" "(enterValue (builtins.filter (c: c ? id) cut) g.items";
  arm-cut-policy = armOf "effects.nix" "cut-calls" "(row.calls ++ callsOf start.excluded)" "(callsOf start.excluded)";
  arm-one-name = arm "one-name" "claims.guarded (excluded.guarded rowOf projection)" "excluded.guarded rowOf projection";
  arm-class-list = arm "class-list" "prepareClass context meta x) (reservation.definitionsOf value);" "prepareClass context meta x) (lib.take 1 (reservation.definitionsOf value));";
}
