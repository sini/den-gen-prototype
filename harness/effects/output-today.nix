{ denTest, lib, ... }:
let
  sys = "x86_64-linux";
  alt = "aarch64-linux";
  shared = [
    "nixosConfigurations"
    "shared"
  ];
  one =
    den: tag:
    { system, ... }:
    lib.optional (system == sys || system == alt) (
      den.lib.policy.instantiate {
        inherit system;
        name = tag;
        class = "nixos";
        intoAttr = shared;
        instantiate = _: { inherit tag system; };
      }
    );
  two =
    a: b:
    denTest (
      { config, den, ... }: {
        den.hosts.${sys}.igloo = { };
        den.policies.${a} = one den "left";
        den.policies.${b} = one den "right";
        den.schema.flake-system.includes = [
          den.policies.${a}
          den.policies.${b}
        ];
        expr = config.flake.nixosConfigurations.shared.tag;
      }
    );
in
{
  flake.tests.rulingclaims = {
    same = two "a" "b";
    renamed = two "z" "b";
    systems = denTest (
      { config, den, ... }: {
        den.hosts.${sys}.igloo = { };
        den.hosts.${alt}.ice = { };
        den.policies.foo = one den "both";
        den.schema.flake-system.includes = [ den.policies.foo ];
        expr = map (s: config.flake.nixosConfigurations."shared@${s}".system) [
          sys
          alt
        ];
      }
    );
  };
}
