{ denTest, lib, ... }: {
  flake.tests.battery-cut.test-independent = denTest (
    { den, igloo, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux = { };
      den.aspects.igloo.includes = [
        (den.batteries.unfree [ "red" ])
        (den.batteries.unfree [ "blue" ])
      ];
      den.aspects.igloo.excludes = [ (den.batteries.unfree [ "red" ]) ];
      expr = igloo.unfree.packages;
      expected = [ "blue" ];
    }
  );
}
