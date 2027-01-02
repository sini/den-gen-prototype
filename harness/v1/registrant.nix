{ denTest, ... }: {
  flake.tests.registrant.test-both = denTest (
    { den, igloo, ... }: {
      den.migrations.user-host-content.acknowledged = true;
      den.hosts.x86_64-linux.igloo.users.tux.classes = [ "homeManager" ];
      den.aspects.tux.homeManager.home.stateVersion = "25.11";
      den.policies.outer = { host, user, ... }: [
        (den.lib.policy.include {
          includes = [
            (den.lib.policy.mkPolicy "child" (
              { host, user, ... }: [
                (den.lib.policy.include {
                  nixos.environment.etc.member.text = user.name;
                  homeManager.home.sessionVariables.PARENT = host.name;
                })
              ]
            ))
          ];
        })
      ];
      den.aspects.igloo.includes = [ den.policies.outer ];
      expr = {
        member = igloo.environment.etc.member.text or null;
        parent = igloo.home-manager.users.tux.home.sessionVariables.PARENT or null;
      };
      expected = {
        member = "tux";
        parent = "igloo";
      };
    }
  );
}
