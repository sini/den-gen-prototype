# Cells for core/kinds.nix and core/den-kinds.nix: entity registries take raw definitions (den#816), and identity is the
# coordinate (den#843). Every merge cell is read three ways, on a host and on a home:
#   kernel    the registry, given the two modules' definitions
#   oracle    nixpkgs lib.evalModules over an equivalent option tree, given the same two modules
#   premerged the registry, given ONE definition made by merging the two attribute sets before the module system sees
#             them (Den today's deepMergeAttrs in small). The red arm: it must differ from the oracle somewhere.
{ h }:
let
  np = h.np;
  sys = "x86_64-linux";
  load =
    file:
    import file {
      lib = np;
      schema = h.r.schema;
      merge = h.r.merge;
    };
  K = load (h.root + "/core/kinds.nix");
  # the red arm of the identity cells: the coordinate read from the record's own fields
  fromRecord = load (
    h.seed "identity-from-record" (h.root + "/core/kinds.nix") "              inherit kind system;\n" (
      "              kind = instances.\${name}.kind or kind;\n"
      + "              system = instances.\${name}.system or system;\n"
    )
  );
  denKinds = import (h.root + "/core/den-kinds.nix") {
    lib = np;
    env = {
      inherit (h) nixosSystem pkgsFor;
      homeManagerConfiguration = h.hmLib.homeManagerConfiguration;
    };
  };
  defs = file: value: { inherit file value; };
  build = buildWith K;
  buildWith =
    K:
    {
      schema ? [ ],
      registries,
      atCoordinate ? denKinds.atCoordinate,
    }:
    let
      self = K.instantiate {
        schemaDefs = denKinds.schemaDefs ++ schema;
        registryDefs = registries;
        atCoordinate = atCoordinate self;
      };
    in
    self;

  fields = {
    tier = np.mkOption {
      type = np.types.str;
      default = "none";
    };
    tags = np.mkOption {
      type = np.types.listOf np.types.str;
      default = [ ];
    };
  };
  fieldSchema = [
    (defs "fields.nix" {
      host.options = fields;
      home.options = fields;
    })
  ];

  read =
    e:
    if e == null then
      "absent"
    else
      let
        tier = builtins.tryEval e.tier;
      in
      {
        tier = if tier.success then tier.value else "refused";
        inherit (e) tags;
      };
  registryOf = kind: "${kind}s";
  kernel =
    kind: a: b:
    read (
      (build {
        schema = fieldSchema;
        registries.${registryOf kind} = [
          (defs "a.nix" { ${sys} = a; })
          (defs "b.nix" { ${sys} = b; })
        ];
      }).registry.${registryOf kind}.${sys}.e or null
    );
  # Den today's deepMergeAttrs in small: attribute sets merge, lists concatenate, the later scalar stays
  deepMerge =
    a: b:
    a
    // builtins.mapAttrs (
      k: v:
      if a ? ${k} && builtins.isAttrs a.${k} && builtins.isAttrs v then
        deepMerge a.${k} v
      else if a ? ${k} && builtins.isList a.${k} && builtins.isList v then
        a.${k} ++ v
      else
        v
    ) b;
  premerged =
    kind: a: b:
    kernel kind (deepMerge a b) { };
  oracle =
    a: b:
    read (
      (np.evalModules {
        modules = [
          {
            options.at = np.mkOption {
              default = { };
              type = np.types.attrsOf (np.types.submodule { options = fields; });
            };
          }
          { config.at = a; }
          { config.at = b; }
        ];
      }).config.at.e or null
    );

  cases = {
    if-false-entity = [
      { e = np.mkIf false { tier = "x"; }; }
      { }
    ];
    if-false-field = [
      { e.tier = np.mkIf false "x"; }
      { e.tags = [ "t" ]; }
    ];
    default-then-plain = [
      { e.tier = np.mkDefault "low"; }
      { e.tier = "high"; }
    ];
    plain-then-default = [
      { e.tier = "high"; }
      { e.tier = np.mkDefault "low"; }
    ];
    force-then-plain = [
      { e.tier = np.mkForce "won"; }
      { e.tier = "lost"; }
    ];
    plain-then-force = [
      { e.tier = "lost"; }
      { e.tier = np.mkForce "won"; }
    ];
    conflict = [
      { e.tier = "one"; }
      { e.tier = "two"; }
    ];
    lists = [
      { e.tags = [ "a" ]; }
      { e.tags = [ "b" ]; }
    ];
    before-after = [
      { e.tags = np.mkAfter [ "last" ]; }
      {
        e.tags = np.mkMerge [
          [ "mid" ]
          (np.mkBefore [ "first" ])
        ];
      }
    ];
    # the whole entity under a priority: every definition of the entity is ranked, not each field
    default-entity = [
      { e = np.mkDefault { tier = "low"; }; }
      { e.tags = [ "t" ]; }
    ];
  };
  perKind = f: np.genAttrs [ "host" "home" ] f;
  merge = np.mapAttrs' (
    n: c:
    np.nameValuePair "merge-${n}" {
      expr = perKind (kind: kernel kind (builtins.elemAt c 0) (builtins.elemAt c 1));
      expected = perKind (_: oracle (builtins.elemAt c 0) (builtins.elemAt c 1));
    }
  ) cases;
  merge-arms =
    np.mapAttrs'
      (
        n: c:
        np.nameValuePair "arm-premerged-${n}" {
          expr = premerged "host" (builtins.elemAt c 0) (builtins.elemAt c 1);
          expected = oracle (builtins.elemAt c 0) (builtins.elemAt c 1);
        }
      )
      {
        inherit (cases)
          plain-then-default
          force-then-plain
          conflict
          default-entity
          ;
      };

  keys = s: map (n: n.key) s.nodes;
  flat = build {
    registries.hosts = [
      (defs "flat.nix" {
        h1 = {
          system = sys;
          hostName = "one";
        };
      })
      (defs "nested.nix" { ${sys}.h1.description = "both"; })
    ];
  };
  two =
    order:
    keys (build {
      registries.hosts = order [
        (defs "x86.nix" { x86_64-linux.twin = { }; })
        (defs "arm.nix" { aarch64-linux.twin = { }; })
      ];
    });

  # a custom kind whose fields collide with names Den owns
  box = boxWith K;
  boxWith =
    K: fields:
    buildWith K {
      schema = [
        (defs "box.nix" {
          box = {
            registry = "boxes";
            perSystem = true;
            options = np.mapAttrs (
              _: default:
              np.mkOption {
                type = np.types.anything;
                inherit default;
              }
            ) fields;
          };
        })
      ];
      registries.boxes = [ (defs "boxes.nix" { ${sys}.bx = { }; }) ];
    };
  colliding = {
    class.tier = "a";
    system.arch = "x";
    kind = "user";
    key = "host/${sys}/other";
    parent = "nowhere";
  };
  recordOf = s: (builtins.head s.nodes).record;

  contained = build {
    schema = [
      (defs "disk.nix" {
        disk = {
          parent = "host";
          registry = "disks";
          options.size = np.mkOption {
            type = np.types.int;
            default = 1;
          };
        };
      })
    ];
    registries = {
      hosts = [
        (defs "a.nix" {
          ${sys}.h1 = {
            users.tux = { };
            disks.root.size = 2;
          };
        })
        (defs "b.nix" {
          ${sys} = {
            h1.disks.swap = { };
            h2.disks.root = np.mkIf false { };
          };
        })
      ];
      users = [
        (defs "users.nix" {
          tux.shell = np.mkDefault "zsh";
          pingu.shell = "fish";
        })
      ];
    };
  };
  message = v: builtins.tryEval (builtins.deepSeq v "evaluated");
in
merge
// merge-arms
// {
  # a second declaration of one host is a second definition of it, also when one of them omits the system level
  flat-and-nested-are-one = {
    expr = {
      keys = keys flat;
      inherit (flat.registry.hosts.${sys}.h1) hostName description;
    };
    expected = {
      keys = [ "host/${sys}/h1" ];
      hostName = "one";
      description = "both";
    };
  };
  same-name-two-systems = {
    expr = {
      declared = two (x: x);
      reversed = two np.reverseList;
    };
    expected = {
      declared = [
        "host/aarch64-linux/twin"
        "host/${sys}/twin"
      ];
      reversed = [
        "host/aarch64-linux/twin"
        "host/${sys}/twin"
      ];
    };
  };
  colliding-fields-leave-identity = {
    expr = {
      keys = keys (box colliding);
      read = builtins.intersectAttrs colliding (recordOf (box colliding));
    };
    expected = {
      keys = keys (box { });
      read = colliding;
    };
  };
  arm-colliding-fields-read = {
    expr = keys (boxWith fromRecord (removeAttrs colliding [ "system" ]));
    expected = keys (box { });
  };
  # a set `name` is instance data too: the node keeps the name it was declared under
  set-name-leaves-identity =
    let
      s = build { registries.hosts = [ (defs "a.nix" { ${sys}.h1.name = "other"; }) ]; };
    in
    {
      expr = {
        keys = keys s;
        inherit (recordOf s) name;
      };
      expected = {
        keys = [ "host/${sys}/h1" ];
        name = "other";
      };
    };
  contained-kinds = {
    expr = {
      nodes = map (n: { inherit (n) key parent; }) contained.nodes;
      shell = contained.registry.hosts.${sys}.h1.users.tux.shell;
      host = contained.registry.hosts.${sys}.h1.users.tux.host.name;
      size = contained.registry.hosts.${sys}.h1.disks.root.size;
      shared = builtins.attrNames contained.registry.users;
    };
    expected = {
      nodes = [
        {
          key = "host/${sys}/h1";
          parent = null;
        }
        {
          key = "disk/${sys}/h1/root";
          parent = "host/${sys}/h1";
        }
        {
          key = "disk/${sys}/h1/swap";
          parent = "host/${sys}/h1";
        }
        {
          key = "user/${sys}/h1/tux";
          parent = "host/${sys}/h1";
        }
        {
          key = "host/${sys}/h2";
          parent = null;
        }
      ];
      shell = "zsh";
      host = "h1";
      size = 2;
      shared = [
        "pingu"
        "tux"
      ];
    };
  };
  # refusals: each reads `false` (it threw); the control beside it evaluates
  refusals = {
    expr = builtins.mapAttrs (_: v: (message v).success) {
      kind-in-itself = keys (build {
        schema = [
          (defs "x" {
            box = {
              registry = "boxes";
              parent = "box";
            };
          })
        ];
        registries = { };
      });
      kind-isolated = keys (build {
        schema = [ (defs "x" { host.isolated = true; }) ];
        registries.hosts = [ (defs "h" { ${sys}.h1 = { }; }) ];
      });
      unknown-registry = keys (build {
        registries.boxes = [ ];
      });
      strict-undeclared =
        (build {
          schema = [ (defs "x" { host.isStrict = true; }) ];
          registries.hosts = [ (defs "h" { ${sys}.h1.typo = 1; }) ];
        }).registry.hosts.${sys}.h1.typo;
      flat-without-system = keys (build {
        registries.hosts = [ (defs "h" { h1 = { }; }) ];
      });
      control-open =
        (build { registries.hosts = [ (defs "h" { ${sys}.h1.typo = 1; }) ]; })
        .registry.hosts.${sys}.h1.typo;
    };
    expected = {
      kind-in-itself = false;
      kind-isolated = false;
      unknown-registry = false;
      strict-undeclared = false;
      flat-without-system = false;
      control-open = true;
    };
  };
}
