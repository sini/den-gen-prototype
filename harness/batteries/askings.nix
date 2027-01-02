# The membership policy binds A. The Home Manager host policy reopens ann with H.
# Replaying the first binding alone removes H from ann's delivered marks.
{ h, denSrc }:
let
  lib = h.np;
  den = import denSrc;
  inputs = {
    inherit den;
    self = { };
    nixpkgs.lib = lib;
  };
  marks = {
    options.marks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    config._module.freeformType = lib.types.lazyAttrsOf lib.types.anything;
  };
  users = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule marks);
    default = { };
  };
  instantiate =
    args:
    lib.evalModules {
      modules = args.modules ++ [
        {
          imports = [ marks ];
          options.users.users = users;
          options.home-manager.users = users;
        }
      ];
      specialArgs = args.specialArgs or { };
    };
  read =
    class: reverse:
    let
      modules = [
        {
          den.migrations.user-host-content.acknowledged = true;
          den.hosts.x86_64-linux.box = {
            inherit instantiate;
            home-manager.module = { };
            users.ann.classes = [ class ];
          };
        }
        ({ den, ... }: {
          den.schema.host.excludes = [ den.policies.host-to-users ];
          den.aspects.box.includes = [ den.policies.envs ];
          den.policies.envs = { host, ... }: [
            (den.lib.policy.resolve { env.name = "H"; })
            (den.lib.policy.resolve.to "user" {
              user = host.users.ann;
              env.name = "A";
            })
          ];
          den.schema.user.includes = [ den.aspects.part ];
          den.aspects.part = { user, env, ... }: {
            user.marks = [ env.name ];
            homeManager.marks = [ env.name ];
          };
        })
      ];
      evaluated = lib.evalModules {
        specialArgs = { inherit inputs; };
        modules = [ den.flakeModule ] ++ (if reverse then lib.reverseList modules else modules);
      };
      c = evaluated.config.flake.nixosConfigurations.box.config;
      entries = if class == "user" then c.users.users else c.home-manager.users;
    in
    lib.sort builtins.lessThan entries.ann.marks;
in
lib.genAttrs [ "user" "homeManager" ] (class: {
  forward = read class false;
  reversed = read class true;
})
