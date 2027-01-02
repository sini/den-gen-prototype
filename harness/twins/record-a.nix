{ denTest, ... }: {
  flake.tests.recordA.raw = denTest (
    { den, ... }: {
      den.hosts.x86_64-linux.igloo.users.tux.includes = [ den.aspects.mark ];
      den.hosts.x86_64-linux.igloo.excludes = [ den.aspects.mark ];
      den.homes.x86_64-linux.tux.includes = [ den.aspects.mark ];
      den.aspects.mark.nixos = _: throw "UNREAD-CLASS";
      expected = [
        [
          0
          1
        ]
        [
          1
          0
        ]
        [
          1
          0
        ]
      ];
      expr =
        let
          h = den.hosts.x86_64-linux.igloo;
        in
        map
          (v: [
            (builtins.length v.includes)
            (builtins.length v.excludes)
          ])
          [
            h
            h.users.tux
            den.homes.x86_64-linux.tux
          ];
    }
  );
}
