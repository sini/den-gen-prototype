{ denTest, ... }:
{
  flake.tests.named-guard.test-wrapper-keeps-name-and-condition = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users = {
        alice = { };
        bob = { };
      };
      den.policies.shared = { host, ... }: [
        (den.lib.policy.include { homeManager.home.sessionVariables.MARK = host.name; })
      ];
      den.policies.absent = { host, ... }: [
        (den.lib.policy.include { nixos.environment.etc.unwanted.text = host.name; })
      ];
      den.aspects.igloo.includes = [
        (den.lib.policy.when (_: false) den.policies.absent)
        (den.lib.policy.for den.hosts.x86_64-linux.igloo.users.alice den.policies.shared)
      ];
      expr = {
        unwanted = igloo.environment.etc ? unwanted;
        alice = igloo.home-manager.users.alice.home.sessionVariables.MARK or null;
        bob = igloo.home-manager.users.bob.home.sessionVariables.MARK or null;
      };
      expected = {
        unwanted = false;
        alice = "igloo";
        bob = null;
      };
    }
  );
}
