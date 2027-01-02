# Cells for core/attributes.nix: every reading of an attribute, on the native kernel (gen-graph's orderedContributions)
# and on the prototype (its own channel engine). `expected` is the prototype's reading, and `counted` shows that each
# reading holds something. `arm-*` cells must differ from `expected`.
{ h }:
let
  np = h.np;
  lib = np;
  sys = "x86_64-linux";
  defs = value: [
    {
      file = "fleet.nix";
      inherit value;
    }
  ];
  strings = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
  };
  reads = {
    options = {
      read = strings;
      nixpkgs.hostPlatform = lib.mkOption { type = lib.types.raw; };
      users.users = lib.mkOption {
        type = lib.types.attrsOf lib.types.raw;
        default = { };
      };
      home-manager.users = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submoduleWith { modules = [ { options.read = strings; } ]; });
        default = { };
      };
    };
  };
  evaluate = { modules, ... }: lib.evalModules { modules = [ reads ] ++ modules; };
  hosts =
    lib.mapAttrs
      (_: users: {
        instantiate = evaluate;
        users = lib.genAttrs users (_: { });
      })
      {
        igloo = [
          "tux"
          "pingu"
        ];
        iceberg = [ "tux" ];
        alone = [ ];
      };
  show = v: if builtins.isString v then v else builtins.toJSON v;
  # every host and user reads `ports` in its own class modules
  readers = {
    nixos = { ports, ... }: { read = map show ports; };
    homeManager = { ports, ... }: { read = map show ports; };
    user = { ports, ... }: { read = map show ports; };
  };
  complete =
    aspects:
    lib.genAttrs [ "igloo" "iceberg" "alone" "tux" "pingu" ] (
      n: (aspects.${n} or { }) // { includes = (aspects.${n}.includes or [ ]) ++ [ "readers" ]; }
    )
    // removeAttrs aspects [
      "igloo"
      "iceberg"
      "alone"
      "tux"
      "pingu"
    ]
    // {
      inherit readers;
    };
  kernelOf =
    kernel: c:
    import kernel {
      gen = h.r;
      inherit lib;
      env.homeManagerModules.nixos = { };
      schema = defs { user.classes = lib.mkDefault [ "homeManager" ]; };
      registries.hosts = defs { ${sys} = hosts; };
      aspects = defs (complete c.aspects);
      attributes = defs c.attributes;
    };
  kernel = kernelOf (h.root + "/core/kernel.nix");
  prototype =
    c:
    h.applyCore h.cores.den-core (
      h.genArgs
      // {
        inherit lib;
        inherit (h) terminalOf;
        aspects = complete c.aspects;
        channelsDecl = c.attributes;
        hostsDecl.${sys} = hosts;
        homesDecl = _: { };
        hmNixosModule = { };
        pkgsFor = _: { };
        classesDecl = { };
        forwardsDecl = [ ];
      }
    );
  read =
    core:
    lib.genAttrs (builtins.attrNames hosts) (
      n:
      let
        c = core.outputs.nixosConfigurations.${n}.config;
      in
      {
        host = c.read;
        account = lib.mapAttrs (_: u: u.read) c.users.users;
        home = lib.mapAttrs (_: u: u.read) c.home-manager.users;
      }
    );
  attempt =
    v:
    let
      t = builtins.tryEval (builtins.deepSeq v v);
    in
    if t.success then t.value else "refused";

  base = {
    igloo = {
      ports = "igloo";
      includes = [ "web" ];
    };
    web.ports = [
      "web-a"
      "web-b"
    ];
    iceberg.ports = { host, ... }: "at-${host.name}";
    tux.ports = { host, user, ... }: "${user.name}-on-${host.name}";
  };
  with' = from: aspects: {
    inherit aspects;
    attributes.ports = {
      description = "p";
      inherit from;
    };
  };
  on = f: { host, ... }: f host.name;
  cases = {
    own = with' { } base;
    exposed = with' { host = [ "members" ]; } base;
    peers = with' { host = [ { peers = on (n: n != "alone"); } ]; } base;
    everyone = with' {
      host = [
        "members"
        { all = { host, ... }: true; }
      ];
      user = [ { all = { user, ... }: true; } ];
    } base;
    inherited = with' { user = [ "host" ]; } base;
    pushed = with' {
      host = [
        {
          pushed =
            { host, ... }: if host.name == "igloo" then ({ host, ... }: host.name != "igloo") else null;
          transform = { host, ... }: x: "${x}-from-${host.name}";
        }
      ];
    } base;
    pushed-from-users = with' {
      host = [ { pushed = { user, host, ... }: ({ host, ... }: host.name == "alone"); } ];
    } base;
    transformed = with' {
      host = [
        { transform = { host, ... }: if host.name == "igloo" then (x: "1:${x}") else null; }
        "members"
        { transform = { host, ... }: x: "2:${x}"; }
        { peers = { host, ... }: true; }
      ];
    } base;
    guarded = with' {
      host = [ ({ host, ... }: if host.name == "igloo" then "members" else null) ];
      user = [ "host" ];
    } base;
    pushing-binds = with' {
      user = [ "host" ];
      host = [ ({ host, ... }: { pushed = { user, ... }: ({ host, ... }: true); }) ];
    } { igloo.ports = "igloo"; };
    # a host's aspect applied to each of its users is the users', not the host's
    applied-to-users = with' { } {
      igloo.includes = [
        "each"
        "one"
      ];
      each = { host, user, ... }: { ports = "each-${user.name}"; };
      one = { host, ... }: { ports = "one-${host.name}"; };
    };
    config-value = with' { host = [ { peers = { host, ... }: true; } ]; } {
      igloo.ports = { config, ... }: "sees-${toString (config ? read)}";
    };
    none = with' { } { igloo.ports = null; };
    typed = {
      aspects.igloo.ports = {
        port = 80;
      };
      attributes.ports = {
        description = "p";
        type = lib.types.submodule {
          options.port = lib.mkOption { type = lib.types.int; };
          options.proto = lib.mkOption {
            type = lib.types.str;
            default = "tcp";
          };
        };
      };
    };
  };
  two = {
    ports.description = "p";
    names = {
      description = "n";
      from.host = [ { peers = { host, ... }: true; } ];
    };
  };
  refusals = {
    cycle = {
      attributes = two;
      aspects.igloo = {
        ports = { names, ... }: names;
        names = { ports, ... }: ports;
      };
    };
    ill-typed = cases.typed // {
      aspects.igloo.ports.port = "eighty";
    };
    unbound = with' { } { igloo.ports = { user, ... }: user.name; };
    elsewhere = with' { host = [ { peers = { host, ... }: true; } ]; } {
      igloo.ports = { nonesuch, ... }: nonesuch;
    };
  };
  reads-another = {
    attributes = two;
    aspects.igloo = {
      ports = { names, ... }: map (n: "saw-${n}") names;
      names = "n1";
    };
  };
  unordered = kernelOf (
    h.seedTree "kernel-unordered" (h.root + "/core") "attributes.nix"
      "    lessThan = a: b: scopeNames.\${a} < scopeNames.\${b};\n"
      "    lessThan = a: b: scopeNames.\${b} < scopeNames.\${a};\n"
  );
  # how many values a fleet reads in all
  held =
    r:
    lib.foldl' (n: v: n + builtins.length v) 0 (
      lib.concatMap (x: [ x.host ] ++ builtins.attrValues x.account ++ builtins.attrValues x.home) (
        builtins.attrValues r
      )
    );
  cell = c: {
    expr = read (kernel c);
    expected = read (prototype c);
  };
in
lib.mapAttrs' (n: c: lib.nameValuePair "read-${n}" (cell c)) (cases // { inherit reads-another; })
// {
  # what each case holds, so that an equality above is not between two empty readings
  counted = {
    expr = lib.mapAttrs (_: c: held (read (kernel c)) > 0) cases;
    expected = lib.mapAttrs (_: _: true) cases;
  };
  refused = {
    expr = lib.mapAttrs (_: c: attempt (read (kernel c)) == "refused") refusals;
    expected = lib.mapAttrs (_: _: true) refusals;
  };
  # the order of nodes is what the reading says
  arm-order = {
    expr = read (unordered cases.everyone);
    expected = read (prototype cases.everyone);
  };
}
