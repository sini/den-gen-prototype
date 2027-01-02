# Cells for what an entity receives: pre-order, class modules that read entities at any depth, labels and module keys.
#
# Each fixture is one fleet given to two cores: the native kernel, and the prototype (core/den-core.nix), whose own
# walks and 26-entry table the kernel replaces with Gen's. Class content is evaluated by a small module system of its
# own (`marks`), so a cell reads every delivered module in delivery order. `arm-*` cells must differ from `expected`.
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

  marks = {
    options = {
      marks = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      nixpkgs.hostPlatform = lib.mkOption { type = lib.types.raw; };
      users.users = lib.mkOption {
        type = lib.types.attrsOf lib.types.raw;
        default = { };
      };
      home-manager.users = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submoduleWith { modules = [ marks ]; });
        default = { };
      };
    };
  };
  evaluate = { modules, ... }: lib.evalModules { modules = [ marks ] ++ modules; };

  # one fleet: hosts igloo (tux, pingu) and iceberg (tux), and a standalone home
  hostsWith = lib.mapAttrs (
    _: users: {
      instantiate = evaluate;
      users = lib.genAttrs users (_: { });
    }
  );
  fleetHosts = hostsWith {
    igloo = [
      "tux"
      "pingu"
    ];
    iceberg = [ "tux" ];
  };
  homeDecl = {
    solo = {
      instantiate = evaluate;
      pkgs = { };
    };
  };
  kernelOf =
    kernel:
    {
      aspects,
      hosts ? fleetHosts,
      homes ? homeDecl,
      extra ? { },
      # whether every host takes what its users write for it
      accepting ? true,
    }:
    let d = import kernel (
      {
        gen = h.r;
        inherit lib;
        env.homeManagerModules.nixos = { };
        schema = defs { user.classes = lib.mkDefault [ "homeManager" ]; } ++ lib.optionals accepting (defs { host.includes = [ d.batteries.user-aspects d.batteries.mutual-provider ]; });
        registries = {
          hosts = defs { ${sys} = hosts; };
          homes = defs { ${sys} = homes; };
        };
        aspects = defs aspects;
      }
      // extra
    ); in d;
  kernel = kernelOf (h.root + "/core/kernel.nix");
  prototype =
    {
      aspects,
      hosts ? fleetHosts,
      homes ? homeDecl,
    }:
    h.applyCore h.cores.den-core (
      h.genArgs
      // {
        inherit lib aspects;
        inherit (h) terminalOf;
        hostsDecl.${sys} = hosts;
        homesDecl = _: { ${sys} = homes; };
        pkgsFor = _: { };
        classesDecl = { };
        forwardsDecl = [ ];
      }
    );
  # every mark, by the evaluation it landed in
  read =
    core:
    let
      host = n: core.outputs.nixosConfigurations.${n};
      of = c: {
        own = c.marks;
        account = lib.mapAttrs (_: u: u.marks or [ ]) c.users.users;
        home = lib.mapAttrs (_: u: u.marks) c.home-manager.users;
      };
    in
    {
      igloo = of (host "igloo").config;
      iceberg = of (host "iceberg").config;
      solo = core.outputs.homeConfigurations.solo.config.marks;
    };
  sorted = lib.mapAttrsRecursive (_: v: if builtins.isList v then lib.sort lib.lessThan v else v);

  mark = s: { marks = [ s ]; };
  shown =
    c:
    builtins.concatStringsSep "," (
      map (k: "${k}=${if c.${k} == null then "null" else c.${k}.name}") (
        builtins.filter (k: c ? ${k}) [
          "home"
          "host"
          "user"
        ]
      )
    );

  # ---- the class table: every pattern over { home, host, user } with each formal absent, required or defaulted
  patterns = lib.filter (p: p != { }) (
    lib.cartesianProduct {
      home = [
        ""
        "home"
        "home ? null"
      ];
      host = [
        ""
        "host"
        "host ? null"
      ];
      user = [
        ""
        "user"
        "user ? null"
      ];
    }
  );
  patternName =
    p:
    builtins.concatStringsSep "," (
      builtins.filter (s: s != "") [
        p.home
        p.host
        p.user
      ]
    );
  # a pattern is syntax, so each function is written out and imported
  lambda =
    p:
    import (
      builtins.toFile "pattern.nix" "f: { ${
        lib.concatMapStrings (s: "${s}, ") (
          builtins.filter (s: s != "") [
            p.home
            p.host
            p.user
          ]
        )
      }... }@c: f c"
    );
  tableAspects =
    let
      named = builtins.filter (p: patternName p != "") patterns;
      nameOf = p: "t-${builtins.replaceStrings [ " ? null" "," ] [ "Q" "-" ] (patternName p)}";
    in
    lib.listToAttrs (
      map (
        p:
        lib.nameValuePair (nameOf p) (
          lib.genAttrs [ "nixos" "homeManager" "user" ] (
            class:
            lambda p (
              c:
              mark "${class}:${patternName p}:${
                shown (
                  builtins.intersectAttrs {
                    home = null;
                    host = null;
                    user = null;
                  } c
                )
              }"
            )
          )
        )
      ) named
    )
    // lib.genAttrs [ "igloo" "iceberg" "tux" "pingu" "solo" ] (_: {
      includes = map nameOf named;
    });

  # ---- pre-order
  diamond = {
    igloo = {
      nixos = mark "igloo";
      includes = [
        "c"
        "b"
      ];
    };
    c = {
      nixos = mark "c";
      includes = [ "d" ];
    };
    b = {
      nixos = mark "b";
      includes = [ "d" ];
    };
    d.nixos = mark "d";
    # a parametric aspect stands where it is included
    b2 = { host, ... }: { nixos = mark "b2@${host.name}"; };
  };
  diamondP = diamond // {
    igloo = diamond.igloo // {
      includes = [
        "c"
        "b2"
        "b"
      ];
    };
  };
  only = c: (read c).igloo.own;
  # what an evaluation holds, whatever the order: contents are promised, list order is not
  held = c: lib.sort lib.lessThan (only c);

  # ---- class modules that read `host`, at a top-level aspect, a nested one, a nested one that is parametric, and in
  # what a parametric aspect returns
  nested = {
    igloo.includes = [
      "top"
      "vz/pod"
      "vz/box/inner"
      "gives"
    ];
    top.nixos = { host, ... }: mark "top@${host.name}";
    vz = {
      pod.nixos = { host, ... }: mark "pod@${host.name}";
      box.inner = { host, ... }: { nixos = mark "inner@${host.name}"; };
    };
    gives = { host, ... }: {
      nixos = { config, ... }: mark "gives@${host.name}:${toString (config ? marks)}";
    };
  };

  # ---- labels and keys
  labelsOf =
    c:
    lib.sort lib.lessThan (
      map (d: d.file) c.outputs.nixosConfigurations.igloo.options.marks.definitionsWithLocations
    );
  labelled = {
    igloo = {
      nixos = mark "own";
      includes = [
        "monitoring/exporter"
        "param"
        "paramModule"
        "closure"
      ];
    };
    monitoring.exporter.nixos = mark "nested";
    param = { host, ... }: { nixos = mark "param"; };
    paramModule = { host, ... }: { nixos = { config, ... }: mark "param-module"; };
    closure.nixos = { host, ... }: mark "closure";
  };
  # two members that resolve to one account name share one Home Manager evaluation: what is one node of the graph
  # arrives there once, what was applied to each member arrives for each
  shared = {
    hosts.igloo = {
      instantiate = evaluate;
      users = {
        tux.userName = "same";
        pingu.userName = "same";
      };
    };
    homes = { };
    aspects = {
      tux.includes = [
        "role"
        "each"
      ];
      pingu.includes = [
        "role"
        "each"
      ];
      role.homeManager = mark "role";
      each.homeManager = { user, ... }: mark "each-${user.name}";
    };
  };
  sharedHome =
    c: lib.sort lib.lessThan c.outputs.nixosConfigurations.igloo.config.home-manager.users.same.marks;

  # ---- red arms: the kernel with one line changed
  mutant =
    name: from: to:
    kernelOf (h.seedTree name (h.root + "/core") "kernel.nix" from to);
  shortlex = mutant "kernel-shortlex" "      order = \"preorder\";\n" "";
  unkeyed =
    mutant "kernel-unkeyed" "lib.optionalAttrs (builtins.isString element || call != null) {"
      "lib.optionalAttrs false {";
  unlabelled =
    mutant "kernel-unlabelled"
      "    _file = label;\n    imports = if isLocated d then d.imports else [ (unlocated d) ];\n"
      "    imports = [ d ];\n";
  order = c: map (e: e.id or e) c.graph.projected.nodes."host/${sys}/igloo".elementIds.nixos;
  tried = v: (builtins.tryEval (builtins.deepSeq v v)).success;
in
{
  table = {
    expr = sorted (
      read (kernel {
        accepting = false;
        aspects = tableAspects;
      })
    );
    expected = sorted (
      read (prototype {
        aspects = tableAspects;
      })
    );
  };
  # the reading behind `table` is not empty: how many marks each evaluation holds
  table-count = {
    expr = lib.mapAttrsRecursive (_: builtins.length) (
      read (kernel {
        accepting = false;
        aspects = tableAspects;
      })
    );
    expected = lib.mapAttrsRecursive (_: builtins.length) (
      read (prototype {
        aspects = tableAspects;
      })
    );
  };
  # one pattern fewer is seen
  arm-table = {
    expr = sorted (
      read (kernel {
        aspects = removeAttrs tableAspects [ "t-host" ] // {
          t-host = { };
        };
      })
    );
    expected = sorted (
      read (prototype {
        aspects = tableAspects;
      })
    );
  };

  preorder = {
    expr = only (kernel {
      aspects = diamond;
    });
    expected = [
      "b"
      "d"
      "c"
      "igloo"
    ];
  };
  preorder-parametric = {
    expr = only (kernel {
      aspects = diamondP;
    });
    expected = [
      "b"
      "b2@igloo"
      "d"
      "c"
      "igloo"
    ];
  };
  arm-preorder = {
    expr = only (shortlex {
      aspects = diamond;
    });
    expected = [
      "b"
      "d"
      "c"
      "igloo"
    ];
  };

  nested-reads-host = {
    expr = held (kernel {
      aspects = nested;
    });
    expected = [
      "gives@igloo:1"
      "inner@igloo"
      "pod@igloo"
      "top@igloo"
    ];
  };
  # the same aspects on the prototype
  arm-nested-reads-host = {
    expr = held (prototype {
      aspects = nested;
    });
    expected = [
      "gives@igloo:1"
      "inner@igloo"
      "pod@igloo"
      "top@igloo"
    ];
  };

  labels = {
    expr = labelsOf (kernel {
      aspects = labelled;
    });
    expected = [
      "nixos@closure/{host=igloo}"
      "nixos@igloo"
      "nixos@monitoring/exporter"
      "nixos@param/{host=igloo}"
      "nixos@paramModule/{host=igloo}"
    ];
  };
  arm-labels = {
    expr = labelsOf (unlabelled {
      aspects = labelled;
    });
    expected = labelsOf (kernel {
      aspects = labelled;
    });
  };
  shared-home = {
    expr = sharedHome (kernel shared);
    expected = [
      "each-pingu"
      "each-tux"
      "role"
    ];
  };
  arm-shared-home = {
    expr = sharedHome (unkeyed shared);
    expected = [
      "each-pingu"
      "each-tux"
      "role"
    ];
  };

  # what a user provides reaches the hosts it names, what a host provides its users, also from an included aspect
  provides = {
    expr =
      let
        c = read (kernel {
          aspects = {
            tux = {
              provides.to-hosts = { host, user, ... }: { nixos = mark "to-hosts:${user.name}@${host.name}"; };
              provides.igloo.nixos = mark "to-igloo";
              includes = [ "shared" ];
            };
            shared.provides.to-hosts.os = mark "shared-os";
            igloo.provides = {
              to-users = { user, ... }: { homeManager = mark "to-users:${user.name}"; };
              pingu.user = mark "to-pingu";
            };
          };
        });
      in
      sorted { inherit (c) igloo iceberg; };
    expected = {
      igloo = {
        own = [
          "shared-os"
          "to-hosts:tux@igloo"
          "to-igloo"
        ];
        account = {
          pingu = [ "to-pingu" ];
          tux = [ ];
        };
        home = {
          pingu = [ "to-users:pingu" ];
          tux = [ "to-users:tux" ];
        };
      };
      iceberg = {
        own = [
          "shared-os"
          "to-hosts:tux@iceberg"
        ];
        account.tux = [ ];
        home = { };
      };
    };
  };

  # a custom kind (den#843): its instances are built and read by its aspects; fields named like Den's own (`class`,
  # `system`) are its data and change nothing
  custom-kind =
    let
      box =
        options:
        kernel {
          hosts = { };
          homes = { };
          aspects = {
            bx = {
              boxed = mark "own";
              includes = [
                "reads"
                "closure"
              ];
            };
            reads = { box, ... }: { boxed = mark "reads:${box.name}"; };
            closure.boxed = { box, ... }: mark "closure:${box.name}";
          };
          extra = {
            classes = defs { boxed.description = "a box"; };
            schema = defs {
              box = {
                registry = "boxes";
                perSystem = true;
                realize = coordinate: _: {
                  class = "boxed";
                  instantiate = evaluate;
                  intoAttr = [
                    "boxes"
                    "${builtins.head coordinate.path}-${coordinate.system}"
                  ];
                };
                inherit options;
              };
            };
            registries.boxes = defs { ${sys}.bx = { }; };
          };
        };
      data =
        default:
        lib.mkOption {
          type = lib.types.anything;
          inherit default;
        };
      colliding = {
        class = data { tier = "a"; };
        system = data "not-a-platform";
        kind = data "user";
      };
      seen = c: lib.mapAttrs (_: b: lib.sort lib.lessThan b.config.marks) c.outputs.boxes;
    in
    {
      expr = {
        plain = seen (box { });
        colliding = seen (box colliding);
        read = builtins.intersectAttrs colliding (box colliding).registry.boxes.${sys}.bx;
      };
      expected = rec {
        plain."bx-${sys}" = [
          "closure:bx"
          "own"
          "reads:bx"
        ];
        colliding = plain;
        read = {
          class.tier = "a";
          system = "not-a-platform";
          kind = "user";
        };
      };
    };
  # a host that takes what its users write takes it for its class: only what no host takes is left
  undelivered-accepted = {
    expr =
      map
        (u: [
          u.node
          u.class
          u.from
        ])
        (
          builtins.filter (u: u.node != "home/${sys}/solo")
            (kernel {
              aspects = {
                tux.nixos = mark "taken";
                tux.darwin = mark "lost";
                pingu.homeManager = mark "kept";
              };
            }).undelivered
        );
    expected =
      map
        (h: [
          "user/${sys}/${h}/tux"
          "darwin"
          [ "darwin@tux" ]
        ])
        [
          "iceberg"
          "igloo"
        ];
  };
  # content written where nothing builds its class is named
  undelivered = {
    expr =
      builtins.filter (u: u.node != "home/${sys}/solo")
        (kernel {
          accepting = false;
          aspects = {
            tux.nixos = mark "lost";
            pingu.homeManager = mark "kept";
          };
        }).undelivered;
    expected =
      map
        (host: {
          node = "user/${sys}/${host}/tux";
          class = "nixos";
          from = [ "nixos@tux" ];
        })
        [
          "iceberg"
          "igloo"
        ];
  };
  # what Den documents and this kernel does not do is refused by name, not dropped
  unsupported = {
    expr = lib.mapAttrs (_: c: tried (read (kernel ({ aspects = { }; } // c)))) {
      instance-includes.hosts = fleetHosts // {
        igloo = fleetHosts.igloo // {
          includes = [ { } ];
        };
      };
      instance-aspect.hosts = fleetHosts // {
        igloo = fleetHosts.igloo // {
          aspect = { };
        };
      };
      user-assignment.extra.registries = {
        hosts = defs { ${sys} = fleetHosts; };
        homes = defs { ${sys} = homeDecl; };
        users = defs { tux.hosts = [ "igloo" ]; };
      };
      control = { };
    };
    expected = {
      instance-includes = true;
      instance-aspect = true;
      user-assignment = true;
      control = true;
    };
  };
  # one name on two systems is two entities and two outputs
  same-name-two-systems = {
    expr =
      lib.mapAttrs (_: c: c.config.marks)
        (kernel {
          homes = { };
          aspects.twin.includes = [ "reads" ];
          aspects.reads.nixos = { host, ... }: mark "${host.name}:${host.system}";
          extra.registries.hosts = defs (
            lib.genAttrs [ sys "aarch64-linux" ] (_: {
              twin.instantiate = evaluate;
            })
          );
        }).outputs.nixosConfigurations;
    expected = {
      "twin@${sys}" = [ "twin:${sys}" ];
      "twin@aarch64-linux" = [ "twin:aarch64-linux" ];
    };
  };

  # an aspect written in two files, one of them conditional, is one aspect
  two-definitions = {
    expr = lib.sort lib.lessThan (
      only (kernel {
        aspects = { };
        extra.aspects = [
          {
            file = "a.nix";
            value.igloo.nixos = mark "a";
          }
          {
            file = "b.nix";
            value.igloo = lib.mkIf true { nixos = { host, ... }: mark "b@${host.name}"; };
          }
          {
            file = "c.nix";
            value.igloo = lib.mkIf false { nixos = mark "c"; };
          }
        ];
      })
    );
    expected = [
      "a"
      "b@igloo"
    ];
  };
  # Den today: a defaulted argument nobody supplies takes its default
  defaulted-argument = {
    expr = only (kernel {
      aspects.igloo.nixos =
        {
          config,
          nonesuch ? "default",
          ...
        }:
        mark nonesuch;
    });
    expected = only (prototype {
      aspects.igloo.nixos =
        {
          config,
          nonesuch ? "default",
          ...
        }:
        mark nonesuch;
    });
  };
  # a class module's argument that is no kind and not declared to the kernel is refused; declared, it is the module
  # system's
  undeclared-argument =
    let
      aspects.igloo.nixos = { nonesuch, ... }: mark "x";
      supplied.igloo = {
        nixos = { nonesuch, ... }: mark nonesuch;
        includes = [ "gives" ];
      };
      supplied.gives.nixos._module.args.nonesuch = "given";
    in
    {
      expr = {
        refused =
          !(tried (
            only (kernel {
              inherit aspects;
            })
          ));
        declared = only (kernel {
          aspects = supplied;
          extra.moduleArgs = [ "nonesuch" ];
        });
      };
      expected = {
        refused = true;
        declared = [ "given" ];
      };
    };
}
