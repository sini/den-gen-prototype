# Den 614dec5e, modules/policies and the OS, account and WSL batteries.
{
  lib,
  den,
  inputs,
  options,
  policy,
}:
let
  inherit (policy) resolve route instantiate;
  outputs = [
    "apps"
    "checks"
    "devShells"
    "legacyPackages"
    "packages"
  ];
  output =
    name:
    { system, ... }:
    lib.optional ((options.flake.type.getSubOptions or (_: options.flake)) { } ? ${name}) (route {
      fromClass = name;
      intoClass = "flake";
      path = [
        "flake"
        name
        system
      ];
      adaptArgs = _: { pkgs = inputs.nixpkgs.legacyPackages.${system}; };
    });
  systems =
    kind: entries:
    { system, ... }:
    lib.concatMap (
      entity:
      lib.optionals (entity.intoAttr != [ ]) [
        (resolve.to kind { ${kind} = entity; })
        (instantiate entity)
      ]
    ) (builtins.attrValues (entries.${system} or { }));
  wsl = import ../batteries/wsl.nix { inherit lib policy inputs; };
  channel =
    class: env:
    let
      name = if class == "homeManager" then "hm" else class;
      hook =
        {
          host,
          user,
          home ? null,
          ...
        }@ctx:
        lib.optional
          (
            home == null
            && den.aspects ? os-user-class-fwd
            && builtins.elem class user.classes
            && (class != "maid" || host.class == "nixos")
            && !(den.lib.acceptance.acceptsExplicitly ctx host user)
          )
          (
            policy.provide {
              class = host.class;
              receiver = host;
              module =
                _: den.lib.aspects.resolve host.class (den.lib.acceptance.atCtx ctx den.aspects.os-user-class-fwd);
              __standDown = den.lib.acceptance.accepts ctx host user;
              __standDownAspect = "os-user-class-fwd";
            }
          );
    in
    map (import ./policy-origin.nix).channel [
      (policy.mkPolicy "host-to-${name}-users" env.hostPolicy)
      (policy.mkPolicy "host-to-${name}-schema-includes" env.hostSchema)
      (policy.mkPolicy "${name}-user-detect" env.userPolicy)
      (policy.mkPolicy "${name}-os-user-class-fwd-host" hook)
    ];
  stock = {
    system-to-os-outputs = systems "host" den.hosts;
    system-to-hm-outputs = systems "home" den.homes;
    flake-to-systems = _: map (system: resolve.to "flake-system" { inherit system; }) den.systems;
    host-to-users =
      { host, ... }: map (user: resolve { inherit user; }) (builtins.attrValues host.users);
    os-to-host =
      (import ../batteries/os-class.nix {
        inherit lib policy;
        classes = den.classes;
      }).default;
    user-to-host = (import ../batteries/os-user.nix { inherit lib policy; }).default;
    host-to-wsl-host = wsl.hostPolicy;
    wsl-to-host = wsl.default;
  }
  // lib.genAttrs' outputs (n: lib.nameValuePair "${n}-to-flake" (output n))
  // lib.optionalAttrs (inputs ? flake-parts) {
    system-to-flake-parts = { system, ... }: [
      (resolve.to "flake-parts" {
        flake-parts = {
          name = "flake-parts-${system}";
          aspect = { };
        };
      })
    ];
    packages-to-flake-parts = _: [
      (route {
        fromClass = "packages";
        intoClass = "flake-parts";
        collectSubtree = true;
        path = [ "packages" ];
        adaptArgs = { config, ... }: config.allModuleArgs;
      })
    ];
  };
in
{
  inherit outputs;
  channels = builtins.mapAttrs channel {
    homeManager = import ../batteries/home-manager.nix {
      inherit lib policy inputs;
      schemaIncludes = den.schema.hm-host.includes or [ ];
    };
    hjem = import ../batteries/hjem.nix { inherit lib policy inputs; };
    maid = import ../batteries/maid.nix { inherit lib policy inputs; };
  };
  policies = builtins.mapAttrs policy.mkPolicy stock;
}
