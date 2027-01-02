# Cells for `den.users.<n>.hosts`: tests `core/kernel.nix` against live
# `denful/den@614dec5e` (`h.denSrc`), using `core/conditions.nix` (single `cond` definition)
# and wrong-build red arms (`arm-*`) built via `h.seedTree`.
{ h }:
let
  lib = h.np;
  sys = "x86_64-linux";
  defs = file: value: { inherit file value; };

  condTerm =
    (import (h.root + "/core/conditions.nix") {
      inherit lib;
      gen = h.r;
    }).cond;

  denMain = import (h.denSrc + "/nix");
  evalDen =
    mod:
    (lib.evalModules {
      specialArgs.inputs = {
        nixpkgs = h.nixpkgsPath;
        gen.lib.roster = h.r;
        den = denMain;
      };
      modules = [
        denMain.flakeModule
        mod
      ];
    }).config.den;

  evalKernel =
    kernel:
    {
      schema ? [ ],
      hosts ? [ ],
      users ? [ ],
      homes ? [ ],
      predicates ? { },
      quietPredicates ? false,
      declaredBeside ? { },
    }:
    import kernel {
      gen = h.r;
      inherit
        lib
        predicates
        quietPredicates
        declaredBeside
        ;
      inherit (h) env;
      inherit schema;
      registries = {
        inherit hosts users homes;
      };
    };

  baseUserSchema = {
    user.imports = [
      {
        options.shell = lib.mkOption {
          type = lib.types.str;
          default = "bash";
        };
        options.groups = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
      }
    ];
  };

  baseHosts = {
    ${sys} = {
      igloo.environment = "prod";
      iceberg.environment = "dev";
    };
  };

  denBase = {
    den.schema.user.imports = baseUserSchema.user.imports;
    den.hosts = baseHosts;
  };

  # Wrong builds (must diverge from Den `614dec5e` `expected`):
  # 1. User-side host assignment disabled in `core/den-kinds.nix`.
  noAssignKernel = h.seedTree "user-hosts-no-assign" (
    h.root + "/core"
  ) "den-kinds.nix" "(self.sharedSaying \"user\" \"hosts\")" "{ }";

  # 2. `sharedOnly.user = [ "hosts" ]` cleared -> `hosts` leaks onto delivered host user records.
  noStripKernel = h.seedTree "user-hosts-no-strip" (
    h.root + "/core"
  ) "den-kinds.nix" "sharedOnly.user = [ \"hosts\" ];" "sharedOnly.user = [ ];";

  mkSuite =
    kernel:
    let
      K = evalKernel kernel;
    in
    {
      host-name = {
        expr =
          let
            r =
              (K {
                schema = [ (defs "f.nix" baseUserSchema) ];
                hosts = [ (defs "f.nix" baseHosts) ];
                users = [ (defs "f.nix" { tux.hosts = [ "igloo" ]; }) ];
              }).registry.hosts.${sys};
          in
          {
            igloo = r.igloo.users ? tux;
            iceberg = r.iceberg.users ? tux;
          };
        expected =
          let
            d = evalDen {
              imports = [ denBase ];
              den.users.tux.hosts = [ "igloo" ];
            };
          in
          {
            igloo = d.hosts.${sys}.igloo.users ? tux;
            iceberg = d.hosts.${sys}.iceberg.users ? tux;
          };
      };

      cond-all = {
        expr =
          let
            r =
              (K {
                schema = [ (defs "f.nix" baseUserSchema) ];
                hosts = [ (defs "f.nix" baseHosts) ];
                users = [
                  (defs "f.nix" {
                    alice = {
                      team = "ops";
                      hosts = [
                        (condTerm.all [
                          (condTerm.eq [ "host" "environment" ] "prod")
                          (condTerm.eq [ "user" "team" ] "ops")
                        ])
                      ];
                    };
                  })
                ];
              }).registry.hosts.${sys};
          in
          {
            igloo = r.igloo.users ? alice;
            iceberg = r.iceberg.users ? alice;
          };
        expected =
          let
            d = evalDen (
              { den, ... }:
              {
                imports = [ denBase ];
                den.users.alice = {
                  team = "ops";
                  hosts = [
                    (den.lib.cond.all [
                      (den.lib.cond.eq [ "host" "environment" ] "prod")
                      (den.lib.cond.eq [ "user" "team" ] "ops")
                    ])
                  ];
                };
              }
            );
          in
          {
            igloo = d.hosts.${sys}.igloo.users ? alice;
            iceberg = d.hosts.${sys}.iceberg.users ? alice;
          };
      };

      named-predicate = {
        expr =
          let
            r =
              (K {
                schema = [ (defs "f.nix" baseUserSchema) ];
                hosts = [ (defs "f.nix" baseHosts) ];
                predicates.isProd = { host, ... }: (host.environment or null) == "prod";
                users = [
                  (defs "f.nix" {
                    alice.hosts = [ (condTerm.predicate "isProd") ];
                    bob.hosts = [ (condTerm.predicate "isProd") ];
                  })
                ];
              }).registry.hosts.${sys};
          in
          {
            igloo = builtins.attrNames r.igloo.users;
            iceberg = builtins.attrNames r.iceberg.users;
          };
        expected =
          let
            d = evalDen (
              { den, ... }:
              {
                imports = [ denBase ];
                den.predicates.isProd = { host, ... }: (host.environment or null) == "prod";
                den.users.alice.hosts = [ (den.lib.cond.predicate "isProd") ];
                den.users.bob.hosts = [ (den.lib.cond.predicate "isProd") ];
              }
            );
          in
          {
            igloo = builtins.attrNames d.hosts.${sys}.igloo.users;
            iceberg = builtins.attrNames d.hosts.${sys}.iceberg.users;
          };
      };

      inline-function = {
        expr =
          let
            r =
              (K {
                schema = [ (defs "f.nix" baseUserSchema) ];
                hosts = [ (defs "f.nix" baseHosts) ];
                quietPredicates = true;
                users = [
                  (defs "f.nix" {
                    tux.hosts = [ ({ host, ... }: (host.environment or null) == "prod") ];
                  })
                ];
              }).registry.hosts.${sys};
          in
          {
            igloo = r.igloo.users ? tux;
            iceberg = r.iceberg.users ? tux;
          };
        expected =
          let
            d = evalDen {
              imports = [ denBase ];
              den.migrations.anonymous-predicates.suppressWarnings = true;
              den.users.tux.hosts = [ ({ host, ... }: (host.environment or null) == "prod") ];
            };
          in
          {
            igloo = d.hosts.${sys}.igloo.users ? tux;
            iceberg = d.hosts.${sys}.iceberg.users ? tux;
          };
      };

      mkif-reads-other-host = {
        expr =
          let
            k = K {
              schema = [ (defs "f.nix" baseUserSchema) ];
              hosts = [
                (defs "f.nix" baseHosts)
                (defs "h.nix" {
                  ${sys} = {
                    iceberg.users.bob = { };
                    igloo.users.alice = { };
                  };
                })
              ];
              users = [
                (defs "u.nix" {
                  alice = lib.mkIf (k.registry.hosts.${sys}.iceberg.users ? bob) { shell = "zsh"; };
                })
              ];
            };
          in
          {
            iceberg = builtins.attrNames k.registry.hosts.${sys}.iceberg.users;
            aliceShell = k.registry.hosts.${sys}.igloo.users.alice.shell;
          };
        expected =
          let
            d = evalDen (
              { den, ... }:
              {
                imports = [ denBase ];
                den.users.alice = lib.mkIf (den.hosts.${sys}.iceberg.users ? bob) { shell = "zsh"; };
                den.hosts.${sys} = {
                  iceberg.users.bob = { };
                  igloo.users.alice = { };
                };
              }
            );
          in
          {
            iceberg = builtins.attrNames d.hosts.${sys}.iceberg.users;
            aliceShell = d.hosts.${sys}.igloo.users.alice.shell;
          };
      };

      overlap-both-sides = {
        expr =
          let
            r =
              (K {
                schema = [
                  (defs "f.nix" baseUserSchema)
                  (defs "s.nix" { user.isStrict = true; })
                ];
                hosts = [
                  (defs "f.nix" baseHosts)
                  (defs "h.nix" { ${sys}.igloo.users.tux.shell = "fish"; })
                ];
                users = [
                  (defs "u.nix" {
                    tux = {
                      hosts = [ "igloo" ];
                      shell = lib.mkDefault "zsh";
                      groups = [ "wheel" ];
                    };
                  })
                ];
              }).registry.hosts.${sys};
          in
          {
            names = builtins.attrNames r.igloo.users;
            inherit (r.igloo.users.tux) shell groups;
            hasHosts = r.igloo.users.tux ? hosts;
          };
        expected =
          let
            d = evalDen {
              imports = [ denBase ];
              den.schema.user.isStrict = true;
              den.users.tux = {
                hosts = [ "igloo" ];
                shell = lib.mkDefault "zsh";
                groups = [ "wheel" ];
              };
              den.hosts.${sys}.igloo.users.tux.shell = "fish";
            };
          in
          {
            names = builtins.attrNames d.hosts.${sys}.igloo.users;
            inherit (d.hosts.${sys}.igloo.users.tux) shell groups;
            hasHosts = d.hosts.${sys}.igloo.users.tux ? hosts;
          };
      };

      # a name that is a declared option of `den.users` is refused on the host that lists it, and on no other
      declared-name =
        let
          k = K {
            schema = [ (defs "f.nix" baseUserSchema) ];
            hosts = [
              (defs "f.nix" baseHosts)
              (defs "h.nix" {
                ${sys} = {
                  igloo.users.registry = { };
                  iceberg.users.alice = { };
                };
              })
            ];
            declaredBeside.users = [ "registry" ];
          };
          d = evalDen {
            imports = [ denBase ];
            options.den.users.registry = lib.mkOption { default = { }; };
            config.den.hosts.${sys} = {
              igloo.users.registry = { };
              iceberg.users.alice = { };
            };
          };
          read = hosts: {
            listed = (builtins.tryEval (builtins.deepSeq hosts.igloo.users.registry.shell null)).success;
            other = hosts.iceberg.users.alice.shell;
          };
        in
        {
          expr = read k.registry.hosts.${sys};
          expected = read d.hosts.${sys};
        };

      lazy-unread-host = {
        expr =
          (K {
            schema = [ (defs "f.nix" baseUserSchema) ];
            hosts = [
              (defs "f.nix" baseHosts)
              (defs "g.nix" { ${sys}.glacier.environment = throw "glacier forced"; })
            ];
            users = [
              (defs "u.nix" {
                tux.hosts = [ (condTerm.eq [ "host" "environment" ] "prod") ];
                bob.shell = throw "bob forced";
              })
            ];
          }).registry.hosts.${sys}.igloo.users.tux.shell;
        expected =
          (evalDen (
            { den, ... }:
            {
              imports = [ denBase ];
              den.hosts.${sys}.glacier.environment = throw "glacier forced";
              den.users.tux.hosts = [ (den.lib.cond.eq [ "host" "environment" ] "prod") ];
              den.users.bob.shell = throw "bob forced";
            }
          )).hosts.${sys}.igloo.users.tux.shell;
      };

      refusals =
        let
          fails = x: !(builtins.tryEval (builtins.deepSeq x null)).success;
          kRef =
            extra:
            fails (
              builtins.attrNames (
                (K (
                  {
                    schema = [ (defs "f.nix" baseUserSchema) ];
                    hosts = [ (defs "f.nix" baseHosts) ];
                  }
                  // extra
                )).registry.hosts.${sys}.igloo.users
              )
            );
          dRef =
            mod:
            fails (
              builtins.attrNames (
                (evalDen (
                  { den, ... }:
                  {
                    imports = [
                      denBase
                      (if lib.isFunction mod then mod { inherit den; } else mod)
                    ];
                  }
                )).hosts.${sys}.igloo.users
              )
            );
        in
        {
          expr = {
            unknownHost = kRef { users = [ (defs "u.nix" { tux.hosts = [ "nowhere" ]; }) ]; };
            ambiguousHost = kRef {
              hosts = [
                (defs "f.nix" baseHosts)
                (defs "a.nix" { aarch64-linux.igloo = { }; })
              ];
              users = [ (defs "u.nix" { tux.hosts = [ "igloo" ]; }) ];
            };
            missingPredicate = kRef {
              users = [ (defs "u.nix" { tux.hosts = [ (condTerm.predicate "missing") ]; }) ];
            };
            nonBoolPredicate = kRef {
              predicates.bad = _: "not-a-bool";
              users = [ (defs "u.nix" { tux.hosts = [ (condTerm.predicate "bad") ]; }) ];
            };
            nonListHosts = kRef { users = [ (defs "u.nix" { tux.hosts = "igloo"; }) ]; };
            readsHostUsers = kRef {
              predicates.cyc = { host, ... }: host.users ? tux;
              users = [ (defs "u.nix" { tux.hosts = [ (condTerm.predicate "cyc") ]; }) ];
            };
            misspelledField = kRef {
              users = [ (defs "u.nix" { tux.hosts = [ (condTerm.eq [ "host" "enviroment" ] "prod") ]; }) ];
            };
          };
          expected = {
            unknownHost = dRef { den.users.tux.hosts = [ "nowhere" ]; };
            ambiguousHost = dRef {
              den.hosts.aarch64-linux.igloo = { };
              den.users.tux.hosts = [ "igloo" ];
            };
            missingPredicate = dRef (
              { den }: { den.users.tux.hosts = [ (den.lib.cond.predicate "missing") ]; }
            );
            nonBoolPredicate = dRef (
              { den }:
              {
                den.predicates.bad = _: "not-a-bool";
                den.users.tux.hosts = [ (den.lib.cond.predicate "bad") ];
              }
            );
            nonListHosts = dRef { den.users.tux.hosts = "igloo"; };
            readsHostUsers = dRef (
              { den }:
              {
                den.predicates.cyc = { host, ... }: host.users ? tux;
                den.users.tux.hosts = [ (den.lib.cond.predicate "cyc") ];
              }
            );
            misspelledField = dRef (
              { den }:
              {
                den.users.tux.hosts = [ (den.lib.cond.eq [ "host" "enviroment" ] "prod") ];
              }
            );
          };
        };
    };

  good = mkSuite (h.root + "/core/kernel.nix");
  # the seed is made before a cell is read: a cell may catch errors, and a text that is gone is no wrong build
  noAssign = builtins.seq noAssignKernel (mkSuite noAssignKernel);
  noStrip = builtins.seq noStripKernel (mkSuite noStripKernel);
in
good
// {
  arm-host-name = noAssign.host-name;
  arm-cond-all = noAssign.cond-all;
  arm-named-predicate = noAssign.named-predicate;
  arm-inline-function = noAssign.inline-function;
  arm-strip-hosts = {
    expr = builtins.seq noStrip (builtins.tryEval (builtins.deepSeq noStrip.overlap-both-sides.expr null)).success;
    expected = true;
  };
  arm-refusals = noAssign.refusals;
}
