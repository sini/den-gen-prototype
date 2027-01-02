# What `den.lib.aspects.resolve` says of an entity, beside what the same entity is built from, for every kind of effect and
# every place it can be written at. One cell is one program; it reads
#   host, hostHm   resolve "nixos" and "homeManager" of the host         built    the host's own configuration
#   user, userHm   the same of its user tux                              builtHm  tux's home there, builtUser its account
# Den 614dec5e and this core must agree on each of them.
{ denTest, lib, ... }:
let
  effects = [
    "include"
    "nixos"
    "homeManager"
    "user"
    "os"
    "at"
    "atClass"
    "route"
    "declared"
    "nested"
  ];
  places = [
    "host"
    "hostKind"
    "user"
    "userKind"
    "default"
    "record"
  ];
  plain = [
    "plain"
    "os"
    "userOs"
    "userUser"
    "toUsers"
    "toHosts"
    "toHostsAccepted"
    "userAspects"
    "defineUser"
    "primaryUser"
    "shell"
    "hostname"
    "defaults"
    "forward"
    "declared"
    "binding"
    "excluded"
    "twoUsers"
    "acceptedNixos"
    "acceptedInclude"
  ];
  program =
    {
      is ? "",
      effect ? "",
      place ? "",
    }:
    denTest (
      {
        den,
        igloo,
        tuxHm,
        ...
      }:
      let
        p = den.lib.policy;
        host = den.hosts.x86_64-linux.igloo;
        user = host.users.tux;
        k = s: { boot.kernelModules = [ "x-${s}" ]; };
        h = s: { home.sessionPath = [ "x-${s}" ]; };
        all = s: {
          nixos = k "${s}-nixos";
          homeManager = h "${s}-hm";
          user.extraGroups = [ "x-${s}-user" ];
          os = k "${s}-os";
        };
        re = den.lib.resolveEntity;
        res = den.lib.aspects.resolve;
        strings = lib.types.listOf lib.types.str;
        ev =
          class: t:
          (lib.evalModules {
            specialArgs.pkgs = { };
            modules = [
              (res class t)
              {
                options.boot.kernelModules = lib.mkOption {
                  type = strings;
                  default = [ ];
                };
                options.home = lib.mkOption {
                  default = { };
                  type = lib.types.submodule {
                    freeformType = lib.types.lazyAttrsOf lib.types.anything;
                    options.sessionPath = lib.mkOption {
                      type = strings;
                      default = [ ];
                    };
                  };
                };
                options.extraGroups = lib.mkOption {
                  type = strings;
                  default = [ ];
                };
                options.networking = lib.mkOption {
                  type = lib.types.lazyAttrsOf lib.types.raw;
                  default = { };
                };
                options.users.users = lib.mkOption {
                  type = lib.types.lazyAttrsOf (
                    lib.types.submodule {
                      freeformType = lib.types.lazyAttrsOf lib.types.raw;
                      options.extraGroups = lib.mkOption {
                        type = strings;
                        default = [ ];
                      };
                    }
                  );
                  default = { };
                };
                config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
              }
            ];
          }).config;
        marks = c: lib.sort builtins.lessThan (lib.filter (lib.hasPrefix "x-") c);
        seen =
          c:
          lib.filterAttrs (_: v: v != [ ] && v != { }) {
            nixos = marks c.boot.kernelModules;
            hm = marks (c.home.sessionPath or [ ]);
            home = lib.optionals (c.home ? username) [ c.home.username ];
            user = marks (c.extraGroups or [ ]);
            accounts = lib.mapAttrs (_: u: marks (u.extraGroups or [ ])) (lib.filterAttrs (n: _: n == "tux" || n == "pingu") c.users.users);
          };
        try =
          v:
          let
            r = builtins.tryEval (builtins.deepSeq v v);
          in
          if r.success then r.value else "STOPS";
        body =
          { host, ... }@ctx:
          {
            include = [ (p.include (all "e")) ];
            nixos = [
              (p.provide {
                class = "nixos";
                module = k "e";
              })
            ];
            homeManager = [
              (p.provide {
                class = "homeManager";
                module = h "e";
              })
            ];
            user = [
              (p.provide {
                class = "user";
                module.extraGroups = [ "x-e" ];
              })
            ];
            os = [
              (p.provide {
                class = "os";
                module = k "e";
              })
            ];
            at = [ (p.include.at host (all "e")) ];
            route = [
              (p.route {
                fromClass = "extra";
                intoClass = "nixos";
              })
              (p.include { extra = k "routed"; })
            ];
            atClass = [ (p.include.atClass "homeManager" host (all "e")) ];
            declared = [ (p.include den.aspects.role) ];
            nested = [
              (p.include {
                includes = [
                  (all "e")
                  ({ host, ... }: all "f-${host.name}")
                ];
              })
            ];
          }
          .${effect};
        given = p.mkPolicy "given" (
          { host, user, ... }:
          [
            (if is == "acceptedNixos" then p.provide { class = "nixos"; module = k "p"; } else p.include (all "p"))
          ]
        );
        policy = p.mkPolicy "effect" (
          if place == "user" || place == "userKind" then ({ host, user, ... }@c: body c) else ({ host, ... }@c: body c)
        );
        at = q: lib.optional (place == q) policy;
        on = lib.optional;
        t = re "host" { inherit host; };
        u = re "user" { inherit host user; };
      in
      {
        den.hosts.x86_64-linux.igloo = {
          users.tux = { };
        }
        // lib.optionalAttrs (is == "twoUsers") {
          users = {
            tux = { };
            pingu = { };
          };
        }
        // lib.optionalAttrs (place == "record") { includes = [ policy ]; };
        den.schema.host.includes = at "hostKind";
        den.schema.user.includes = at "userKind";
        den.default = lib.mkMerge [
          { includes = at "default"; }
          (lib.mkIf (is == "defaults") (all "d"))
        ];
        den.classes.extra.description = "one more";
        den.policies = lib.optionalAttrs (is == "declared") {
          decl = { host, ... }: [ (p.include (all "decl")) ];
        };
        den.aspects.role = all "role";
        den.aspects.pingu = all "pingu";
        den.aspects.tux = {
          nixos = k "tux";
          homeManager = h "tux";
          includes = at "user" ++ on (lib.hasPrefix "accepted" is) given;
          user.extraGroups = lib.optional (is == "userUser") "x-tux";
          os = lib.optionalAttrs (is == "userOs") (k "tux-os");
          provides = lib.optionalAttrs (is == "toHosts" || is == "toHostsAccepted") { to-hosts = all "gives"; };
        };
        den.aspects.igloo = {
          nixos = k "igloo";
          homeManager = h "igloo-hm";
          extra = k "own-extra";
          os = lib.optionalAttrs (is == "os") (k "os");
          provides = lib.optionalAttrs (is == "toUsers") { to-users = all "gives"; };
          excludes = on (is == "excluded") den.aspects.role;
          includes =
            at "host"
            ++ on (is == "excluded" || effect == "declared") den.aspects.role
            ++ on (is == "declared") den.policies.decl
            ++ on (is == "toHostsAccepted") den.batteries.mutual-provider
            ++ on (is == "userAspects" || is == "acceptedNixos" || is == "acceptedInclude") den.batteries.user-aspects
            ++ on (is == "defineUser") den.batteries.define-user
            ++ on (is == "primaryUser") den.batteries.primary-user
            ++ on (is == "shell") (den.batteries.user-shell "fish")
            ++ on (is == "hostname") den.batteries.hostname
            ++ on (is == "binding") (p.mkPolicy "binds" ({ host, ... }: [ (p.resolve { site = "x-bound"; }) ]))
            ++ on (is == "forward") (
              den.batteries.forward {
                each = lib.singleton "extra";
                fromClass = _: "extra";
                intoClass = _: "nixos";
                intoPath = _: [ ];
                fromAspect = _: { extra = k "forwarded"; };
              }
            );
        };
        expr = builtins.mapAttrs (_: try) {
          host = seen (ev "nixos" t);
          hostHm = seen (ev "homeManager" t);
          user = seen (ev "nixos" u);
          userHm = seen (ev "homeManager" u);
          userUser = seen (ev "user" u);
          hostUser = seen (ev "user" t);
          hostOs = seen (ev "os" t);
          userOs = seen (ev "os" u);
          built = marks igloo.boot.kernelModules;
          builtHm = marks tuxHm.home.sessionPath;
          builtUser = marks igloo.users.users.tux.extraGroups;
        };
      }
    );
in
{
  flake.tests.resolve-plain = lib.genAttrs plain (is: program { inherit is; });
  flake.tests.resolve-effects = lib.listToAttrs (
    lib.concatMap (
      effect:
      map (place: lib.nameValuePair "${place}-${effect}" (program { inherit effect place; })) places
    ) effects
  );
}
