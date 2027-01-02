{ denTest, lib, ... }: {
  flake.tests.record-aspect.test-read = denTest (
    { den, ... }: {
      den.hosts.x86_64-linux.guest.intoAttr = [ ];
      den.classes.guest.description = "guest";
      den.aspects.guest.guest.selected = "inside";
      expr =
        (lib.evalModules {
          modules = [
            (den.lib.aspects.resolve "guest" den.hosts.x86_64-linux.guest.aspect)
            {
              options.selected = lib.mkOption {
                type = lib.types.str;
                default = "absent";
              };
            }
          ];
        }).config.selected;
      expected = "inside";
    }
  );
}
