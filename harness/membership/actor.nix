{
  h,
  bad,
  send,
  target,
  kind,
}:
let
  tree = h.root;
  lib = h.np;
  policy = (import (tree + "/core/effects.nix")).policy;
  give = { host, user, ... }: [
    (policy.provide {
      receiver = host;
      class = host.class;
      module.gift = "from-" + user.name;
    })
  ];
  defs = value: [
    {
      file = "source.nix";
      inherit value;
    }
  ];
  k = import (tree + "/core/kernel.nix") {
    inherit lib;
    gen = h.r;
    env.nixosSystem =
      { modules, ... }:
      lib.evalModules {
        modules = modules ++ [ { config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw; } ];
      };
    env.pkgsFor = _: { };
    registries.hosts = defs {
      x86_64-linux.ice.users.tux = { };
      x86_64-linux.snow = { };
    };
    policiesDecl = { inherit give; };
    policyAt.user = lib.optional (send && kind == "schema") "give";
    aspects = defs {
      ice.nixos.ordinary = 43;
      snow.nixos.ordinary = 44;
      tux.includes = [
        "role"
      ]
      ++ lib.optional (send && kind == "inline") {
        __isPolicy = true;
        name = "give";
        fn = give;
      };
      role = {
        includes = [ "x" ];
      }
      // lib.optionalAttrs bad { excludes = [ k.aspects.x ]; };
      x.homeManager.probe = "X";
    };
  };
  c = k.outputs.nixosConfigurations.ice.config;
in
if target == "other" then
  k.outputs.nixosConfigurations.snow.config.ordinary
else if target == "membership" then
  k.graph.hasAspect "host/x86_64-linux/ice" k.aspects.ice
else if target == "attribute" then
  k.registry.hosts.x86_64-linux.ice.name
else if target == "outputs" then
  builtins.attrNames k.outputs.nixosConfigurations
else if target == "user" then
  k.graph.hasAspect "user/x86_64-linux/ice/tux" k.aspects.x
else if target == "host" then
  c.ordinary
else
  c.gift or "absent"
