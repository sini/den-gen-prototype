{ denTest, lib, ... }:
{
  flake.tests.spawn-content.test-projection = denTest (
    { den, tuxHm, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.attributes.tags.description = "producer names";
      den.classes.homeLinux.description = "Linux homes";
      den.policies.platform = { host, ... }: [
        (den.lib.policy.route {
          fromClass = "homeLinux";
          intoClass = "homeManager";
          path = [ ];
        })
      ];
      den.schema.user.includes = [ den.policies.platform ];
      den.aspects.igloo.includes = [ den.aspects.role ];
      den.aspects.role = {
        tags = { user, ... }: [ user.name ];
        homeLinux.programs.git.enable = true;
        homeManager = { tags, ... }: { home.sessionVariables.PRODUCER = lib.concatStringsSep "," tags; };
      };
      den.aspects.tux.includes = [ den.batteries.host-aspects ];
      expr = {
        producer = tuxHm.home.sessionVariables.PRODUCER;
        git = tuxHm.programs.git.enable;
      };
      expected = {
        producer = "tux";
        git = true;
      };
    }
  );
}
