# Adapted in part from Den (github:denful/den, Apache-2.0) and changed here; see NOTICE.
# Den's own entity kinds, as data for core/kinds.nix: `host`, `user` and `home`, and the `conf` kind each inherits.
# The fields and defaults are the ones Den documents (docs reference/schema).
#
# env: { nixosSystem ? ; darwinSystem ? ; homeManagerConfiguration ? ; pkgsFor ? ; }, the builders and package sets a
# configuration's inputs supply. A missing one is refused where an instance needs it.
# query: what answers `hasAspect` for an instance a configuration builds itself: { resolved; classes; } -> the record.
{
  lib,
  env,
  query ? _: throw "den: this evaluation answers no hasAspect",
}:
let
  need =
    name: what:
    env.${name} or (throw "den: ${what} needs `env.${name}`, which this evaluation was not given");
  str =
    description: default:
    lib.mkOption {
      type = lib.types.str;
      inherit description default;
    };
  raw =
    description: rest:
    lib.mkOption (
      {
        type = lib.types.raw;
        inherit description;
      }
      // rest
    );
  file = "<den>";
  define = value: { inherit file value; };
  # how a host or a home becomes an artifact: its own fields say
  realize = _: record: {
    inherit (record) class instantiate intoAttr;
    pkgs = record.pkgs or null;
    hostPlatform = record.system;
  };
  # Den's own fields of an instance. They are the instance's and no part of the kind a configuration reads as `den.schema`,
  # so a configuration may build a type of its own from that kind and declare the same names
  fields = {
    host =
      (
        { config, ... }:
        {
          options = {
            hostName = str "Network hostname" config.name;
            system = lib.mkOption {
              type = lib.types.str;
              description = "platform system";
            };
            class = str "os-configuration nix class for host" (
              if lib.hasSuffix "darwin" config.system then "darwin" else "nixos"
            );
            description = str "host description" "${config.class}.${config.hostName}@${config.system}";
            instantiate = raw "Function used to instantiate the OS configuration" {
              default =
                {
                  nixos = need "nixosSystem" "host `${config.name}`";
                  darwin = need "darwinSystem" "host `${config.name}`";
                  external = throw "den: host `${config.name}` has class \"external\": den describes it but never builds it";
                }
                .${config.class}
                  or (throw "den: host `${config.name}` has class \"${config.class}\", which has no default `instantiate`; set one");
            };
            home-manager = {
              enable = lib.mkOption {
                type = lib.types.bool;
                description = "Whether to import the Home Manager OS module";
                default = builtins.any (u: builtins.elem "homeManager" u.classes) (
                  builtins.attrValues config.users
                );
              };
              module = lib.mkOption {
                type = lib.types.deferredModule;
                description = "Home Manager OS module to import";
                default = (need "homeManagerModules" "home-manager on host `${config.name}`").${config.class};
              };
            };
            intoAttr = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              description = "Flake attr where to add the named result of this configuration";
              default =
                {
                  nixos = [
                    "nixosConfigurations"
                    config.name
                  ];
                  darwin = [
                    "darwinConfigurations"
                    config.name
                  ];
                  external = [ ];
                }
                .${config.class}
                  or (throw "den: host `${config.name}` has class \"${config.class}\", which has no default `intoAttr`; set one");
            };
          };
        }
      );
    user =
      (
        { config, host, ... }:
        {
          options = {
            userName = str "user account name" config.name;
            classes = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              description = "home management nix classes";
              default = [ "user" ];
            };
            host = raw "the host this user belongs to" { default = host; };
          };
        }
      );
    home =
      (
        { config, name, ... }:
        let
          parts = lib.splitString "@" name;
        in
        {
          options = {
            userName = str "user account name" (builtins.head parts);
            hostName = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              description = "host name (null for unbound standalone homes)";
              default = if builtins.length parts > 1 then lib.last parts else null;
            };
            system = lib.mkOption {
              type = lib.types.str;
              description = "platform system";
            };
            class = str "home management nix class" "homeManager";
            description = str "home description" "home.${config.userName}@${config.system}";
            pkgs = raw "nixpkgs instance used to build the home configuration" {
              default = need "pkgsFor" "home `${name}`" config.system;
            };
            instantiate = raw "Function used to instantiate the home configuration" {
              default =
                {
                  homeManager = need "homeManagerConfiguration" "home `${name}`";
                }
                .${config.class}
                  or (throw "den: home `${name}` has class \"${config.class}\", which has no default `instantiate`; set one");
            };
            intoAttr = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              description = "Flake attr where to add the named result of this configuration";
              default =
                {
                  homeManager = [
                    "homeConfigurations"
                    name
                  ];
                }
                .${config.class}
                  or (throw "den: home `${name}` has class \"${config.class}\", which has no default `intoAttr`; set one");
            };
          };
        }
      );
  };
  # what an instance says about itself alone, and, of one a configuration builds itself, what its `resolved` holds
  own =
    args:
    let
      inherit (args) config;
      raws =
        what:
        lib.mkOption {
          type = lib.types.listOf lib.types.raw;
          default = [ ];
          description = "aspects and policies this instance alone ${what}";
        };
      unresolved = throw "hasAspect: ${
        config.name or "<unnamed entity>"
      } has no config.resolved (no matching den.schema.<kind> defined).";
      answer =
        if config ? resolved then
          query {
            inherit (config) resolved;
            classes =
              config.classes or (
                if config ? class then
                  [ config.class ]
                else
                  throw "den.schema.conf.hasAspect: entity has no `class` or `classes`"
              );
          }
        else
          lib.genAttrs [ "aspects" "allAspects" ] (_: unresolved)
          // lib.genAttrs [ "__functor" "forClass" ] (_: _: _: unresolved)
          // lib.genAttrs [ "forAnyClass" "aspectsForClass" ] (_: _: unresolved);
      shown =
        description: default:
        lib.mkOption {
          inherit description default;
          internal = true;
          visible = false;
          readOnly = true;
          type = lib.types.raw;
        };
    in
    {
      options = {
        includes = raws "includes";
        excludes = raws "excludes";
      }
      // lib.optionalAttrs (!(args ? denRegistered)) {
        hasAspect = shown "whether an aspect is in this entity's graph"
          (answer // { __denOrigin.created = true; });
        aspects = shown "the aspects in this entity's graph" answer.aspects;
      };
    };
in
{
  schemaDefs = map define [
    {
      # An instance of the kernel's own registries (`denRegistered`) takes any field unless its kind is strict, and is answered
      # from its place in the graph (core/kernel.nix `registry`): it pays for no option it does not need
      conf.imports = [
        ({ ... }@args: if args.denRegistered.strict or true then own args else { })
      ];
    }
    {
      host = {
        inherits = [ "conf" ];
        registry = "hosts";
        perSystem = true;
        inherit realize;
      };
    }
    {
      user = {
        inherits = [ "conf" ];
        registry = "users";
        parent = "host";
      };
    }
    {
      home = {
        inherits = [ "conf" ];
        registry = "homes";
        perSystem = true;
        inherit realize;
      };
    }
  ];

  # the aspects an entity is configured by, by name
  aspectNames =
    { kind, record, ... }:
    if record.aspect or null != null then
      [ ]
    else
      {
        user = [
          "${record.name}@${record.host.name}"
          record.name
        ];
        home = [
          record.name
          record.userName
        ];
      }
      .${kind} or [ record.name ];

  # what a user's shared entry says about the hosts it is assigned to
  sharedOnly.user = [ "hosts" ];

  # `self`: the instances themselves (core/kinds.nix `instantiate`'s result), read lazily
  atCoordinate =
    self: kind:
    { system, name }:
    let
      mainModule = raw "the module this configuration is built from" {
        default = self.mainModuleOf (
          self.keyOf {
            inherit kind system;
            path = [ name ];
          }
        );
        readOnly = true;
      };
    in
    [
      {
        _file = file;
        options.collisionPolicy = lib.mkOption {
          type = lib.types.nullOr (
            lib.types.enum [
              "error"
              "class-wins"
              "den-wins"
            ]
          );
          default = null;
          description = "How to handle collisions between den context args and module-system args.";
        };
        imports = lib.optional (fields ? ${kind}) fields.${kind};
      }
    ]
    ++ {
      host = [
        {
          _file = file;
          config.system = lib.mkOptionDefault system;
          options = {
            inherit mainModule;
            aspect = raw "The host aspect, read after membership is known" { default = null; };
          };
        }
        # `den.users.<n>.hosts`: the user is a user of every host an entry of the list holds for
        (
          { config, ... }:
          {
            _file = "<den.users hosts assignment>";
            config.users = builtins.mapAttrs (
              n: data:
              let
                user = data // {
                  name = n;
                  userName = n;
                };
                host =
                  config
                  // lib.genAttrs [ "users" "aspect" "mainModule" ] (
                    f:
                    throw "den: den.users.${n}.hosts reads `host.${f}`, which depends on the host's users and so on this assignment; read the host's own declared fields instead."
                  );
                results =
                  if builtins.isList data.hosts then
                    map (self.assigns n host user) data.hosts
                  else
                    throw "den: den.users.${n}.hosts must be a list of host names, conditions or predicates; got a ${builtins.typeOf data.hosts}.";
              in
              lib.mkIf (builtins.deepSeq results (builtins.elem true results)) (lib.mkOptionDefault { })
            ) (self.sharedSaying "user" "hosts");
          }
        )
      ];
      # v1 entities/home.nix: `user@host` binds the declared host, else a stand-in naming it; its user is that host's
      # user where the host lists it, else one built from the shared registry alone
      home = [
        (
          { config, ... }:
          let
            parts = lib.splitString "@" name;
            hostName = if builtins.length parts > 1 then lib.last parts else null;
            userName = builtins.head parts;
            declared =
              if hostName == null then null else (self.registry.hosts.${system} or { }).${hostName} or null;
            host =
              if declared != null then
                declared
              else if hostName != null then
                {
                  name = hostName;
                  inherit system;
                }
              else
                null;
            user =
              if declared != null && declared.users ? ${userName} then
                declared.users.${userName}
              else
                self.sharedInstance "user" {
                  inherit system;
                  name = userName;
                  parent = {
                    kind = "host";
                    record = host;
                  };
                  extra.config.classes = lib.mkForce [ config.class ];
                };
          in
          {
            _file = file;
            config.system = lib.mkOptionDefault system;
            # Den: a home on a declared host reads that host's configuration as `osConfig`
            config.instantiate = lib.mkIf (declared != null && config.class == "homeManager") (
              lib.mkOverride 1400 (
                { pkgs, modules }:
                need "homeManagerConfiguration" "home `${name}`" {
                  inherit pkgs modules;
                  extraSpecialArgs.osConfig = self.configOf (
                    self.keyOf {
                      kind = "host";
                      inherit system;
                      path = [ hostName ];
                    }
                  );
                }
              )
            );
            options.mainModule = mainModule;
            options.host = raw "the host this home binds, derived from its name" {
              default = host;
              readOnly = true;
            };
            options.user = raw "the user this home configures" { default = user; };
          }
        )
      ];
    }
    .${kind} or [ ];
}
