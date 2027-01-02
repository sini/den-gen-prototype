{ denTest, lib, ... }: {
  flake.tests.scope-read.test-member = denTest (
    { den, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.aspects.tux = { host, user }: { nixos.marker = "${user.userName}@${host.hostName}"; };
      expr =
        (lib.evalModules {
          modules = [
            (den.lib.aspects.resolve "nixos" den.hosts.x86_64-linux.igloo.users.tux.resolved)
            {
              options.marker = lib.mkOption {
                type = lib.types.str;
                default = "absent";
              };
              config._module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
            }
          ];
        }).config.marker;
      expected = "tux@igloo";
    }
  );
}
