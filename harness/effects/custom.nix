{
  lib,
  run,
  policy,
  instantiate,
  sys,
  defs,
}:
let
  custom =
    reverse:
    let
      one = offset: { host, disk, ... }: [
        (policy.provide {
          receiver = host;
          class = host.class;
          module.items = [ (offset + disk.size) ];
        })
      ];
      disk = {
        parent = "host";
        registry = "disks";
        options.size = lib.mkOption {
          type = lib.types.int;
          default = 1;
        };
      };
      m = run {
        schema = defs { inherit disk; };
        hostsDecl.${sys} = {
          igloo = {
            inherit instantiate;
            disks = {
              root.size = 2;
              swap.size = 3;
            };
          };
          iceberg = {
            inherit instantiate;
            disks.root.size = 7;
          };
        };
        aspects = {
          igloo = { };
          iceberg = { };
          root = { };
          swap = { };
        };
        policiesDecl = {
          a = one 0;
          b = one 10;
          dead = { disk, ... }: throw "inactive";
        };
        policyAt.disk =
          if reverse then
            [
              "b"
              "a"
              "a"
            ]
          else
            [
              "a"
              "b"
            ];
      };
      read = n: lib.sort lib.lessThan m.outputs.nixosConfigurations.${n}.config.items;
    in
    {
      expr = {
        igloo = read "igloo";
        iceberg = read "iceberg";
        count = builtins.length (m.graph.effects.hostPass.reached ++ m.graph.effects.memberPass.reached);
      };
      expected = {
        igloo = [
          2
          3
          12
          13
        ];
        iceberg = [
          7
          17
        ];
        count = 6;
      };
    };
in
{
  custom = custom false;
  customReverse = custom true;
}
