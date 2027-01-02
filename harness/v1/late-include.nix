{ denTest, ... }:
{
  flake.tests.late-include.test-explicit-return = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.policies.outer = { host, user, ... }: [
        (den.lib.policy.include {
          includes = [
            ({ host, ... }: {
              includes = [
                (den.lib.policy.mkPolicy "inner" (
                  { host, user, ... }@ctx:
                  [
                    (den.lib.policy.include.at host { nixos.environment.etc.late.text = ctx.user.name; })
                  ]
                ))
              ];
            })
          ];
        })
      ];
      den.aspects.tux.includes = [ den.policies.outer ];
      expr = igloo.environment.etc.late.text or null;
      expected = "tux";
    }
  );
  flake.tests.late-include.test-nested-return = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.policies.outer = { host, user, ... }: [
        (den.lib.policy.include {
          includes = [
            ({ host, ... }: {
              includes = [
                (den.lib.policy.mkPolicy "inner" (
                  { host, ... }@ctx:
                  [
                    (den.lib.policy.include.at host { nixos.environment.etc.late.text = ctx.user.name; })
                  ]
                ))
              ];
            })
          ];
        })
      ];
      den.aspects.tux.includes = [ den.policies.outer ];
      expr = igloo.environment.etc.late.text or null;
      expected = "tux";
    }
  );
}
