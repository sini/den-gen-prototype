{ denTest, lib, ... }:
{
  flake.tests.default-registration.test-shared-activation = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users = {
        tux = { };
        pingu = { };
      };
      den.policies.ordinary = { host, ... }: [
        (den.lib.policy.provide {
          class = host.class;
          module.boot.kernelParams = [ "ordinary" ];
        })
      ];
      den.policies.never = { host, ... }: [
        (den.lib.policy.provide {
          class = host.class;
          module.boot.kernelParams = [ "never" ];
        })
      ];
      den.default.includes = [
        den.policies.ordinary
        (den.lib.policy.when (_: false) den.policies.never)
      ];
      expr = builtins.filter (
        x:
        builtins.elem x [
          "ordinary"
          "never"
        ]
      ) igloo.boot.kernelParams;
      expected = [ "ordinary" ];
    }
  );
  flake.tests.default-registration.test-diamond = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo = { };
      den.policies.shared = { host, ... }: [
        (den.lib.policy.provide {
          class = host.class;
          module.boot.kernelParams = [ "shared" ];
        })
      ];
      den.aspects.igloo.includes = [
        den.aspects.left
        den.aspects.right
      ];
      den.aspects.left.includes = [ den.policies.shared ];
      den.aspects.right.includes = [ den.policies.shared ];
      expr = builtins.filter (x: x == "shared") igloo.boot.kernelParams;
      expected = [ "shared" ];
    }
  );
}
