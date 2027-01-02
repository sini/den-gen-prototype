{ denTest, lib, ... }:
let
  placement =
    active:
    denTest (
      { den, igloo, ... }:
      let
        p = den.lib.policy;
        host = den.hosts.x86_64-linux.igloo;
        kit = den.aspects.kit;
        resolved = den.lib.aspects.resolve "nixos" (den.lib.resolveEntity "host" { inherit host; });
        built =
          (host.instantiate {
            modules = [
              resolved
              {
                nixpkgs.hostPlatform = host.system;
                system.stateVersion = "25.11";
              }
            ];
          }).config;
        read = c: [
          (c.environment.etc ? leak)
          (c.users.users.tux.extraGroups or [ ])
        ];
        expected = [
          false
          (lib.optional active "wheel")
        ];
      in
      {
        den.hosts.x86_64-linux.igloo.users = lib.genAttrs [ "tux" "pingu" ] (_: {
          classes = [ "user" ];
        });
        den.schema.host.excludes = [ den.policies.host-to-users ];
        den.aspects.kit = {
          user.extraGroups = [ "wheel" ];
          nixos.environment.etc.leak.text = "bad";
        };
        den.policies.give = { host, ... }: [
          (p.resolve.to.withIncludes "user" [ kit ] { user = host.users.tux; })
        ];
        den.aspects.igloo.includes = lib.optional active den.policies.give;
        expr = [
          (read igloo)
          (read built)
          (host.hasAspect kit)
          (host.users.tux.hasAspect kit)
          (host.users.pingu.hasAspect kit)
          (den.lib.__hasLandedAspect { entity = host; } kit)
        ];
        expected = [
          expected
          expected
          active
          active
          false
          false
        ];
      }
    );
  chain =
    reverse:
    denTest (
      {
        den,
        igloo,
        iceberg,
        ...
      }:
      let
        p = den.lib.policy;
        pol = den.policies;
        mark = name: p.include { nixos.environment.etc."piece-${name}".text = name; };
        read = h: builtins.filter (lib.hasPrefix "piece-") (builtins.attrNames h.environment.etc);
        both = [
          pol.a
          pol.b
        ];
      in
      {
        den.hosts.x86_64-linux = {
          igloo = { };
          iceberg = { };
        };
        den.policies.a = { host, ... }: [
          (p.exclude pol.b)
          (mark "a")
        ];
        den.policies.b = { host, ... }: [ (mark "b") ];
        den.policies.c = { host, ... }: [
          (p.exclude pol.a)
          (mark "c")
        ];
        den.aspects.igloo.includes = (if reverse then lib.reverseList else lib.id) (both ++ [ pol.c ]);
        den.aspects.iceberg.includes = both;
        expr = [
          (read igloo)
          (read iceberg)
        ];
        expected = [
          [
            "piece-b"
            "piece-c"
          ]
          [ "piece-a" ]
        ];
      }
    );
in
{
  flake.tests.cutResolution = {
    grant = placement true;
    absent = placement false;
    forward = chain false;
    reverse = chain true;
  };
}
